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

  private static func pruneFavorites(from item: BookmarkItem, favorites: Set<String>) -> BookmarkItem? {
    if item.isRepository {
      return favorites.contains(item.id) ? nil : item
    }

    let children = item.children.compactMap { pruneFavorites(from: $0, favorites: favorites) }
    guard !children.isEmpty else { return nil }
    return .folder(id: item.id, name: item.name, children: children)
  }
}