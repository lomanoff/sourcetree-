import Foundation

enum BookmarkDetailSelection: Equatable {
  case repository(bookmarkID: String)
  /// Группа только в избранном (FavoriteListItem).
  case favoriteGroup(groupID: String)
  /// Папка в дереве закладок SourceTree.
  case bookmarkFolder(bookmarkID: String)
}