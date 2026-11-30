import Foundation

enum RemoteAvailability: String, Equatable, Codable {
  case none
  case available
  case unavailable
}

struct RepositoryGitSnapshot: Equatable, Codable {
  var isGitRepository = false
  var branch: String?
  var remoteAvailability: RemoteAvailability = .none
  var dirtyFileCount = 0
  var stashEntryCount = 0
  var ahead = 0
  var behind = 0
  var hasUpstream = false
}

extension RepositoryGitSnapshot {
  var hasUncommittedChanges: Bool { dirtyFileCount > 0 }
  var hasStashEntries: Bool { stashEntryCount > 0 }
  var hasUnpushedCommits: Bool { ahead > 0 }
  var hasUnpulledCommits: Bool { behind > 0 }
}

enum RepositoryGitCommand: String, CaseIterable, Identifiable {
  case pull
  case fetch
  case push
  case commit

  var id: String { rawValue }

  var systemImage: String {
    switch self {
    case .pull: return "arrow.down.circle"
    case .fetch: return "arrow.triangle.2.circlepath.circle"
    case .push: return "arrow.up.circle"
    case .commit: return "checkmark.circle"
    }
  }

  var gitArguments: [String]? {
    switch self {
    case .pull: return ["pull", "--ff-only"]
    case .fetch: return ["fetch"]
    case .push: return ["push"]
    case .commit: return nil
    }
  }
}