import AppKit

/// Обычное окно (не NSPanel) — зелёная кнопка = безопасное разворачивание, не Full Screen.
final class SidecarPanel: NSWindow {
  var layoutDelegate: SidecarPanelLayoutHandling?

  override var canBecomeKey: Bool { true }
  override var canBecomeMain: Bool { true }

  override func toggleFullScreen(_ sender: Any?) {
    layoutDelegate?.toggleExpandedLayout()
  }

  override func zoom(_ sender: Any?) {
    layoutDelegate?.toggleExpandedLayout()
  }
}

@MainActor
protocol SidecarPanelLayoutHandling: AnyObject {
  func toggleExpandedLayout()
  func refreshChromeForCurrentSize()
}