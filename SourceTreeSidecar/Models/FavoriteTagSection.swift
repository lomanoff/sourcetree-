import Foundation

struct FavoriteTagSection: Identifiable, Equatable {
  let tag: RepositoryTagColor?
  var repositoryIDs: [String]

  var id: String {
    tag?.rawValue ?? "untagged"
  }
}