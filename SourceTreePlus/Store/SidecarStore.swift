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
  private(set) var isHandlingHierarchyFinderDrop = false
  /// Скрывает линию вставки, пока система ещё шлёт drag-события после drop.
  @Published private(set) var suppressListInsertionLine = false
  private var listInsertionLineSuppressTask: Task<Void, Never>?
  /// Экспорт file URL из строки (Xcode и т.д.) — не путать с reorder / drop внутри списка.
  @Published private(set) var isRepositoryExportDragInProgress = false
  /// Множественное выделение репозиториев (Shift+↑/↓).
  @Published var selectedRepositoryBookmarkIDs: Set<String> = []
  @Published var listKeyboardFocusRepositoryID: String?
  var listRepositorySelectionAnchorID: String?
  @Published var detailSelection: BookmarkDetailSelection? {
    didSet { onDetailLayoutNeeded?(detailSelection != nil) }
  }
  @Published private(set) var gitStatusByBookmarkID: [String: RepositoryGitSnapshot] = [:]
  @Published private(set) var gitStatusLoadingBookmarkIDs: Set<String> = []
  @Published private(set) var gitBatchRefreshProgress: (completed: Int, total: Int)?
  /// Нормализованные пути репозиториев, зарегистрированных в SourceTree (`browser.plist`).
  @Published private(set) var sourceTreeRepositoryPaths: Set<String> = []

  /// Панель подстраивает ширину окна при открытии деталей.
  var onDetailLayoutNeeded: ((Bool) -> Void)?

  private var gitBatchRefreshTask: Task<Void, Never>?
  private var gitStatusLoadingCounts: [String: Int] = [:]
  private var didAttemptLaunchGitRefresh = false

  private var favoriteBookmarkIDs: Set<String> {
    FavoriteListEditor.allRepositoryIDs(favoriteList)
  }

  private var lastBookmarkReaderError: SourceTreeBookmarksReader.ReaderError?
  private var languageCancellable: AnyCancellable?
  private var lastCustomActionsRefresh: Date?

  init() {
    gitStatusByBookmarkID = HelpersPersistence.RepositoryGitSnapshots.load()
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
    let candidates = Set(RepositoryBookmarkPaths.equivalenceCandidates(for: url))
    return BookmarkTreeSupport.repositories(in: roots) { item in
      guard let path = item.path else { return false }
      let stored = RepositoryBookmarkPaths.normalizedStoredPath(path)
      return candidates.contains(stored)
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

  func renameBookmarkFolder(bookmarkID: String, title: String) {
    let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return }
    guard let newID = SidecarHierarchyEditor.renameFolder(id: bookmarkID, title: trimmed, in: &roots) else { return }

    if newID != bookmarkID {
      if expandedBookmarkIDs.remove(bookmarkID) != nil {
        expandedBookmarkIDs.insert(newID)
      }
      if let tag = repositoryTagByBookmarkID.removeValue(forKey: bookmarkID) {
        repositoryTagByBookmarkID[newID] = tag
      }
      if case let .bookmarkFolder(id) = detailSelection, id == bookmarkID {
        detailSelection = .bookmarkFolder(bookmarkID: newID)
      }
    }
    persistHierarchy()
    try? SourceTreeBookmarksWriter.renameFolder(bookmarkID: bookmarkID, title: trimmed)
  }

  func dissolveFavoriteGroup(groupID: String) {
    _ = FavoriteListEditor.dissolveGroup(id: groupID, in: &favoriteList)
  }

  func dissolveBookmarkFolder(bookmarkID: String) {
    guard SidecarHierarchyEditor.dissolveFolder(id: bookmarkID, in: &roots) else { return }
    expandedBookmarkIDs.remove(bookmarkID)
    if case let .bookmarkFolder(id) = detailSelection, id == bookmarkID {
      detailSelection = nil
    }
    persistHierarchy()
  }

  func wrapRepositoriesInNewBookmarkFolder(bookmarkIDs: [String]) {
    let ids = bookmarkIDs.filter { repository(bookmarkID: $0) != nil && !isFavorite(bookmarkID: $0) }
    guard let first = ids.first else { return }
    let language = AppLanguageStore.shared.language
    let defaultTitle = L10n.string(.favoriteGroupDefault, language: language)
    guard
      let title = MacTextInputAlert.prompt(
        title: L10n.string(.bookmarkFolderCreatePromptTitle, language: language),
        message: "",
        defaultText: defaultTitle,
        okTitle: L10n.string(.favoriteGroupRenameConfirm, language: language),
        cancelTitle: L10n.string(.favoriteGroupRenameCancel, language: language)
      )
    else { return }
    let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return }
    guard let folderID = SidecarHierarchyEditor.wrapRepositoryInNewFolder(
      bookmarkID: first,
      folderTitle: trimmed,
      in: &roots
    ) else { return }
    expandedBookmarkIDs.insert(folderID)
    for bookmarkID in ids.dropFirst() {
      _ = SidecarHierarchyEditor.moveRepositoryToFolder(bookmarkID: bookmarkID, folderID: folderID, in: &roots)
    }
    persistHierarchy()
  }

  func moveRepositoriesToBookmarkFolder(bookmarkIDs: [String], folderID: String) {
    var moved = false
    for bookmarkID in bookmarkIDs where repository(bookmarkID: bookmarkID) != nil && !isFavorite(bookmarkID: bookmarkID) {
      if SidecarHierarchyEditor.moveRepositoryToFolder(bookmarkID: bookmarkID, folderID: folderID, in: &roots) {
        moved = true
      }
    }
    if moved {
      expandedBookmarkIDs.insert(folderID)
      persistHierarchy()
    }
  }

  func refreshGitStatus(inBookmarkFolder bookmarkID: String) {
    let bookmarkIDs = repositories(inBookmarkFolder: bookmarkID)
      .map(\.id)
      .filter { repository(bookmarkID: $0)?.path != nil }
    guard !bookmarkIDs.isEmpty else { return }
    refreshGitStatus(bookmarkIDs: bookmarkIDs)
  }

  /// Репозитории закладок (не избранное) для «Переместить в папку» в контекстном меню.
  func bookmarkRepositoryContextMenuTargetIDs(primaryBookmarkID: String) -> [String] {
    repositoryContextMenuTargetIDs(primaryBookmarkID: primaryBookmarkID)
      .filter { repository(bookmarkID: $0) != nil && !isFavorite(bookmarkID: $0) }
  }

  func wrapFavoriteRepositoryInNewGroup(bookmarkID: String) {
    wrapFavoriteRepositoriesInNewGroup(bookmarkIDs: [bookmarkID])
  }

  func wrapFavoriteRepositoriesInNewGroup(bookmarkIDs: [String]) {
    let ids = bookmarkIDs.filter { isFavorite(bookmarkID: $0) }
    guard let first = ids.first else { return }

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
        bookmarkID: first,
        groupTitle: trimmed,
        in: &favoriteList
      )
    else { return }

    for bookmarkID in ids.dropFirst() {
      _ = FavoriteListEditor.moveRepository(bookmarkID: bookmarkID, toGroupID: groupID, in: &favoriteList)
    }

    expandedFavoriteGroupIDs.insert(groupID)
  }

  func moveFavoriteRepositoryToGroup(bookmarkID: String, groupID: String) {
    moveFavoriteRepositoriesToGroup(bookmarkIDs: [bookmarkID], groupID: groupID)
  }

  func moveFavoriteRepositoriesToGroup(bookmarkIDs: [String], groupID: String) {
    var moved = false
    for bookmarkID in bookmarkIDs where isFavorite(bookmarkID: bookmarkID) {
      if FavoriteListEditor.moveRepository(bookmarkID: bookmarkID, toGroupID: groupID, in: &favoriteList) {
        moved = true
      }
    }
    if moved {
      expandedFavoriteGroupIDs.insert(groupID)
    }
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
    let hideFromBrowse = favoriteBookmarkIDs.filter { repository(bookmarkID: $0) != nil }
    return BookmarkTreeSupport.excludingFavoriteRepositories(from: roots, favorites: Set(hideFromBrowse))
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
    clearRepositoryListSelection()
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
      try SidecarHierarchyMigration.migrateIfNeeded()
      roots = HelpersPersistence.Hierarchy.load()
      refreshSourceTreePathRegistry()
      refreshCustomActions(force: true)
      syncExpandedBookmarkState()
      syncFavoriteBookmarkState()
      syncExpandedFavoriteGroupState()
      syncRepositoryTagState()
      syncGitSnapshotCache()
      lastBookmarkReaderError = nil
      errorMessage = nil
      clearRepositoryListSelection()
    } catch let readerError as SourceTreeBookmarksReader.ReaderError {
      lastBookmarkReaderError = readerError
      errorMessage = readerError.localizedMessage(language: AppLanguageStore.shared.language)
    } catch {
      lastBookmarkReaderError = nil
      errorMessage = error.localizedDescription
    }
  }

  /// Подтягивает новые репозитории из SourceTree в локальную иерархию (без перезаписи дерева).
  func refreshFromSourceTree() {
    isLoading = true
    defer { isLoading = false }

    refreshSourceTreePathRegistry()
    let plistURL = SourceTreeBookmarksReader.defaultPlistURL
    guard FileManager.default.fileExists(atPath: plistURL.path) else {
      let language = AppLanguageStore.shared.language
      errorMessage = L10n.string(.errorBrowserPlistMissing, language: language)
      return
    }

    do {
      let sourceTreeRoots = try SourceTreeBookmarksReader.load(from: plistURL)
      let addedCount = SourceTreeBookmarkSync.mergeMissingRepositories(
        from: sourceTreeRoots,
        into: &roots
      )
      let deduped = BookmarkTreeSupport.deduplicatedHierarchy(roots)
      if deduped != roots {
        roots = deduped
      }
      persistHierarchy()
      syncFavoriteBookmarkState()
      syncRepositoryTagState()
      syncGitSnapshotCache()
      errorMessage = nil
      lastBookmarkReaderError = nil
      _ = addedCount
    } catch let readerError as SourceTreeBookmarksReader.ReaderError {
      lastBookmarkReaderError = readerError
      errorMessage = readerError.localizedMessage(language: AppLanguageStore.shared.language)
    } catch {
      errorMessage = error.localizedDescription
    }
  }

  func isRegisteredInSourceTree(bookmarkID: String) -> Bool {
    guard let path = repository(bookmarkID: bookmarkID)?.path else { return true }
    return isRegisteredInSourceTree(path: path)
  }

  func isRegisteredInSourceTree(path: String) -> Bool {
    let target = RepositoryBookmarkPaths.normalizedStoredPath(path)
    return sourceTreeRepositoryPaths.contains { RepositoryBookmarkPaths.pathsEqual($0, target) }
  }

  private func refreshSourceTreePathRegistry() {
    let plistURL = SourceTreeBookmarksReader.defaultPlistURL
    guard FileManager.default.fileExists(atPath: plistURL.path),
          let sourceTreeRoots = try? SourceTreeBookmarksReader.load(from: plistURL)
    else {
      sourceTreeRepositoryPaths = []
      return
    }
    sourceTreeRepositoryPaths = SourceTreeBookmarkSync.normalizedRepositoryPaths(in: sourceTreeRoots)
  }

  private func persistHierarchy() {
    HelpersPersistence.Hierarchy.save(roots)
  }

  func suppressListInsertionLineBriefly() {
    suppressListInsertionLine = true
    listInsertionLineSuppressTask?.cancel()
    listInsertionLineSuppressTask = Task { @MainActor [weak self] in
      try? await Task.sleep(for: .milliseconds(450))
      guard !Task.isCancelled else { return }
      self?.suppressListInsertionLine = false
    }
  }

  func setRepositoryExportDragInProgress(_ inProgress: Bool) {
    isRepositoryExportDragInProgress = inProgress
  }

  func openInFinder(_ path: String) {
    NSWorkspace.shared.selectFile(nil, inFileViewerRootedAtPath: path)
  }

  func openInSourceTree(_ path: String) {
    SourcetreeLauncher.openRepository(at: path)
  }

  func moveTagSectionRepositories(
    section _: BookmarkTagSection,
    displayed: [BookmarkItem],
    from source: IndexSet,
    to destination: Int
  ) {
    var reordered = displayed
    reordered.move(fromOffsets: source, toOffset: destination)
    guard let from = source.first, from < displayed.count else { return }
    let movedID = displayed[from].id
    let destIndex = destination > from ? destination - 1 : destination

    let insertion: BookmarkListInsertionTarget
    if destIndex == 0 {
      guard let anchor = reordered.dropFirst().first?.id else { return }
      insertion = .before(bookmarkID: anchor)
    } else {
      insertion = .after(bookmarkID: reordered[destIndex - 1].id)
    }
    guard insertion.anchorBookmarkID != movedID else { return }
    _ = moveRepository(bookmarkID: movedID, insertion: insertion)
  }

  func moveDisplayedBookmarks(
    parentFolderID: String?,
    displayed: [BookmarkItem],
    from source: IndexSet,
    to destination: Int
  ) {
    var reordered = displayed
    reordered.move(fromOffsets: source, toOffset: destination)
    let merged = mergedVisibleSiblingOrder(parentFolderID: parentFolderID, reorderedVisible: reordered)
    SidecarHierarchyEditor.setChildren(merged, parentFolderID: parentFolderID, in: &roots)
    persistHierarchy()
  }

  private func mergedVisibleSiblingOrder(
    parentFolderID: String?,
    reorderedVisible: [BookmarkItem]
  ) -> [BookmarkItem] {
    let full = fullBookmarkSiblings(parentFolderID: parentFolderID)
    let visibleRows = Set(reorderedVisible.map(\.rowInstanceID))
    var queue = reorderedVisible
    return full.map { item in
      guard visibleRows.contains(item.rowInstanceID), !queue.isEmpty else {
        return item
      }
      return queue.removeFirst()
    }
  }

  private func visibleBookmarkSiblings(parentFolderID: String?) -> [BookmarkItem] {
    if let parentFolderID, let folder = bookmark(bookmarkID: parentFolderID) {
      return BookmarkTreeSupport.excludingFavoriteRepositories(
        from: folder.children,
        favorites: favoriteBookmarkIDs
      )
    }
    return browseRoots
  }

  private func fullBookmarkSiblings(parentFolderID: String?) -> [BookmarkItem] {
    if let parentFolderID, let folder = bookmark(bookmarkID: parentFolderID) {
      return folder.children
    }
    return roots
  }

  @discardableResult
  func moveRepository(bookmarkID: String, insertion: BookmarkListInsertionTarget) -> Bool {
    guard insertion.anchorBookmarkID != bookmarkID else { return false }
    let moved = SidecarHierarchyEditor.moveRepository(bookmarkID: bookmarkID, insertion: insertion, in: &roots)
    guard moved else { return false }
    persistHierarchy()
    revealImportedRepository(bookmarkID: bookmarkID)
    return true
  }

  @discardableResult
  func importRepositoryFromFinder(url: URL, insertion: BookmarkListInsertionTarget) -> Bool {
    guard !isHandlingHierarchyFinderDrop else { return false }
    isHandlingHierarchyFinderDrop = true
    defer { isHandlingHierarchyFinderDrop = false }

    let directoryURL = url.resolvingSymlinksInPath()

    if let existingID = repositoryBookmarkID(forFileURL: directoryURL) {
      let moved = moveRepository(bookmarkID: existingID, insertion: insertion)
      if moved {
        revealImportedRepository(bookmarkID: existingID)
      }
      return moved
    }

    let expandedPath = NSString(string: directoryURL.path).expandingTildeInPath
    if !RepositoryGitStatusReader.isGitWorkingTree(at: expandedPath) {
      guard BookmarkDropImportPrompt.shouldAddNonGitDirectory(at: directoryURL) else { return false }
      RepositoryGitStatusReader.initializeRepository(at: expandedPath)
    }

    let standardized = RepositoryBookmarkPaths.normalizedDirectoryPath(for: directoryURL)
    if SidecarHierarchyEditor.repositoryExists(normalizedPath: standardized, in: roots) {
      if let existingID = repositoryBookmarkID(forFileURL: directoryURL) {
        revealImportedRepository(bookmarkID: existingID)
        return true
      }
      return false
    }

    let bookmarkID = SidecarHierarchyEditor.addRepository(
      at: directoryURL,
      displayName: nil,
      insertion: insertion,
      in: &roots
    )
    persistHierarchy()
    revealImportedRepository(bookmarkID: bookmarkID)
    refreshGitStatus(bookmarkID: bookmarkID)
    return true
  }

  private func revealImportedRepository(bookmarkID: String) {
    guard bookmark(bookmarkID: bookmarkID) != nil else { return }
    expandAncestors(of: bookmarkID)
    expandedBookmarkIDs.insert(bookmarkID)
    if repository(bookmarkID: bookmarkID) != nil {
      listKeyboardFocusRepositoryID = bookmarkID
      clearRepositoryListSelection(keepingListFocusOn: bookmarkID)
    }
  }

  private func expandAncestors(of bookmarkID: String) {
    func parentIDs(of id: String, in items: [BookmarkItem], chain: inout [String]) -> Bool {
      for item in items {
        if item.id == id {
          return true
        }
        if !item.isRepository {
          if parentIDs(of: id, in: item.children, chain: &chain) {
            chain.append(item.id)
            return true
          }
        }
      }
      return false
    }

    var chain: [String] = []
    for root in roots {
      if parentIDs(of: bookmarkID, in: [root], chain: &chain) { break }
    }
    for folderID in chain {
      expandedBookmarkIDs.insert(folderID)
    }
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
    listKeyboardFocusRepositoryID = bookmarkID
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
    detailSelection = nil
    clearRepositoryListSelection()
  }

  /// Массовое обновление git-снимков (настройки / «При запуске»).
  func refreshAllGitStatuses() {
    guard repositoryCount > 0 else { return }
    cancelGitStatusBatchRefresh()
    beginGitStatusBatchRefresh()
  }

  func finishBookmarkLoadForLaunchIfNeeded() {
    guard !didAttemptLaunchGitRefresh else { return }
    didAttemptLaunchGitRefresh = true
    guard HelpersPersistence.GitStatusRefresh.loadOnLaunch() else { return }
    refreshAllGitStatuses()
  }

  func refreshGitStatus(bookmarkID: String) {
    refreshGitStatus(bookmarkIDs: [bookmarkID])
  }

  func refreshGitStatus(bookmarkIDs: [String]) {
    let uniqueIDs = Array(Set(bookmarkIDs))
    let pathsByID: [String: String] = uniqueIDs.reduce(into: [:]) { result, id in
      if let path = repository(bookmarkID: id)?.path {
        result[id] = path
      }
    }
    guard !pathsByID.isEmpty else { return }

    Task { @MainActor [weak self] in
      await withTaskGroup(of: Void.self) { group in
        for (bookmarkID, path) in pathsByID {
          group.addTask { @MainActor [weak self] in
            await self?.loadGitSnapshot(bookmarkID: bookmarkID, path: path)
          }
        }
      }
      self?.syncGitSnapshotCache()
    }
  }

  func refreshGitStatus(inFavoriteGroup groupID: String) {
    guard let group = favoriteGroup(withID: groupID) else { return }
    let bookmarkIDs = repositoryBookmarkIDs(in: group).filter { repository(bookmarkID: $0)?.path != nil }
    guard !bookmarkIDs.isEmpty else { return }

    let pathsByID: [String: String] = bookmarkIDs.reduce(into: [:]) { result, id in
      if let path = repository(bookmarkID: id)?.path {
        result[id] = path
      }
    }

    Task { @MainActor [weak self] in
      await withTaskGroup(of: Void.self) { group in
        for bookmarkID in bookmarkIDs {
          guard let path = pathsByID[bookmarkID] else { continue }
          group.addTask { @MainActor [weak self] in
            await self?.loadGitSnapshot(bookmarkID: bookmarkID, path: path)
          }
        }
      }
      self?.syncGitSnapshotCache()
    }
  }

  func isGitStatusLoading(bookmarkID: String) -> Bool {
    gitStatusLoadingBookmarkIDs.contains(bookmarkID)
  }

  private func markGitStatusLoading(_ bookmarkID: String) {
    let count = (gitStatusLoadingCounts[bookmarkID] ?? 0) + 1
    gitStatusLoadingCounts[bookmarkID] = count
    gitStatusLoadingBookmarkIDs.insert(bookmarkID)
  }

  private func unmarkGitStatusLoading(_ bookmarkID: String) {
    guard let count = gitStatusLoadingCounts[bookmarkID], count > 0 else { return }
    if count == 1 {
      gitStatusLoadingCounts.removeValue(forKey: bookmarkID)
      gitStatusLoadingBookmarkIDs.remove(bookmarkID)
    } else {
      gitStatusLoadingCounts[bookmarkID] = count - 1
    }
  }

  private func loadGitSnapshot(
    bookmarkID: String,
    path: String,
    countTowardBatchProgress: Bool = false
  ) async {
    markGitStatusLoading(bookmarkID)
    defer { unmarkGitStatusLoading(bookmarkID) }

    let snapshot = await Task.detached(priority: .utility) {
      RepositoryGitStatusReader.load(path: path)
    }.value

    guard !Task.isCancelled else { return }
    gitStatusByBookmarkID[bookmarkID] = snapshot
    persistGitSnapshots()
    if countTowardBatchProgress {
      advanceGitBatchRefreshProgress()
    }
  }

  private func advanceGitBatchRefreshProgress() {
    guard let progress = gitBatchRefreshProgress else { return }
    let completed = min(progress.completed + 1, progress.total)
    gitBatchRefreshProgress = (completed, progress.total)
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
    var workingList = favoriteList
    if FavoriteListEditor.allRepositoryIDs(workingList).isEmpty {
      let recovered = HelpersPersistence.Favorites.recoveredListCandidate()
      if !recovered.isEmpty {
        workingList = recovered
      }
    }

    let repoIDs = BookmarkTreeSupport.allRepositoryIDs(in: roots)
    let pathToCurrentID = repositoryPathToBookmarkID()
    let legacyIDToPath = mergedLegacyRepositoryIDToPath()
    let snapshotSubstitutions = favoriteIDSubstitutions(for: workingList, validRepositoryIDs: repoIDs)
    let remapped = FavoriteListEditor.remapRepositoryIDs(
      workingList,
      validRepositoryIDs: repoIDs,
      pathToCurrentID: pathToCurrentID,
      legacyIDToPath: legacyIDToPath,
      idSubstitutions: snapshotSubstitutions
    )
    var pruned = FavoriteListEditor.prune(remapped, validRepositoryIDs: repoIDs)

    if !FavoriteListEditor.allRepositoryIDs(workingList).isEmpty,
       FavoriteListEditor.allRepositoryIDs(pruned).isEmpty
    {
      let legacy = HelpersPersistence.Favorites.recoveredListCandidate()
      if !legacy.isEmpty, legacy != workingList {
        let legacyRemapped = FavoriteListEditor.remapRepositoryIDs(
          legacy,
          validRepositoryIDs: repoIDs,
          pathToCurrentID: pathToCurrentID,
          legacyIDToPath: legacyIDToPath,
          idSubstitutions: snapshotSubstitutions
        )
        let legacyPruned = FavoriteListEditor.prune(legacyRemapped, validRepositoryIDs: repoIDs)
        if !FavoriteListEditor.allRepositoryIDs(legacyPruned).isEmpty {
          pruned = legacyPruned
        }
      }
    }

    if pruned != favoriteList {
      favoriteList = pruned
    }
    syncExpandedFavoriteGroupState()
  }

  private func repositoryPathToBookmarkID() -> [String: String] {
    BookmarkTreeSupport.repositories(in: roots, where: { _ in true }).reduce(into: [:]) { result, item in
      guard let path = item.path else { return }
      result[RepositoryBookmarkPaths.normalizedStoredPath(path)] = item.id
    }
  }

  private func mergedLegacyRepositoryIDToPath() -> [String: String] {
    var map = FavoriteListEditor.legacyIDToPathMap(in: roots)
    if let plistRoots = try? SourceTreeBookmarksReader.load() {
      for (id, path) in FavoriteListEditor.legacyIDToPathMap(in: plistRoots) where map[id] == nil {
        map[id] = path
      }
    }
    return map
  }

  private func favoriteIDSubstitutions(for list: [FavoriteListItem], validRepositoryIDs: Set<String>) -> [String: String] {
    let obsolete = Set(FavoriteListEditor.repositoryIDsInOrder(list)).subtracting(validRepositoryIDs)
    guard !obsolete.isEmpty else { return [:] }
    var currentSnapshots = HelpersPersistence.RepositoryGitSnapshots.load()
    for (id, snap) in gitStatusByBookmarkID where validRepositoryIDs.contains(id) {
      currentSnapshots[id] = snap
    }
    return FavoriteListEditor.obsoleteIDSubstitutions(
      obsoleteIDs: obsolete,
      validRepositoryIDs: validRepositoryIDs,
      currentSnapshots: currentSnapshots
    )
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

  private func syncGitSnapshotCache() {
    let validIDs = Set(BookmarkTreeSupport.allRepositoryIDs(in: roots))
    let pruned = HelpersPersistence.RepositoryGitSnapshots.prune(gitStatusByBookmarkID, validBookmarkIDs: validIDs)
    if pruned != gitStatusByBookmarkID {
      gitStatusByBookmarkID = pruned
      persistGitSnapshots()
    }
  }

  private func cancelGitStatusBatchRefresh() {
    gitBatchRefreshTask?.cancel()
    gitBatchRefreshTask = nil
    gitBatchRefreshProgress = nil
  }

  private func orderedRepositoryBookmarkIDsForGitRefresh() -> [String] {
    let favoriteOrdered = FavoriteListEditor.repositoryIDsInOrder(favoriteList)
    let treeRepoIDs = BookmarkTreeSupport.depthFirst(roots).filter(\.isRepository).map(\.id)
    let treeRepoIDSet = Set(treeRepoIDs)

    func isScannable(_ bookmarkID: String) -> Bool {
      treeRepoIDSet.contains(bookmarkID) && repository(bookmarkID: bookmarkID)?.path != nil
    }

    var ordered: [String] = []
    var seen = Set<String>()

    func appendQueue(_ ids: [String]) {
      for id in ids {
        guard isScannable(id), !seen.contains(id) else { continue }
        seen.insert(id)
        ordered.append(id)
      }
    }

    appendQueue(favoriteOrdered.filter { repositoryTagByBookmarkID[$0] != nil })
    appendQueue(favoriteOrdered.filter { repositoryTagByBookmarkID[$0] == nil })
    appendQueue(
      treeRepoIDs.filter { !favoriteBookmarkIDs.contains($0) && repositoryTagByBookmarkID[$0] != nil }
    )
    appendQueue(treeRepoIDs)
    return ordered
  }

  private func beginGitStatusBatchRefresh() {
    let orderedIDs = orderedRepositoryBookmarkIDsForGitRefresh()
    guard !orderedIDs.isEmpty else { return }

    let pathsByID: [String: String] = orderedIDs.reduce(into: [:]) { result, id in
      if let path = repository(bookmarkID: id)?.path {
        result[id] = path
      }
    }

    gitBatchRefreshProgress = (0, orderedIDs.count)

    gitBatchRefreshTask = Task { @MainActor [weak self] in
      await withTaskGroup(of: Void.self) { group in
        for bookmarkID in orderedIDs {
          guard let path = pathsByID[bookmarkID] else { continue }
          group.addTask { @MainActor [weak self] in
            await self?.loadGitSnapshot(
              bookmarkID: bookmarkID,
              path: path,
              countTowardBatchProgress: true
            )
          }
        }
      }

      self?.syncGitSnapshotCache()
      self?.gitBatchRefreshProgress = nil
      self?.gitBatchRefreshTask = nil
    }
  }

  private func persistGitSnapshots() {
    HelpersPersistence.RepositoryGitSnapshots.save(gitStatusByBookmarkID)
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
      return item.withChildren(filteredChildren)
    }
    return nil
  }
}