import Foundation

enum FavoritesLayoutMode: String, CaseIterable, Identifiable, Hashable {
  case manual
  case byTag

  var id: String { rawValue }
}