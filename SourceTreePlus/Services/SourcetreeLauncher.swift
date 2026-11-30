import AppKit
import Foundation

enum SourcetreeLauncher {
  @MainActor
  static func launchApplication() {
    guard let appURL = SourcetreeApp.applicationURL() else { return }
    let configuration = NSWorkspace.OpenConfiguration()
    configuration.activates = true
    configuration.promptsUserIfNeeded = true
    NSWorkspace.shared.openApplication(at: appURL, configuration: configuration)
  }

  @MainActor
  static func openRepository(at path: String) {
    let expanded = NSString(string: path).expandingTildeInPath
    guard FileManager.default.fileExists(atPath: expanded) else { return }

    guard let appURL = SourcetreeApp.applicationURL() else {
      NSWorkspace.shared.open(URL(fileURLWithPath: expanded, isDirectory: true))
      return
    }

    // Sourcetree reliably opens via `open -a /Applications/Sourcetree.app <path>`.
    openRepositoryWithOpenCommand(appURL: appURL, repositoryPath: expanded)
  }

  @MainActor
  private static func openRepositoryWithOpenCommand(appURL: URL, repositoryPath: String) {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/open")
    process.arguments = ["-a", appURL.path, repositoryPath]
    do {
      try process.run()
    } catch {
      let repoURL = URL(fileURLWithPath: repositoryPath, isDirectory: true)
      let configuration = NSWorkspace.OpenConfiguration()
      configuration.activates = true
      configuration.promptsUserIfNeeded = true
      NSWorkspace.shared.open([repoURL], withApplicationAt: appURL, configuration: configuration)
    }
  }
}