import AppKit

/// Размеры «компакт» и «развёрнуто» без Mission Control Full Screen.
enum SidecarWindowLayout {
  static let compactDefault = NSSize(width: 320, height: 520)
  static let minSize = NSSize(width: 260, height: 360)
  static let detailPanelWidth: CGFloat = 312
  static let compactWithDetailWidth: CGFloat = 720
  static let expandedWidthRatio: CGFloat = 0.42
  static let expandedMaxWidth: CGFloat = 480
  static let edgeInset: CGFloat = 16

  static func expandedSize(on screen: NSScreen) -> NSSize {
    let visible = screen.visibleFrame
    let width = min(expandedMaxWidth, visible.width * expandedWidthRatio)
    let height = visible.height - edgeInset * 2
    return NSSize(width: width, height: height)
  }
}