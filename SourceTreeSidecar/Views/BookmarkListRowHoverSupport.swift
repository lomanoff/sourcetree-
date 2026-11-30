import AppKit

/// Подсветка строки при наведении — `NSTrackingArea` на прозрачных overlay.
@MainActor
enum BookmarkListRowHoverSupport {
  static func resetTrackingAreas(on view: NSView) {
    view.trackingAreas.forEach { view.removeTrackingArea($0) }
    guard view.bounds.width > 0, view.bounds.height > 0 else { return }
    let area = NSTrackingArea(
      rect: view.bounds,
      options: [.activeInKeyWindow, .mouseEnteredAndExited, .inVisibleRect],
      owner: view,
      userInfo: nil
    )
    view.addTrackingArea(area)
  }

  static func mouseEntered(rowID: String, store: SidecarStore?) {
    store?.hoveredListRowID = rowID
  }

  static func mouseExited(rowID: String, store: SidecarStore?) {
    if store?.hoveredListRowID == rowID {
      store?.hoveredListRowID = nil
    }
  }
}