import AppKit

/// Размеры «компакт» и «развёрнуто» без Mission Control Full Screen.
enum SidecarWindowLayout {
  static let compactDefault = NSSize(width: 320, height: 520)
  static let expandedWidthRatio: CGFloat = 0.42
  static let expandedMaxWidth: CGFloat = 480
  static let edgeInset: CGFloat = 16

  static func expandedSize(on screen: NSScreen) -> NSSize {
    let visible = screen.visibleFrame
    let width = min(expandedMaxWidth, visible.width * expandedWidthRatio)
    let height = visible.height - edgeInset * 2
    return NSSize(width: width, height: height)
  }

  static func expandedFrame(on screen: NSScreen, beside sourcetree: CGRect? = nil) -> NSRect {
    let visible = screen.visibleFrame
    let width = min(expandedMaxWidth, visible.width * expandedWidthRatio)
    let height = visible.height - edgeInset * 2

    if let st = sourcetree, visible.intersects(st) {
      let gap: CGFloat = 12
      var originX = st.maxX + gap
      if originX + width > visible.maxX - edgeInset {
        originX = max(visible.minX + edgeInset, st.minX - gap - width)
      }
      let originY = max(visible.minY + edgeInset, st.midY - height / 2)
      let clampedY = min(originY, visible.maxY - edgeInset - height)
      return NSRect(x: originX, y: clampedY, width: width, height: height)
    }

    return NSRect(
      x: visible.maxX - width - edgeInset,
      y: visible.minY + edgeInset,
      width: width,
      height: height
    )
  }
}