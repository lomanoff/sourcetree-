import AppKit

enum SourcetreeApp {
  static let bundleIDs = [
    "com.torusknot.SourceTreeNotMAS",
    "com.torusknot.SourceTreeMac",
    "com.atlassian.sourcetree",
  ]

  static func applicationURL() -> URL? {
    for bundleID in bundleIDs {
      if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
        return url
      }
    }
    let defaultPath = "/Applications/Sourcetree.app"
    if FileManager.default.fileExists(atPath: defaultPath) {
      return URL(fileURLWithPath: defaultPath, isDirectory: true)
    }
    return nil
  }

  static func runningApplication() -> NSRunningApplication? {
    for id in bundleIDs {
      if let app = NSRunningApplication.runningApplications(withBundleIdentifier: id).first {
        return app
      }
    }
    return NSWorkspace.shared.runningApplications.first {
      ($0.localizedName ?? "").lowercased() == "sourcetree"
    }
  }
}