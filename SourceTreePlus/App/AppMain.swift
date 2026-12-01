import AppKit

@main
enum AppMain {
  static func main() {
    LegacyPreferencesMigration.runIfNeeded()
    HelpersPersistence.Favorites.repairEmptyListFromLegacySidecarIfNeeded()

    if let bundleID = Bundle.main.bundleIdentifier {
      let others = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
      for app in others where app.processIdentifier != getpid() {
        app.forceTerminate()
      }
    }

    let app = NSApplication.shared
    app.setActivationPolicy(.regular)
    let delegate = AppDelegate()
    app.delegate = delegate
    app.run()
  }
}