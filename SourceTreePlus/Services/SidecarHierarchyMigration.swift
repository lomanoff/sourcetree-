import Foundation

enum SidecarHierarchyMigration {
  static func migrateIfNeeded() throws {
    guard !HelpersPersistence.Hierarchy.hasMigrated else { return }

    let snapshot: [BookmarkItem]
    let plistURL = SourceTreeBookmarksReader.defaultPlistURL
    if FileManager.default.fileExists(atPath: plistURL.path) {
      snapshot = try SourceTreeBookmarksReader.load(from: plistURL)
    } else {
      snapshot = []
    }

    HelpersPersistence.Hierarchy.save(snapshot)
    HelpersPersistence.Hierarchy.markMigrated()
  }
}