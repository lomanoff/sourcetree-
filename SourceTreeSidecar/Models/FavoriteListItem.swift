import Foundation

struct FavoriteListItem: Identifiable, Codable, Equatable {
  let id: String
  var kind: Kind

  enum Kind: Codable, Equatable {
    case repository(bookmarkID: String)
    case group(title: String, children: [FavoriteListItem])
  }

  var isGroup: Bool {
    if case .group = kind { return true }
    return false
  }

  static func repository(_ bookmarkID: String) -> FavoriteListItem {
    FavoriteListItem(id: bookmarkID, kind: .repository(bookmarkID: bookmarkID))
  }

  static func group(title: String, children: [FavoriteListItem]) -> FavoriteListItem {
    FavoriteListItem(id: UUID().uuidString, kind: .group(title: title, children: children))
  }
}