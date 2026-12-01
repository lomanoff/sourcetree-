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
      if key == "Helpers.favoriteListV1" {
        mergeEmptyFavoriteListFromLegacy(value)
        continue
      }
      guard UserDefaults.standard.object(forKey: key) == nil else { continue }
      UserDefaults.standard.set(value, forKey: key)
    }
  }

  private static func mergeEmptyFavoriteListFromLegacy(_ legacyValue: Any) {
    let listKey = "Helpers.favoriteListV1"
    if let current = UserDefaults.standard.data(forKey: listKey),
       let list = try? JSONDecoder().decode([FavoriteListItem].self, from: current),
       !FavoriteListEditor.allRepositoryIDs(list).isEmpty
    {
      return
    }

    let legacyData: Data?
    if let raw = legacyValue as? Data {
      legacyData = raw
    } else if let string = legacyValue as? String {
      legacyData = string.data(using: .utf8)
    } else {
      legacyData = nil
    }
    guard let legacyData,
          let legacyList = try? JSONDecoder().decode([FavoriteListItem].self, from: legacyData),
          !FavoriteListEditor.allRepositoryIDs(legacyList).isEmpty
    else {
      return
    }
    UserDefaults.standard.set(legacyData, forKey: listKey)
  }
}