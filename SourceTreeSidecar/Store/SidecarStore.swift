import AppKit
import Combine
import Foundation

@MainActor
final class SidecarStore: ObservableObject {
  @Published private(set) var roots: [BookmarkItem] = []
  @Published private(set) var sourcetreeCustomActions: [SourceTreeCustomAction] = []
  @Published var errorMessage: String?
  @Published var isLoading = false
  /// По умолчанию выкл. — иначе окно уезжает к краю экрана и его легко «потерять».
  @Published var stickToSourcetree = false
  @Published var stickVerticalAlignment: StickVerticalAlignment = .center
  /// Можно включить прилипание только когда Sourcetree на экране.
  @Published private(set) var canStickToSourcetree = false
  @Published var stickPermissionMissing: [SidecarPermissions.Kind] = []
  @Published var searchText = ""
  @Published var expandedBookmarkIDs: Set<String> = HelpersPersistence.Bookmarks.load() {
    didSet { HelpersPersistence.Bookmarks.save(expandedBookmarkIDs) }
  }
  @Published var favoriteBookmarkOrder: [String] = HelpersPersistence.Favorites.loadOrder() {
    didSet { HelpersPersistence.Favorites.saveOrder(favoriteBookmarkOrder) }
  }
  @Published var repositoryTagByBookmarkID: [String: RepositoryTagColor] = HelpersPersistence.RepositoryTags.load() {
    didSet { HelpersPersistence.RepositoryTags.save(repositoryTagByBookmarkID) }
  }
  @Published var favoritesLayout: FavoritesLayoutMode = HelpersPersistence.Favorites.loadLayout() {
    didSet { HelpersPersistence.Favorites.saveLayout(favoritesLayout) }
  }
  /// Строка под открытым контекстным меню (как выделение в Finder).
  @Published var contextMenuBookmarkID: String?

  private var favoriteBookmarkIDs: Set<String> {
    Set(favoriteBookmarkOrder)
  }

  private var sourcetreeMonitorTimer: Timer?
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
    !isSearchActive && !favoriteRepositories.isEmpty
  }

  var favoriteRepositories: [BookmarkItem] {
    favoriteBookmarkOrder.compactMap { repository(bookmarkID: $0) }
  }

  func repository(bookmarkID: String) -> BookmarkItem? {
    BookmarkTreeSupport.repositories(in: roots) { $0.id == bookmarkID }.first
  }

  func bookmark(bookmarkID: String) -> BookmarkItem? {
    BookmarkTreeSupport.bookmark(withID: bookmarkID, in: roots)
  }

  func moveFavorites(from source: IndexSet, to destination: Int) {
    favoriteBookmarkOrder.move(fromOffsets: source, toOffset: destination)
  }

  var favoriteTagSections: [BookmarkTagSection] {
    guard favoritesLayout == .byTag else { return [] }
    return tagSections(scope: .favorites, orderedBookmarkIDs: favoriteBookmarkOrder)
  }

  var browseTagSections: [BookmarkTagSection] {
    guard favoritesLayout == .byTag else { return [] }
    let ids = BookmarkTreeSupport.depthFirst(browseRoots).filter(\.isRepository).map(\.id)
    return tagSections(scope: .browse, orderedBookmarkIDs: ids)
  }

  func moveFavorites(inSectionTag tag: RepositoryTagColor?, from source: IndexSet, to destination: Int) {
    var sections = favoriteTagSections
    guard let index = sections.firstIndex(where: { $0.tag == tag }) else { return }
    sections[index].bookmarkIDs.move(fromOffsets: source, toOffset: destination)
    favoriteBookmarkOrder = sections.flatMap(\.bookmarkIDs)
  }

  func tag(for bookmarkID: String) -> RepositoryTagColor? {
    repositoryTagByBookmarkID[bookmarkID]
  }

  func repositories(in section: BookmarkTagSection) -> [BookmarkItem] {
    section.bookmarkIDs.compactMap { repository(bookmarkID: $0) }
  }

  private func tagSections(
    scope: BookmarkTagSectionScope,
    orderedBookmarkIDs: [String]
  ) -> [BookmarkTagSection] {
    var buckets: [RepositoryTagColor?: [String]] = [:]
    for id in orderedBookmarkIDs {
      let tag = repositoryTagByBookmarkID[id]
      buckets[tag, default: []].append(id)
    }

    var sections: [BookmarkTagSection] = []
    for color in RepositoryTagColor.allCases {
      if let ids = buckets[color], !ids.isEmpty {
        sections.append(BookmarkTagSection(scope: scope, tag: color, bookmarkIDs: ids))
      }
    }
    if let untagged = buckets[nil], !untagged.isEmpty {
      sections.append(BookmarkTagSection(scope: scope, tag: nil, bookmarkIDs: untagged))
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

  func beginSourcetreeAvailabilityMonitoring() {
    guard sourcetreeMonitorTimer == nil else { return }
    refreshSourcetreeAvailability()
    refreshStickPermissions()

    let timer = Timer.scheduledTimer(withTimeInterval: 1.2, repeats: true) { [weak self] _ in
      Task { @MainActor in
        self?.refreshSourcetreeAvailability()
      }
    }
    RunLoop.main.add(timer, forMode: .common)
    sourcetreeMonitorTimer = timer

    NotificationCenter.default.addObserver(
      forName: NSApplication.didBecomeActiveNotification,
      object: nil,
      queue: .main
    ) { [weak self] _ in
      Task { @MainActor in
        self?.refreshStickPermissions()
      }
    }
  }

  func refreshStickPermissions(positioningFailed: Bool? = nil) {
    guard stickToSourcetree else {
      if !stickPermissionMissing.isEmpty { stickPermissionMissing = [] }
      return
    }
    let failed = positioningFailed ?? !SourcetreeWindowTracker.canStickNow
    let missing = SidecarPermissions.missingForStick(detectingFrame: failed)
    if stickPermissionMissing != missing {
      stickPermissionMissing = missing
    }
  }

  func refreshSourcetreeAvailability() {
    let running = SourcetreeWindowTracker.runningSourcetreeApplication() != nil
    canStickToSourcetree = running

    if !running, stickToSourcetree {
      stickToSourcetree = false
    }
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
    if let index = favoriteBookmarkOrder.firstIndex(of: bookmarkID) {
      favoriteBookmarkOrder.remove(at: index)
    } else {
      favoriteBookmarkOrder.append(bookmarkID)
    }
  }

  func isFavorite(bookmarkID: String) -> Bool {
    favoriteBookmarkIDs.contains(bookmarkID)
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
    let pruned = HelpersPersistence.Favorites.pruneOrder(favoriteBookmarkOrder, validRepositoryIDs: repoIDs)
    if pruned != favoriteBookmarkOrder {
      favoriteBookmarkOrder = pruned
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