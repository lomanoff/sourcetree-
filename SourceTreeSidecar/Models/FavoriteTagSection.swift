import Foundation

struct BookmarkTagSection: Identifiable, Equatable {
  let tag: RepositoryTagColor?
  var bookmarkIDs: [String]

  var id: String {
    tag?.rawValue ?? "untagged"
  }
}