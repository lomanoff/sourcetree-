import Foundation

enum SourceTreeBookmarkSync {
  static func normalizedRepositoryPaths(in roots: [BookmarkItem]) -> Set<String> {
    Set(
      BookmarkTreeSupport.repositories(in: roots, where: { _ in true }).compactMap(\.path).map {
        RepositoryBookmarkPaths.normalizedStoredPath($0)
      }
    )
  }

  static func allRepositoryLeaves(in roots: [BookmarkItem]) -> [BookmarkItem] {
    BookmarkTreeSupport.repositories(in: roots, where: { _ in true })
  }

  /// Добавляет в нашу иерархию репозитории из SourceTree, которых ещё нет по пути.
  static func mergeMissingRepositories(from sourceTreeRoots: [BookmarkItem], into sidecarRoots: inout [BookmarkItem]) -> Int {
    var known = normalizedRepositoryPaths(in: sidecarRoots)
    let missing = allRepositoryLeaves(in: sourceTreeRoots).filter { repo in
      guard let path = repo.path else { return false }
      let normalized = RepositoryBookmarkPaths.normalizedStoredPath(path)
      return !known.contains(normalized)
    }

    guard !missing.isEmpty else { return 0 }

    for repo in missing {
      guard let path = repo.path else { continue }
      known.insert(RepositoryBookmarkPaths.normalizedStoredPath(path))
      sidecarRoots.append(repo)
    }
    return missing.count
  }
}