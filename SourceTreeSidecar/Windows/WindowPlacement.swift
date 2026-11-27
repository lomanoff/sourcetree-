import AppKit

enum WindowPlacement {
  static func isVisibleOnAnyScreen(_ frame: NSRect) -> Bool {
    guard frame.width > 80, frame.height > 80 else { return false }
    return NSScreen.screens.contains { $0.visibleFrame.intersects(frame) }
  }

  static func centeredFrame(size: NSSize = SidecarWindowLayout.compactDefault, on screen: NSScreen? = nil) -> NSRect {
    let screen = screen ?? NSScreen.main ?? NSScreen.screens.first
    guard let screen else {
      return NSRect(x: 200, y: 200, width: size.width, height: size.height)
    }
    let visible = screen.visibleFrame
    return NSRect(
      x: visible.midX - size.width / 2,
      y: visible.midY - size.height / 2,
      width: size.width,
      height: size.height
    )
  }

  /// Развёрнутое окно сразу под иконкой в menu bar справа.
  static func expandedBelowStatusBarIcon(button: NSStatusBarButton?, size: NSSize) -> NSRect {
    guard let button, let buttonScreen = screenFrame(of: button) else {
      return centeredFrame(size: size)
    }

    let screen = button.window?.screen ?? NSScreen.main ?? NSScreen.screens.first
    let gap: CGFloat = 8

    // Правый край панели под правым краем иконки (как popup у menu bar).
    var originX = buttonScreen.maxX - size.width
    var originY = buttonScreen.minY - gap - size.height

    if let screen {
      let visible = screen.visibleFrame
      originX = min(max(originX, visible.minX + 8), visible.maxX - size.width - 8)
      originY = min(max(originY, visible.minY + 8), visible.maxY - size.height - 8)
    }

    return NSRect(x: originX, y: originY, width: size.width, height: size.height)
  }

  static func ensureOnScreen(_ window: NSWindow) {
    let frame = window.frame
    guard !isVisibleOnAnyScreen(frame) else { return }
    window.setFrame(centeredFrame(size: frame.size, on: window.screen ?? NSScreen.main), display: true)
  }

  private static func screenFrame(of button: NSStatusBarButton) -> CGRect? {
    guard let window = button.window else { return nil }
    let inWindow = button.convert(button.bounds, to: nil)
    return window.convertToScreen(inWindow)
  }
}