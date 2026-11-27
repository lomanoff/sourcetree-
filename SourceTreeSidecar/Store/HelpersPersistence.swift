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