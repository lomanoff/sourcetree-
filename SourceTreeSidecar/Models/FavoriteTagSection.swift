import Foundation

enum BookmarkTagSectionScope: String {
  case favorites
  case browse
}

struct BookmarkTagSection: Identifiable, Equatable {
  let scope: BookmarkTagSectionScope
  let tag: RepositoryTagColor?
  var bookmarkIDs: [String]

  /// Уникален в одном `List` (избранное и закладки рядом — без коллизий `untagged` / цвета).
  var id: String {
    "\(scope.rawValue).\(tag?.rawValue ?? "untagged")"
  }
}
