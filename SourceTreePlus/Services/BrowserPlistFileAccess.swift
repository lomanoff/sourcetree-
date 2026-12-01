import Foundation

enum BrowserPlistFileAccess {
  static func writeAtomically(_ data: Data, to plistURL: URL) throws {
    var coordinatorError: NSError?
    var writeError: Error?

    let coordinator = NSFileCoordinator()
    coordinator.coordinate(
      writingItemAt: plistURL,
      options: [.forReplacing],
      error: &coordinatorError
    ) { coordinatedURL in
      do {
        try writeAtomicallyUnsynchronized(data, to: coordinatedURL)
      } catch {
        writeError = error
      }
    }

    if let coordinatorError { throw coordinatorError }
    if let writeError { throw writeError }
  }

  private static func writeAtomicallyUnsynchronized(_ data: Data, to plistURL: URL) throws {
    let parent = plistURL.deletingLastPathComponent()
    let tempURL = parent.appendingPathComponent(".browser-\(UUID().uuidString).plist")
    try data.write(to: tempURL, options: .atomic)
    defer { try? FileManager.default.removeItem(at: tempURL) }

    do {
      if FileManager.default.fileExists(atPath: plistURL.path) {
        _ = try FileManager.default.replaceItemAt(plistURL, withItemAt: tempURL)
      } else {
        try FileManager.default.moveItem(at: tempURL, to: plistURL)
      }
    } catch {
      try data.write(to: plistURL, options: .atomic)
    }
  }
}