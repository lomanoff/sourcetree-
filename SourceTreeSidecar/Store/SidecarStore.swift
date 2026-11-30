import AppKit
import Combine
import Foundation

@MainActor
final class SidecarStore: ObservableObject {
  @Published private(set) var roots: [BookmarkItem] = []
  @Published private(set) var sourcetreeCustomActions: [SourceTreeCustomAction] = []
  @Published var errorMessage: String?
  @Published var isLoading = false
  @Published var searchText = ""
  @Published var expandedBookmarkIDs: Set<String> = HelpersPersistence.Bookmarks.load() {
    didSet { HelpersPersistence.Bookmarks.save(expandedBookmarkIDs) }
  }
  @Published var favoriteList: [FavoriteListItem] = HelpersPersistence.Favorites.loadList() {
    didSet { HelpersPersistence.Favorites.saveList(favoriteList) }
  }
  @Published var expandedFavoriteGroupIDs: Set<String> = HelpersPersistence.Favorites.loadExpandedGroupIDs() {
    didSet { HelpersPersistence.Favorites.saveExpandedGroupIDs(expandedFavoriteGroupIDs) }
  }
  @Published var repositoryTagByBookmarkID: [String: RepositoryTagColor] = HelpersPersistence.RepositoryTags.load() {
    didSet { HelpersPersistence.RepositoryTags.save(repositoryTagByBookmarkID) }
  }
  @Published var favoritesLayout: FavoritesLayoutMode = HelpersPersistence.Favorites.loadLayout() {
    didSet { HelpersPersistence.Favorites.saveLayout(favoritesLayout) }
  }
  /// Строка под открытым контекстным меню (как выделение в Finder).
  @Published var contextMenuBookmarkID: String?
  /// Подсветка строки под курсором.
  @Published var hoveredListRowID: String?
  @Published var detailSelection: BookmarkDetailSelection? {
    didSet { onDetailLayoutNeeded?(detailSelection != nil) }
  }
  @Published private(set) var gitStatusByBookmarkID: [String: RepositoryGitSnapshot] = [:]
  @Published private(set) var gitStatusLoadingBookmarkID: String?

  /// Панель подстраивает ширину окна при открытии деталей.
  var onDetailLayoutNeeded: ((Bool) -> Void)?

  private var gitStatusLoadTask: Task<Void, Never>?

  private var favoriteBookmarkIDs: Set<String> {
    FavoriteListEditor.allRepositoryIDs(favoriteList)
  }

  private var lastBookmarkReaderError: SourceTreeBookmarksReader.ReaderError?
  private var languageCancellable: AnyCancellable?
  private var lastCustomActionsRefresh: Date?

  init() {
    languageCancellable = AppLanguageStore.shared.$language
      .dropFirst()
      .sink { [weak self] language in
        guard let self, let error = self.lastBookmarkReaderError else { return }
        self.errorMessage = error.localizedMessage(language: language)
      }
  }

  private var trimmedSearch: String {
    searchText.trimmingCharacters(in: .whitespacesAndNewlines)
  }

  var isSearchActive: Bool {
    !trimmedSearch.isEmpty
  }

  var searchQuery: String {
    trimmedSearch
  }

  var showsFavoritesSection: Bool {
    !isSearchActive && !favoriteList.isEmpty
  }

  func repository(bookmarkID: String) -> BookmarkItem? {
    BookmarkTreeSupport.repositories(in: roots) { $0.id == bookmarkID }.first
  }

  /// Сопоставление пути папки репозитория (после drag file URL) с bookmark id.
  func repositoryBookmarkID(forFileURL url: URL) -> String? {
    let target = NSString(string: url.resolvingSymlinksInPath().path).standardizingPath
    return BookmarkTreeSupport.repositories(in: roots) { item in
      guard let path = item.path else { return false }
      let expanded = NSString(string: path).expandingTildeInPath
      return NSString(string: expanded).standardizingPath == target
    }.first?.id
  }

  func bookmark(bookmarkID: String) -> BookmarkItem? {
    BookmarkTreeSupport.bookmark(withID: bookmarkID, in: roots)
  }

  func moveFavorites(from source: IndexSet, to destination: Int) {
    FavoriteListEditor.move(&favoriteList, parentGroupID: nil, from: source, to: destination)
  }

  func moveFavorites(inGroup groupID: String, from source: IndexSet, to destination: Int) {
    FavoriteListEditor.move(&favoriteList, parentGroupID: groupID, from: source, to: destination)
  }

  func renameFavoriteGroup(groupID: String, title: String) {
    _ = FavoriteListEditor.renameGroup(id: groupID, title: title, in: &favoriteList)
  }

  func dissolveFavoriteGroup(groupID: String) {
    _ = FavoriteListEditor.dissolveGroup(id: groupID, in: &favoriteList)
  }

  func wrapFavoriteRepositoryInNewGroup(bookmarkID: String) {
    let language = AppLanguageStore.shared.language
    let defaultTitle = L10n.string(.favoriteGroupDefault, language: language)
    guard
      let title = MacTextInputAlert.prompt(
        title: L10n.string(.favoriteGroupCreatePromptTitle, language: language),
        message: "",
        defaultText: defaultTitle,
        okTitle: L10n.string(.favoriteGroupRenameConfirm, language: language),
        cancelTitle: L10n.string(.favoriteGroupRenameCancel, language: language)
      )
    else { return }

    let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return }

    guard
      let groupID = FavoriteListEditor.wrapRepositoryInNewGroup(
        bookmarkID: bookmarkID,
        groupTitle: trimmed,
        in: &favoriteList
      )
    else { return }

    expandedFavoriteGroupIDs.insert(groupID)
  }

  func moveFavoriteRepositoryToGroup(bookmarkID: String, groupID: String) {
    guard FavoriteListEditor.moveRepository(bookmarkID: bookmarkID, toGroupID: groupID, in: &favoriteList) else {
      return
    }
    expandedFavoriteGroupIDs.insert(groupID)
  }

  func groupFavorites(draggedRepositoryID: String, onto targetID: String) {
    let title = L10n.string(.favoriteGroupDefault, language: AppLanguageStore.shared.language)
    _ = FavoriteListEditor.group(
      &favoriteList,
      draggedRepositoryID: draggedRepositoryID,
      onto: targetID,
      defaultGroupTitle: title
    )
  }

  /// Все репозитории в порядке дерева, без отдельного блока «Избранное».
  var tagGroupedSections: [BookmarkTagSection] {
    guard favoritesLayout == .byTag else { return [] }
    let ids = BookmarkTreeSupport.depthFirst(roots).filter(\.isRepository).map(\.id)
    return tagSections(orderedBookmarkIDs: ids)
  }

  func tag(for bookmarkID: String) -> RepositoryTagColor? {
    repositoryTagByBookmarkID[bookmarkID]
  }

  func repositories(in section: BookmarkTagSection) -> [BookmarkItem] {
    section.bookmarkIDs.compactMap { repository(bookmarkID: $0) }
  }

  private func tagSections(orderedBookmarkIDs: [String]) -> [BookmarkTagSection] {
    var buckets: [RepositoryTagColor?: [String]] = [:]
    for id in orderedBookmarkIDs {
      let tag = repositoryTagByBookmarkID[id]
      buckets[tag, default: []].append(id)
    }

    var sections: [BookmarkTagSection] = []
    for color in RepositoryTagColor.allCases {
      if let ids = buckets[color], !ids.isEmpty {
        sections.append(BookmarkTagSection(tag: color, bookmarkIDs: ids))
      }
    }
    if let untagged = buckets[nil], !untagged.isEmpty {
      sections.append(BookmarkTagSection(tag: nil, bookmarkIDs: untagged))
    }
    return sections
  }

  func setTag(_ tag: RepositoryTagColor?, for bookmarkID: String) {
    if let tag {
      repositoryTagByBookmarkID[bookmarkID] = tag
    } else {
      repositoryTagByBookmarkID.removeValue(forKey: bookmarkID)
    }
  }

  var browseRoots: [BookmarkItem] {
    BookmarkTreeSupport.excludingFavoriteRepositories(from: roots, favorites: favoriteBookmarkIDs)
  }

  var searchResults: [BookmarkItem] {
    let query = trimmedSearch
    guard !query.isEmpty else { return [] }
    return roots.compactMap { filter($0, query: query.lowercased()) }
  }

  var searchMatchCount: Int {
    searchResults.reduce(0) { $0 + countRepos(in: $1) }
  }

  func clearSearch() {
    searchText = ""
  }

  var repositoryCount: Int {
    roots.reduce(0) { $0 + countRepos(in: $1) }
  }

  func refreshCustomActions(force: Bool = false) {
    if !force,
       let lastCustomActionsRefresh,
       Date().timeIntervalSince(lastCustomActionsRefresh) < 1.5
    {
      return
    }
    lastCustomActionsRefresh = Date()
    sourcetreeCustomActions = (try? SourceTreeCustomActionsReader.load()) ?? []
  }

  func reload() {
    isLoading = true
    defer { isLoading = false }

    do {
      let url = SourceTreeBookmarksReader.defaultPlistURL
      guard FileManager.default.fileExists(atPath: url.path) else {
        throw SourceTreeBookmarksReader.ReaderError.fileMissing
      }
      roots = try SourceTreeBookmarksReader.load(from: url)
      refreshCustomActions(force: true)
      syncExpandedBookmarkState()
      syncFavoriteBookmarkState()
      syncExpandedFavoriteGroupState()
      syncRepositoryTagState()
      lastBookmarkReaderError = nil
      errorMessage = nil
    } catch {
      roots = []
      if let readerError = error as? SourceTreeBookmarksReader.ReaderError {
        lastBookmarkReaderError = readerError
        errorMessage = readerError.localizedMessage(language: AppLanguageStore.shared.language)
      } else {
        lastBookmarkReaderError = nil
        errorMessage = error.localizedDescription
      }
    }
  }

  func openInFinder(_ path: String) {
    NSWorkspace.shared.selectFile(nil, inFileViewerRootedAtPath: path)
  }

  func openInSourceTree(_ path: String) {
    SourcetreeLauncher.openRepository(at: path)
  }

  func toggleFavorite(bookmarkID: String) {
    if favoriteBookmarkIDs.contains(bookmarkID) {
      FavoriteListEditor.removeRepositoryFromTree(bookmarkID: bookmarkID, from: &favoriteList)
    } else {
      FavoriteListEditor.appendRepository(bookmarkID, to: &favoriteList)
    }
  }

  func isFavorite(bookmarkID: String) -> Bool {
    favoriteBookmarkIDs.contains(bookmarkID)
  }

  var detailHighlightRowID: String? {
    switch detailSelection {
    case let .repository(bookmarkID): return bookmarkID
    case let .favoriteGroup(groupID): return groupID
    case let .bookmarkFolder(bookmarkID): return bookmarkID
    case nil: return nil
    }
  }

  func selectRepositoryDetail(bookmarkID: String) {
    detailSelection = .repository(bookmarkID: bookmarkID)
    refreshGitStatus(bookmarkID: bookmarkID)
    refreshCustomActions()
  }

  func selectFavoriteGroupDetail(groupID: String) {
    detailSelection = .favoriteGroup(groupID: groupID)
  }

  func selectBookmarkFolderDetail(bookmarkID: String) {
    detailSelection = .bookmarkFolder(bookmarkID: bookmarkID)
  }

  func closeDetailPanel() {
    gitStatusLoadTask?.cancel()
    gitStatusLoadingBookmarkID = nil
    detailSelection = nil
  }

  func refreshGitStatus(bookmarkID: String) {
    guard let path = repository(bookmarkID: bookmarkID)?.path else { return }
    gitStatusLoadTask?.cancel()
    gitStatusLoadingBookmarkID = bookmarkID
    gitStatusLoadTask = Task { [weak self] in
      defer {
        Task { @MainActor in
          guard let self, self.gitStatusLoadingBookmarkID == bookmarkID else { return }
          self.gitStatusLoadingBookmarkID = nil
        }
      }
      let snapshot = await Task.detached(priority: .utility) {
        RepositoryGitStatusReader.load(path: path)
      }.value
      guard !Task.isCancelled, let self else { return }
      gitStatusByBookmarkID[bookmarkID] = snapshot
    }
  }

  func isGitStatusLoading(bookmarkID: String) -> Bool {
    gitStatusLoadingBookmarkID == bookmarkID
  }

  func runGitCommand(bookmarkID: String, command: RepositoryGitCommand) {
    guard let path = repository(bookmarkID: bookmarkID)?.path else { return }
    let title = L10n.string(gitCommandTitleKey(command), language: AppLanguageStore.shared.language)
    RepositoryActionRunner.runGitCommand(path: path, command: command, title: title)
    refreshGitStatus(bookmarkID: bookmarkID)
  }

  func favoriteGroup(withID groupID: String) -> FavoriteListItem? {
    FavoriteListEditor.findItem(withID: groupID, in: favoriteList)
  }

  func repositories(inFavoriteGroup groupID: String) -> [BookmarkItem] {
    guard let group = favoriteGroup(withID: groupID) else { return [] }
    return repositoryBookmarkIDs(in: group).compactMap { repository(bookmarkID: $0) }
  }

  func favoriteGroupStats(groupID: String) -> GroupDetailStats {
    guard let group = favoriteGroup(withID: groupID) else {
      return GroupDetailStats()
    }
    return FavoriteGroupDetailStats.build(
      group: group,
      tagLookup: { tag(for: $0) },
      isFavorite: { isFavorite(bookmarkID: $0) }
    )
  }

  func repositories(inBookmarkFolder bookmarkID: String) -> [BookmarkItem] {
    guard let folder = bookmark(bookmarkID: bookmarkID), !folder.isRepository else { return [] }
    return BookmarkTreeSupport.depthFirst(folder.children).filter(\.isRepository)
  }

  func bookmarkFolderStats(bookmarkID: String) -> GroupDetailStats {
    guard let folder = bookmark(bookmarkID: bookmarkID), !folder.isRepository else {
      return GroupDetailStats()
    }
    return BookmarkFolderDetailStats.build(
      folder: folder,
      tagLookup: { tag(for: $0) },
      isFavorite: { isFavorite(bookmarkID: $0) }
    )
  }

  private func repositoryBookmarkIDs(in item: FavoriteListItem) -> [String] {
    switch item.kind {
    case let .repository(bookmarkID):
      return [bookmarkID]
    case let .group(_, children):
      return children.flatMap { repositoryBookmarkIDs(in: $0) }
    }
  }

  private func gitCommandTitleKey(_ command: RepositoryGitCommand) -> L10n.Key {
    switch command {
    case .pull: return .detailActionPull
    case .fetch: return .detailActionFetch
    case .push: return .detailActionPush
    case .commit: return .detailActionCommit
    }
  }

  private func syncExpandedBookmarkState() {
    let folderIDs = HelpersPersistence.Bookmarks.allFolderIDs(in: roots)
    if !HelpersPersistence.Bookmarks.hasSaved {
      expandedBookmarkIDs = folderIDs
      HelpersPersistence.Bookmarks.save(expandedBookmarkIDs)
      return
    }
    let pruned = HelpersPersistence.Bookmarks.prune(expandedBookmarkIDs, validFolderIDs: folderIDs)
    if pruned != expandedBookmarkIDs {
      expandedBookmarkIDs = pruned
    }
  }

  private func syncFavoriteBookmarkState() {
    let repoIDs = BookmarkTreeSupport.allRepositoryIDs(in: roots)
    let pruned = FavoriteListEditor.prune(favoriteList, validRepositoryIDs: repoIDs)
    if pruned != favoriteList {
      favoriteList = pruned
    }
    syncExpandedFavoriteGroupState()
  }

  private func syncExpandedFavoriteGroupState() {
    let groupIDs = FavoriteListEditor.allGroupIDs(favoriteList)
    if !HelpersPersistence.Favorites.hasSavedExpandedGroups {
      expandedFavoriteGroupIDs = groupIDs
      HelpersPersistence.Favorites.saveExpandedGroupIDs(expandedFavoriteGroupIDs)
      return
    }
    let pruned = HelpersPersistence.Favorites.pruneExpandedGroupIDs(
      expandedFavoriteGroupIDs,
      validGroupIDs: groupIDs
    )
    if pruned != expandedFavoriteGroupIDs {
      expandedFavoriteGroupIDs = pruned
    }
  }

  private func syncRepositoryTagState() {
    let validIDs = Set(BookmarkTreeSupport.depthFirst(roots).map(\.id))
    let pruned = repositoryTagByBookmarkID.filter { validIDs.contains($0.key) }
    if pruned != repositoryTagByBookmarkID {
      repositoryTagByBookmarkID = pruned
    }
  }

  private func countRepos(in item: BookmarkItem) -> Int {
    if item.isRepository { return 1 }
    return item.children.reduce(0) { $0 + countRepos(in: $1) }
  }

  private func filter(_ item: BookmarkItem, query: String) -> BookmarkItem? {
    let nameMatches = item.name.lowercased().contains(query)
    let pathMatches = item.path?.lowercased().contains(query) == true

    if item.isRepository {
      return (nameMatches || pathMatches) ? item : nil
    }

    let filteredChildren = item.children.compactMap { filter($0, query: query) }
    if nameMatches || !filteredChildren.isEmpty {
      return .folder(id: item.id, name: item.name, children: filteredChildren)
    }
    return nil
  }
}