import Foundation

enum RepositoryGitStatusReader {
  static func isGitWorkingTree(at path: String) -> Bool {
    let repoPath = NSString(string: path).expandingTildeInPath
    return gitOutput(repoPath: repoPath, arguments: ["rev-parse", "--is-inside-work-tree"]) == "true"
  }

  static func initializeRepository(at path: String) {
    let repoPath = NSString(string: path).expandingTildeInPath
    _ = gitOutput(repoPath: repoPath, arguments: ["init"])
  }

  static func load(path: String) -> RepositoryGitSnapshot {
    let repoPath = NSString(string: path).expandingTildeInPath
    guard FileManager.default.fileExists(atPath: repoPath) else {
      return RepositoryGitSnapshot()
    }
    guard gitOutput(repoPath: repoPath, arguments: ["rev-parse", "--is-inside-work-tree"]) == "true" else {
      return RepositoryGitSnapshot()
    }

    var snapshot = RepositoryGitSnapshot(isGitRepository: true)
    snapshot.branch = gitOutput(repoPath: repoPath, arguments: ["rev-parse", "--abbrev-ref", "HEAD"])
    let remoteURL = gitOutput(repoPath: repoPath, arguments: ["remote", "get-url", "origin"])
    snapshot.remoteAvailability = remoteAvailability(repoPath: repoPath, remoteURL: remoteURL)

    if let porcelain = gitOutput(repoPath: repoPath, arguments: ["status", "--porcelain"]) {
      snapshot.dirtyFileCount = porcelain.split(separator: "\n", omittingEmptySubsequences: true).count
    }

    if let stashList = gitOutput(repoPath: repoPath, arguments: ["stash", "list"]) {
      snapshot.stashEntryCount = stashList.split(separator: "\n", omittingEmptySubsequences: true).count
    }

    let upstream = gitOutput(repoPath: repoPath, arguments: ["rev-parse", "--abbrev-ref", "@{upstream}"])
    snapshot.hasUpstream = upstream != nil && !(upstream?.isEmpty ?? true)

    if snapshot.hasUpstream,
       let counts = gitOutput(repoPath: repoPath, arguments: ["rev-list", "--left-right", "--count", "@{upstream}...HEAD"])
    {
      let parts = counts.split(separator: "\t").compactMap { Int($0) }
      if parts.count == 2 {
        snapshot.behind = parts[0]
        snapshot.ahead = parts[1]
      }
    }

    return snapshot
  }

  private static let remoteFetchTimeout: TimeInterval = 20

  private static func remoteAvailability(repoPath: String, remoteURL: String?) -> RemoteAvailability {
    guard let remoteURL, !remoteURL.isEmpty else { return .none }
    let status = gitExitStatus(
      repoPath: repoPath,
      arguments: ["fetch", "--quiet", "origin"],
      timeout: remoteFetchTimeout
    )
    switch status {
    case .some(0): return .available
    case .some: return .unavailable
    case nil: return .unavailable
    }
  }

  private static func gitExitStatus(
    repoPath: String,
    arguments: [String],
    timeout: TimeInterval
  ) -> Int32? {
    let task = Process()
    task.executableURL = URL(fileURLWithPath: "/usr/bin/git")
    task.arguments = ["-C", repoPath] + arguments
    task.currentDirectoryURL = URL(fileURLWithPath: repoPath, isDirectory: true)
    task.standardOutput = Pipe()
    task.standardError = Pipe()
    do {
      try task.run()
    } catch {
      return nil
    }

    let group = DispatchGroup()
    group.enter()
    DispatchQueue.global(qos: .utility).async {
      task.waitUntilExit()
      group.leave()
    }
    if group.wait(timeout: .now() + timeout) == .timedOut {
      task.terminate()
      return nil
    }
    return task.terminationStatus
  }

  private static func gitOutput(repoPath: String, arguments: [String]) -> String? {
    let task = Process()
    task.executableURL = URL(fileURLWithPath: "/usr/bin/git")
    task.arguments = ["-C", repoPath] + arguments
    task.currentDirectoryURL = URL(fileURLWithPath: repoPath, isDirectory: true)
    let pipe = Pipe()
    task.standardOutput = pipe
    task.standardError = Pipe()
    do {
      try task.run()
    } catch {
      return nil
    }
    task.waitUntilExit()
    guard task.terminationStatus == 0 else { return nil }
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    return String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines)
  }
}