import Foundation

enum BookmarkTreeSupport {
  static func allRepositoryIDs(in items: [BookmarkItem]) -> Set<String> {
    items.reduce(into: Set<String>()) { result, item in
      collectRepositoryIDs(from: item, into: &result)
    }
  }

  static func repositories(
    in items: [BookmarkItem],
    where predicate: (BookmarkItem) -> Bool
  ) -> [BookmarkItem] {
    var result: [BookmarkItem] = []
    collectRepositories(from: items, into: &result, where: predicate)
    return result
  }

  static func excludingFavoriteRepositories(
    from items: [BookmarkItem],
    favorites: Set<String>
  ) -> [BookmarkItem] {
    items.compactMap { pruneFavorites(from: $0, favorites: favorites) }
  }

  static func depthFirst(_ items: [BookmarkItem]) -> [BookmarkItem] {
    var result: [BookmarkItem] = []
    func walk(_ nodes: [BookmarkItem]) {
      for node in nodes {
        result.append(node)
        if !node.isRepository {
          walk(node.children)
        }
      }
    }
    walk(items)
    return result
  }

  /// Убирает повторяющиеся группы и репозитории (по id, путям и структуре папки).
  static func deduplicatedHierarchy(_ roots: [BookmarkItem]) -> [BookmarkItem] {
    var globalFolderIDs = Set<String>()
    return deduplicateSiblings(roots, globalFolderIDs: &globalFolderIDs)
  }

  static func bookmark(withID id: String, in items: [BookmarkItem]) -> BookmarkItem? {
    for item in items {
      if item.id == id { return item }
      if let child = bookmark(withID: id, in: item.children) { return child }
    }
    return nil
  }

  private static func collectRepositoryIDs(from item: BookmarkItem, into result: inout Set<String>) {
    if item.isRepository {
      result.insert(item.id)
      return
    }
    item.children.forEach { collectRepositoryIDs(from: $0, into: &result) }
  }

  private static func collectRepositories(
    from items: [BookmarkItem],
    into result: inout [BookmarkItem],
    where predicate: (BookmarkItem) -> Bool
  ) {
    for item in items {
      if item.isRepository {
        if predicate(item) { result.append(item) }
      } else {
        collectRepositories(from: item.children, into: &result, where: predicate)
      }
    }
  }

  private static func deduplicateSiblings(
    _ items: [BookmarkItem],
    globalFolderIDs: inout Set<String>
  ) -> [BookmarkItem] {
    var seenFolderIDs = Set<String>()
    var seenFolderStructures = Set<String>()
    var seenRepositoryIDs = Set<String>()
    var seenRepositoryPaths = Set<String>()
    var result: [BookmarkItem] = []

    for item in items {
      if item.isRepository {
        guard let path = item.path else { continue }
        let normalized = RepositoryBookmarkPaths.normalizedStoredPath(path)
        if seenRepositoryIDs.contains(item.id) || seenRepositoryPaths.contains(normalized) {
          continue
        }
        seenRepositoryIDs.insert(item.id)
        seenRepositoryPaths.insert(normalized)
        result.append(item)
        continue
      }

      if seenFolderIDs.contains(item.id) || globalFolderIDs.contains(item.id) {
        continue
      }
      let structureKey = folderStructureSignature(item)
      if seenFolderStructures.contains(structureKey) {
        continue
      }

      seenFolderIDs.insert(item.id)
      globalFolderIDs.insert(item.id)
      seenFolderStructures.insert(structureKey)

      let children = deduplicateSiblings(item.children, globalFolderIDs: &globalFolderIDs)
      result.append(item.withChildren(children))
    }

    return result
  }

  /// Сигнатура дерева папки (имена вложенных папок + нормализованные пути репозиториев).
  private static func folderStructureSignature(_ folder: BookmarkItem) -> String {
    guard !folder.isRepository else { return "repo:\(folder.id)" }
    var parts: [String] = ["folder:\(normalizedFolderName(folder.name))"]
    for child in folder.children {
      if child.isRepository, let path = child.path {
        parts.append("path:\(RepositoryBookmarkPaths.normalizedStoredPath(path))")
      } else if !child.isRepository {
        parts.append(folderStructureSignature(child))
      }
    }
    parts.sort()
    return parts.joined(separator: "|")
  }

  private static func normalizedFolderName(_ name: String) -> String {
    name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
  }

  private static func pruneFavorites(from item: BookmarkItem, favorites: Set<String>) -> BookmarkItem? {
    if item.isRepository {
      return favorites.contains(item.id) ? nil : item
    }

    let children = item.children.compactMap { pruneFavorites(from: $0, favorites: favorites) }
    guard !children.isEmpty else { return nil }
    return item.withChildren(children)
  }
}