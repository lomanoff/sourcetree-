import Foundation

enum LegacyPreferencesMigration {
  private static let migratedKey = "Helpers.migratedFromSidecarBundle"
  private static let legacyPreferencesName = "com.local.SourceTreeSidecar.plist"

  static func runIfNeeded() {
    guard !UserDefaults.standard.bool(forKey: migratedKey) else { return }
    UserDefaults.standard.set(true, forKey: migratedKey)

    let plist = FileManager.default.homeDirectoryForCurrentUser
      .appendingPathComponent("Library/Preferences/\(legacyPreferencesName)")
    guard let dict = NSDictionary(contentsOf: plist) as? [String: Any] else { return }

    for (key, value) in dict where key.hasPrefix("Helpers.") || key.hasPrefix("Sidecar.") {
      guard UserDefaults.standard.object(forKey: key) == nil else { continue }
      UserDefaults.standard.set(value, forKey: key)
    }
  }
}