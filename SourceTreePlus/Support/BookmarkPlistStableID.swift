import Foundation

enum BookmarkPlistStableID {
  /// Совпадает с `SourceTreeBookmarksReader.bookmarkStableID`.
  static func make(
    hashValue: Any?,
    name: String,
    path: String?
  ) -> String {
    if let id = hashStableID(hashValue) { return id }
    if let path, path.hasPrefix("/") { return "path:\(path)" }
    return "folder:\(name)"
  }

  private static func hashStableID(_ value: Any?) -> String? {
    guard let value else { return nil }
    if let string = value as? String, !string.isEmpty { return "st:\(string)" }
    if let number = value as? NSNumber {
      if number.doubleValue.rounded() != number.doubleValue { return "st:\(number.stringValue)" }
      return "st:\(number.uint64Value)"
    }
    if let int = value as? Int { return "st:\(int)" }
    if let int64 = value as? Int64 { return "st:\(int64)" }
    if let uint = value as? UInt64 { return "st:\(uint)" }
    return nil
  }
}