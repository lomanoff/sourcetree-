import Foundation

struct SourceTreeCustomAction: Identifiable, Hashable {
  let id: String
  let name: String
  let targetPath: String
  let parameters: String
  let isRepositoryAction: Bool
}