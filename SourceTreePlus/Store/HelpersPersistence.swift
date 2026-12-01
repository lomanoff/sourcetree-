import AppKit
import Foundation

/// UserDefaults: раскрытие закладок и компактный frame окна.
enum HelpersPersistence {
  enum Bookmarks {
    private static let key = "Sidecar.bookmarkExpandedIDs"
    private static let hasSavedKey = "Sidecar.bookmarkExpansionDidSave"

    static var hasSaved: Bool {
      UserDefaults.standard.bool(forKey: hasSavedKey)
    }

    static func load() -> Set<String> {
      guard let raw = UserDefaults.standard.array(forKey: key) as? [String] else { return [] }
      return Set(raw)
    }

    static func save(_ ids: Set<String>) {
      UserDefaults.standard.set(Array(ids), forKey: key)
      UserDefaults.standard.set(true, forKey: hasSavedKey)
    }

    static func prune(_ ids: Set<String>, validFolderIDs: Set<String>) -> Set<String> {
      ids.intersection(validFolderIDs)
    }

    static func allFolderIDs(in items: [BookmarkItem]) -> Set<String> {
      items.reduce(into: Set<String>()) { result, item in
        collectFolderIDs(from: item, into: &result)
      }
    }

    private static func collectFolderIDs(from item: BookmarkItem, into result: inout Set<String>) {
      guard !item.isRepository else { return }
      result.insert(item.id)
      item.children.forEach { collectFolderIDs(from: $0, into: &result) }
    }
  }

  enum RepositoryTags {
    private static let key = "Helpers.repositoryTagByBookmarkID"

    static func load() -> [String: RepositoryTagColor] {
      guard let raw = UserDefaults.standard.dictionary(forKey: key) as? [String: String] else {
        return [:]
      }
      var result: [String: RepositoryTagColor] = [:]
      for (bookmarkID, tagRaw) in raw {
        if let tag = RepositoryTagColor(rawValue: tagRaw) {
          result[bookmarkID] = tag
        }
      }
      return result
    }

    static func save(_ tags: [String: RepositoryTagColor]) {
      let raw = tags.mapValues(\.rawValue)
      UserDefaults.standard.set(raw, forKey: key)
    }
  }

  enum Favorites {
    private static let orderKey = "Helpers.favoriteRepositoryOrder"
    private static let listKey = "Helpers.favoriteListV1"
    private static let legacySetKey = "Helpers.favoriteRepositoryIDs"
    private static let layoutKey = "Helpers.favoritesLayoutMode"
    private static let expandedGroupsKey = "Helpers.favoriteExpandedGroupIDs"
    private static let expandedGroupsDidSaveKey = "Helpers.favoriteGroupExpansionDidSave"

    static var hasSavedExpandedGroups: Bool {
      UserDefaults.standard.bool(forKey: expandedGroupsDidSaveKey)
    }

    static func loadExpandedGroupIDs() -> Set<String> {
      guard let raw = UserDefaults.standard.array(forKey: expandedGroupsKey) as? [String] else { return [] }
      return Set(raw)
    }

    static func saveExpandedGroupIDs(_ ids: Set<String>) {
      UserDefaults.standard.set(Array(ids), forKey: expandedGroupsKey)
      UserDefaults.standard.set(true, forKey: expandedGroupsDidSaveKey)
    }

    static func pruneExpandedGroupIDs(_ ids: Set<String>, validGroupIDs: Set<String>) -> Set<String> {
      ids.intersection(validGroupIDs)
    }

    static func loadList() -> [FavoriteListItem] {
      if let data = UserDefaults.standard.data(forKey: listKey),
         let list = try? JSONDecoder().decode([FavoriteListItem].self, from: data),
         !FavoriteListEditor.allRepositoryIDs(list).isEmpty
      {
        return list
      }
      if let sidecar = importFavoriteListFromLegacySidecarPlist(),
         !FavoriteListEditor.allRepositoryIDs(sidecar).isEmpty
      {
        return sidecar
      }
      return loadLegacyOrder().map { FavoriteListItem.repository($0) }
    }

    private static let legacySidecarPreferencesName = "com.local.SourceTreeSidecar.plist"

    static func importFavoriteListFromLegacySidecarPlist() -> [FavoriteListItem]? {
      let url = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Preferences/\(legacySidecarPreferencesName)")
      guard let dict = NSDictionary(contentsOf: url) as? [String: Any] else { return nil }
      guard let payload = dict[listKey] else { return nil }

      let data: Data?
      if let raw = payload as? Data {
        data = raw
      } else if let string = payload as? String {
        data = string.data(using: .utf8)
      } else {
        data = nil
      }
      guard let data,
            let list = try? JSONDecoder().decode([FavoriteListItem].self, from: data),
            !FavoriteListEditor.allRepositoryIDs(list).isEmpty
      else {
        return nil
      }
      return list
    }

    static func saveList(_ items: [FavoriteListItem]) {
      guard let data = try? JSONEncoder().encode(items) else { return }
      UserDefaults.standard.set(data, forKey: listKey)
    }

    /// Подставляет список из Sidecar, если в Plus сохранён пустой `favoriteListV1`.
    static func repairEmptyListFromLegacySidecarIfNeeded() {
      guard let sidecar = importFavoriteListFromLegacySidecarPlist(),
            !FavoriteListEditor.allRepositoryIDs(sidecar).isEmpty
      else {
        return
      }
      if let data = UserDefaults.standard.data(forKey: listKey),
         let list = try? JSONDecoder().decode([FavoriteListItem].self, from: data),
         !FavoriteListEditor.allRepositoryIDs(list).isEmpty
      {
        return
      }
      saveList(sidecar)
    }

    /// Восстановление избранного, если новый список пуст, но в UserDefaults остался legacy-порядок.
    static func recoveredListCandidate() -> [FavoriteListItem] {
      if let data = UserDefaults.standard.data(forKey: listKey),
         let list = try? JSONDecoder().decode([FavoriteListItem].self, from: data),
         !FavoriteListEditor.allRepositoryIDs(list).isEmpty
      {
        return list
      }
      if let sidecar = importFavoriteListFromLegacySidecarPlist(),
         !FavoriteListEditor.allRepositoryIDs(sidecar).isEmpty
      {
        return sidecar
      }
      let legacy = loadLegacyOrder()
      guard !legacy.isEmpty else { return [] }
      return legacy.map { FavoriteListItem.repository($0) }
    }

    private static func loadLegacyOrder() -> [String] {
      if let order = UserDefaults.standard.array(forKey: orderKey) as? [String] {
        return order
      }
      if let legacy = UserDefaults.standard.array(forKey: legacySetKey) as? [String] {
        return legacy
      }
      return []
    }

    static func loadLayout() -> FavoritesLayoutMode {
      guard let raw = UserDefaults.standard.string(forKey: layoutKey),
            let mode = FavoritesLayoutMode(rawValue: raw)
      else {
        return .manual
      }
      return mode
    }

    static func saveLayout(_ mode: FavoritesLayoutMode) {
      UserDefaults.standard.set(mode.rawValue, forKey: layoutKey)
    }
  }

  enum Hierarchy {
    private static let migratedKey = "Sidecar.hierarchyMigratedV1"
    private static let schemaVersion = 2
    private static let fileName = "bookmark-hierarchy.json"
    private static let appSupportFolder = "SourceTreePlus"

    private struct FilePayload: Codable {
      var schemaVersion: Int
      var roots: [BookmarkItem]
    }

    private static var storageURL: URL {
      let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
      let directory = base.appendingPathComponent(appSupportFolder, isDirectory: true)
      try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
      return directory.appendingPathComponent(fileName)
    }

    static var hasMigrated: Bool {
      UserDefaults.standard.bool(forKey: migratedKey)
    }

    static func markMigrated() {
      UserDefaults.standard.set(true, forKey: migratedKey)
    }

    static func load() -> [BookmarkItem] {
      guard let data = try? Data(contentsOf: storageURL) else { return [] }
      guard let payload = try? JSONDecoder().decode(FilePayload.self, from: data) else { return [] }
      let roots: [BookmarkItem]
      if payload.schemaVersion == schemaVersion {
        roots = payload.roots
      } else if payload.schemaVersion == 1 {
        roots = BookmarkItem.withStableRowInstanceIDs(payload.roots)
        save(roots)
      } else {
        return []
      }
      let deduped = BookmarkTreeSupport.deduplicatedHierarchy(roots)
      if deduped != roots {
        save(deduped)
      }
      return deduped
    }

    static func save(_ roots: [BookmarkItem]) {
      let payload = FilePayload(schemaVersion: schemaVersion, roots: roots)
      guard let data = try? JSONEncoder().encode(payload) else { return }
      try? data.write(to: storageURL, options: .atomic)
    }
  }

  enum GitStatusRefresh {
    private static let onLaunchKey = "Helpers.gitStatusRefreshOnLaunch"

    static func loadOnLaunch() -> Bool {
      UserDefaults.standard.bool(forKey: onLaunchKey)
    }

    static func saveOnLaunch(_ enabled: Bool) {
      UserDefaults.standard.set(enabled, forKey: onLaunchKey)
    }
  }

  enum Language {
    private static let key = "Helpers.appLanguage"

    static func load() -> AppLanguage {
      guard UserDefaults.standard.object(forKey: key) != nil,
            let raw = UserDefaults.standard.string(forKey: key),
            let language = AppLanguage(rawValue: raw)
      else {
        return AppLanguage.systemDefault
      }
      return language
    }

    static func save(_ language: AppLanguage) {
      UserDefaults.standard.set(language.rawValue, forKey: key)
    }
  }

  enum RepositoryGitSnapshots {
    private static let schemaVersion = 1

    private struct FilePayload: Codable {
      var schemaVersion: Int
      var snapshotsByBookmarkID: [String: RepositoryGitSnapshot]
    }

    private static let appSupportFolder = "SourceTreePlus"
    private static let legacyAppSupportFolder = "SourceTreeSidecar"
    private static let snapshotsFileName = "repository-git-snapshots.json"

    private static var storageURL: URL {
      let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
      let directory = base.appendingPathComponent(appSupportFolder, isDirectory: true)
      try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
      migrateLegacySnapshotsIfNeeded(base: base, into: directory)
      return directory.appendingPathComponent(snapshotsFileName)
    }

    private static func migrateLegacySnapshotsIfNeeded(base: URL, into directory: URL) {
      let destination = directory.appendingPathComponent(snapshotsFileName)
      guard !FileManager.default.fileExists(atPath: destination.path) else { return }
      let legacy = base
        .appendingPathComponent(legacyAppSupportFolder, isDirectory: true)
        .appendingPathComponent(snapshotsFileName)
      guard FileManager.default.fileExists(atPath: legacy.path) else { return }
      try? FileManager.default.copyItem(at: legacy, to: destination)
    }

    static func load() -> [String: RepositoryGitSnapshot] {
      guard let data = try? Data(contentsOf: storageURL) else { return [:] }
      guard let payload = try? JSONDecoder().decode(FilePayload.self, from: data) else { return [:] }
      guard payload.schemaVersion == schemaVersion else { return [:] }
      return payload.snapshotsByBookmarkID
    }

    static func loadLegacySidecar() -> [String: RepositoryGitSnapshot] {
      let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
      let url = base
        .appendingPathComponent(legacyAppSupportFolder, isDirectory: true)
        .appendingPathComponent(snapshotsFileName)
      guard let data = try? Data(contentsOf: url) else { return [:] }
      guard let payload = try? JSONDecoder().decode(FilePayload.self, from: data) else { return [:] }
      guard payload.schemaVersion == schemaVersion else { return [:] }
      return payload.snapshotsByBookmarkID
    }

    static func save(_ snapshots: [String: RepositoryGitSnapshot]) {
      let payload = FilePayload(schemaVersion: schemaVersion, snapshotsByBookmarkID: snapshots)
      guard let data = try? JSONEncoder().encode(payload) else { return }
      try? data.write(to: storageURL, options: .atomic)
    }

    static func prune(_ snapshots: [String: RepositoryGitSnapshot], validBookmarkIDs: Set<String>) -> [String: RepositoryGitSnapshot] {
      snapshots.filter { validBookmarkIDs.contains($0.key) }
    }
  }

  enum Window {
    private static let frameKey = "Helpers.compactWindowFrame"

    static func load() -> NSRect? {
      guard let raw = UserDefaults.standard.array(forKey: frameKey) as? [CGFloat], raw.count == 4 else {
        return nil
      }
      return clamp(NSRect(x: raw[0], y: raw[1], width: raw[2], height: raw[3]))
    }

    static func save(_ frame: NSRect) {
      let clamped = clamp(frame)
      UserDefaults.standard.set(
        [clamped.origin.x, clamped.origin.y, clamped.size.width, clamped.size.height],
        forKey: frameKey
      )
    }

    private static func clamp(_ frame: NSRect) -> NSRect {
      var result = frame
      result.size.width = max(SidecarWindowLayout.minSize.width, result.width)
      result.size.height = max(SidecarWindowLayout.minSize.height, result.height)
      return result
    }
  }
}