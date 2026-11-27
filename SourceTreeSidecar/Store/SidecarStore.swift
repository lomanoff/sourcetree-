import AppKit
import Combine
import Foundation

@MainActor
final class SidecarStore: ObservableObject {
  @Published private(set) var roots: [BookmarkItem] = []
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

  private var favoriteBookmarkIDs: Set<String> {
    Set(favoriteBookmarkOrder)
  }

  private var sourcetreeMonitorTimer: Timer?

  private var trimmedSearch: String {
    searchText.trimmingCharacters(in: .whitespacesAndNewlines)
  }

  var showsFavoritesSection: Bool {
    trimmedSearch.isEmpty && !favoriteRepositories.isEmpty
  }

  var favoriteRepositories: [BookmarkItem] {
    favoriteBookmarkOrder.compactMap { repository(bookmarkID: $0) }
  }

  func repository(bookmarkID: String) -> BookmarkItem? {
    BookmarkTreeSupport.repositories(in: roots) { $0.id == bookmarkID }.first
  }

  func moveFavorites(from source: IndexSet, to destination: Int) {
    favoriteBookmarkOrder.move(fromOffsets: source, toOffset: destination)
  }

  var filteredRoots: [BookmarkItem] {
    let query = trimmedSearch
    guard !query.isEmpty else {
      return BookmarkTreeSupport.excludingFavoriteRepositories(from: roots, favorites: favoriteBookmarkIDs)
    }
    return roots.compactMap { filter($0, query: query.lowercased()) }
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

  func reload() {
    isLoading = true
    defer { isLoading = false }

    do {
      let url = SourceTreeBookmarksReader.defaultPlistURL
      guard FileManager.default.fileExists(atPath: url.path) else {
        throw SourceTreeBookmarksReader.ReaderError.fileMissing
      }
      roots = try SourceTreeBookmarksReader.load(from: url)
      syncExpandedBookmarkState()
      syncFavoriteBookmarkState()
      errorMessage = nil
    } catch {
      roots = []
      errorMessage = error.localizedDescription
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