import AppKit
import ApplicationServices
import CoreGraphics

enum SourcetreeWindowTracker {
  struct StickSnapshot {
    let sourcetreeFrame: CGRect
  }

  private static let minWindowSize: CGFloat = 160
  private static let stickGap: CGFloat = 12
  private static let sourcetreeEpsilon: CGFloat = 4
  private static let sidecarEpsilon: CGFloat = 3
  private static var lastSourcetreeFrame: CGRect?
  private static var lastSidecarFrame: CGRect?

  private static let bundleIDs = [
    "com.torusknot.SourceTreeNotMAS",
    "com.torusknot.SourceTreeMac",
    "com.atlassian.sourcetree",
  ]

  static var canStickNow: Bool { resolveStickSnapshot() != nil }

  static func resolveStickSnapshot() -> StickSnapshot? {
    guard let frame = mainWindowFrame() else { return nil }
    return StickSnapshot(sourcetreeFrame: frame)
  }

  static func shouldUpdateStickTarget(
    sourcetreeFrame: CGRect,
    targetSidecarFrame: CGRect,
    force: Bool = false
  ) -> Bool {
    if force { return true }
    let stMoved = lastSourcetreeFrame.map { !FrameMath.isClose($0, sourcetreeFrame, epsilon: sourcetreeEpsilon) } ?? true
    let sideMoved = lastSidecarFrame.map { !FrameMath.isClose($0, targetSidecarFrame, epsilon: sidecarEpsilon) } ?? true
    return stMoved || sideMoved
  }

  static func markStickApplied(sourcetree: CGRect, sidecar: CGRect) {
    lastSourcetreeFrame = sourcetree
    lastSidecarFrame = sidecar
  }

  static func resetStickCache() {
    lastSourcetreeFrame = nil
    lastSidecarFrame = nil
  }

  /// Главное окно Sourcetree (AppKit coords): берём наибольшее окно из всех доступных источников.
  static func mainWindowFrame() -> CGRect? {
    var candidates: [CGRect] = []
    if AXIsProcessTrusted(), let ax = frameFromAccessibility() { candidates.append(ax) }
    if let cg = frameFromCGWindowList() { candidates.append(cg) }
    if let se = frameFromSystemEvents() { candidates.append(se) }
    return candidates.max(by: { $0.width * $0.height < $1.width * $1.height })
  }

  static func sidecarFrame(
    panelSize: NSSize,
    beside sourcetreeFrame: CGRect,
    verticalAlignment: StickVerticalAlignment = .center,
    gap: CGFloat = stickGap
  ) -> CGRect {
    var originX = sourcetreeFrame.maxX + gap

    let originY: CGFloat
    switch verticalAlignment {
    case .top:
      originY = sourcetreeFrame.maxY - panelSize.height
    case .center:
      originY = sourcetreeFrame.midY - panelSize.height / 2
    case .bottom:
      originY = sourcetreeFrame.minY
    }

    var clampedY = originY

    if let screen = screenContaining(frame: sourcetreeFrame) ?? NSScreen.main {
      let visible = screen.visibleFrame
      if originX + panelSize.width > visible.maxX {
        originX = sourcetreeFrame.minX - gap - panelSize.width
      }
      clampedY = min(clampedY, visible.maxY - panelSize.height)
      clampedY = max(clampedY, visible.minY)
    }

    return CGRect(origin: CGPoint(x: originX, y: clampedY), size: panelSize)
  }

  // MARK: - CG (нужна Запись экрана для окон чужих приложений)

  private static func frameFromCGWindowList() -> CGRect? {
    guard let app = runningSourcetreeApplication() else { return nil }
    let pid = app.processIdentifier

    guard
      let info = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
        as? [[String: Any]]
    else { return nil }

    let candidates: [CGRect] = info.compactMap { entry in
      guard let windowPID = entry[kCGWindowOwnerPID as String] as? Int, windowPID == pid else { return nil }
      guard let layer = entry[kCGWindowLayer as String] as? Int, layer == 0 else { return nil }
      guard let bounds = entry[kCGWindowBounds as String] as? [String: CGFloat] else { return nil }

      let quartz = CGRect(
        x: bounds["X"] ?? 0,
        y: bounds["Y"] ?? 0,
        width: bounds["Width"] ?? 0,
        height: bounds["Height"] ?? 0
      )
      guard quartz.width > minWindowSize, quartz.height > minWindowSize else { return nil }
      let appKit = quartzToAppKit(quartz)
      guard isIntersectingAnyVisibleScreen(appKit) else { return nil }
      return appKit
    }

    return candidates.max(by: { $0.width * $0.height < $1.width * $1.height })
  }

  // MARK: - System Events (Automation), если AX/CG недоступны

  private static func frameFromSystemEvents() -> CGRect? {
    let script = """
    tell application "System Events"
      if not (exists process "Sourcetree") then return ""
      tell process "Sourcetree"
        if (count of windows) = 0 then return ""
        set w to window 1
        set p to position of w
        set s to size of w
        return (item 1 of p as text) & "," & (item 2 of p as text) & "," & (item 1 of s as text) & "," & (item 2 of s as text)
      end tell
    end tell
    """

    var error: NSDictionary?
    guard let appleScript = NSAppleScript(source: script) else { return nil }
    let output = appleScript.executeAndReturnError(&error).stringValue
    guard let output, !output.isEmpty else { return nil }

    let parts = output.split(separator: ",").compactMap { Double($0) }
    guard parts.count == 4, parts[2] > minWindowSize, parts[3] > minWindowSize else { return nil }

    let quartz = CGRect(x: parts[0], y: parts[1], width: parts[2], height: parts[3])
    let appKit = quartzToAppKit(quartz)
    guard isIntersectingAnyVisibleScreen(appKit) else { return nil }
    return appKit
  }

  // MARK: - Accessibility

  private static func frameFromAccessibility() -> CGRect? {
    guard let app = runningSourcetreeApplication() else { return nil }
    let axApp = AXUIElementCreateApplication(app.processIdentifier)

    var value: CFTypeRef?
    guard AXUIElementCopyAttributeValue(axApp, kAXWindowsAttribute as CFString, &value) == .success,
          let windows = value as? [AXUIElement]
    else { return nil }

    var best: CGRect?
    var bestArea: CGFloat = 0

    for window in windows {
      guard !isAXMinimized(window) else { continue }
      guard let frame = axFrame(of: window) else { continue }
      guard frame.width > minWindowSize, frame.height > minWindowSize else { continue }
      guard isIntersectingAnyVisibleScreen(frame) else { continue }

      let area = frame.width * frame.height
      if area > bestArea {
        bestArea = area
        best = frame
      }
    }

    return best
  }

  /// Быстрая проверка frame без AppleScript (AX или CG).
  static func probeWindowFrameWithoutAutomation() -> CGRect? {
    if AXIsProcessTrusted(), let ax = frameFromAccessibility() { return ax }
    return frameFromCGWindowList()
  }

  static func runningSourcetreeApplication() -> NSRunningApplication? {
    for id in bundleIDs {
      if let app = NSRunningApplication.runningApplications(withBundleIdentifier: id).first {
        return app
      }
    }
    return NSWorkspace.shared.runningApplications.first {
      ($0.localizedName ?? "").lowercased() == "sourcetree"
    }
  }

  private static func isAXMinimized(_ element: AXUIElement) -> Bool {
    var value: CFTypeRef?
    guard AXUIElementCopyAttributeValue(element, kAXMinimizedAttribute as CFString, &value) == .success else {
      return false
    }
    return (value as? Bool) ?? false
  }

  private static func axFrame(of element: AXUIElement) -> CGRect? {
    var positionValue: CFTypeRef?
    var sizeValue: CFTypeRef?
    guard AXUIElementCopyAttributeValue(element, kAXPositionAttribute as CFString, &positionValue) == .success,
          AXUIElementCopyAttributeValue(element, kAXSizeAttribute as CFString, &sizeValue) == .success,
          let positionValue, let sizeValue
    else { return nil }

    var origin = CGPoint.zero
    var size = CGSize.zero
    guard AXValueGetValue(positionValue as! AXValue, .cgPoint, &origin),
          AXValueGetValue(sizeValue as! AXValue, .cgSize, &size)
    else { return nil }

    return CGRect(origin: origin, size: size)
  }

  private static func isIntersectingAnyVisibleScreen(_ frame: CGRect) -> Bool {
    NSScreen.screens.contains { $0.visibleFrame.intersects(frame) }
  }

  private static func screenContaining(frame: CGRect) -> NSScreen? {
    NSScreen.screens.first { $0.frame.intersects(frame) }
  }

  private static func quartzToAppKit(_ rect: CGRect) -> CGRect {
    let globalMaxY = NSScreen.screens.map(\.frame.maxY).max() ?? NSScreen.main?.frame.maxY ?? 0
    return CGRect(
      x: rect.origin.x,
      y: globalMaxY - rect.origin.y - rect.size.height,
      width: rect.size.width,
      height: rect.size.height
    )
  }
}