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
    let repoURL = URL(fileURLWithPath: expanded, isDirectory: true)
    guard FileManager.default.fileExists(atPath: expanded) else { return }

    guard let appURL = SourcetreeApp.applicationURL() else {
      NSWorkspace.shared.open(repoURL)
      return
    }

    let configuration = NSWorkspace.OpenConfiguration()
    configuration.activates = true
    configuration.promptsUserIfNeeded = true
    NSWorkspace.shared.open([repoURL], withApplicationAt: appURL, configuration: configuration)
  }
}