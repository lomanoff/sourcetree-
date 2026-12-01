import Foundation

enum RepositoryBookmarkPaths {
  static func normalizedDirectoryPath(for url: URL) -> String {
    let resolved = url.resolvingSymlinksInPath().standardizedFileURL
    return normalizedStoredPath(resolved.path)
  }

  static func normalizedStoredPath(_ path: String) -> String {
    let expanded = NSString(string: path).expandingTildeInPath
    return NSString(string: expanded).standardizingPath
  }

  static func pathsEqual(_ lhs: String, _ rhs: String) -> Bool {
    normalizedStoredPath(lhs) == normalizedStoredPath(rhs)
  }

  /// Варианты пути (/var vs /private/var) для сопоставления после drop из Finder.
  static func equivalenceCandidates(for url: URL) -> [String] {
    let base = normalizedDirectoryPath(for: url)
    var out = Set([base])
    if base.hasPrefix("/private/") {
      out.insert(String(base.dropFirst("/private".count)))
    } else if base.hasPrefix("/var/") {
      out.insert("/private" + base)
    }
    return Array(out)
  }
}

/// Позиция вставки между соседними закладками в одном списке.
enum BookmarkListInsertionTarget: Equatable {
  case before(bookmarkID: String)
  case after(bookmarkID: String)

  var anchorBookmarkID: String {
    switch self {
    case let .before(id), let .after(id): return id
    }
  }
}