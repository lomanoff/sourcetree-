import AppKit
import SwiftUI

/// Перехват ↑/↓ и Shift+↑/↓ для списка репозиториев (не мешает полю поиска).
struct BookmarkListKeyboardMonitor: NSViewRepresentable {
  @ObservedObject var store: SidecarStore

  func makeNSView(context: Context) -> BookmarkListKeyboardMonitorView {
    let view = BookmarkListKeyboardMonitorView()
    view.configure(store: store)
    return view
  }

  func updateNSView(_ nsView: BookmarkListKeyboardMonitorView, context: Context) {
    nsView.configure(store: store)
  }
}

@MainActor
final class BookmarkListKeyboardMonitorView: NSView {
  private weak var store: SidecarStore?
  private var eventMonitor: Any?

  override func hitTest(_ point: NSPoint) -> NSView? { nil }

  func configure(store: SidecarStore) {
    self.store = store
  }

  override func viewDidMoveToWindow() {
    super.viewDidMoveToWindow()
    if window != nil {
      installMonitor()
    } else {
      removeMonitor()
    }
  }

  deinit {
    if let eventMonitor {
      NSEvent.removeMonitor(eventMonitor)
    }
  }

  private func installMonitor() {
    removeMonitor()
    eventMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
      guard let self, let store = self.store else { return event }
      guard Self.shouldHandleListKeyboard(in: self.window) else { return event }
      guard Self.arrowKeyCodes.contains(event.keyCode) else { return event }

      let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
      if flags.contains(.command) || flags.contains(.option) || flags.contains(.control) {
        return event
      }

      let shiftHeld = flags.contains(.shift)
      store.handleRepositoryListArrowKey(
        isDown: event.keyCode == Self.downArrowKeyCode,
        shiftHeld: shiftHeld
      )
      return nil
    }
  }

  private func removeMonitor() {
    if let eventMonitor {
      NSEvent.removeMonitor(eventMonitor)
      self.eventMonitor = nil
    }
  }

  private static func shouldHandleListKeyboard(in window: NSWindow?) -> Bool {
    guard let window, window.isKeyWindow else { return false }
    guard let firstResponder = window.firstResponder else { return true }
    if firstResponder is NSTextView || firstResponder is NSTextField {
      return false
    }
    if let fieldEditor = firstResponder as? NSText, fieldEditor.isFieldEditor {
      return false
    }
    return true
  }

  private static let upArrowKeyCode: UInt16 = 126
  private static let downArrowKeyCode: UInt16 = 125
  private static let arrowKeyCodes: Set<UInt16> = [upArrowKeyCode, downArrowKeyCode]
}

/// Сброс выделения при клике в свободное место внутри списка (не по строке).
struct BookmarkListEmptyAreaClickClear: NSViewRepresentable {
  @ObservedObject var store: SidecarStore

  func makeNSView(context: Context) -> BookmarkListEmptyAreaClickClearView {
    let view = BookmarkListEmptyAreaClickClearView()
    view.configure(store: store)
    return view
  }

  func updateNSView(_ nsView: BookmarkListEmptyAreaClickClearView, context: Context) {
    nsView.configure(store: store)
  }
}

@MainActor
final class BookmarkListEmptyAreaClickClearView: NSView {
  private weak var store: SidecarStore?
  private var monitor: Any?

  override func hitTest(_ point: NSPoint) -> NSView? { nil }

  func configure(store: SidecarStore) {
    self.store = store
  }

  override func viewDidMoveToWindow() {
    super.viewDidMoveToWindow()
    guard window != nil else {
      removeMonitor()
      return
    }
    installMonitorIfNeeded()
  }

  deinit {
    if let monitor {
      NSEvent.removeMonitor(monitor)
    }
  }

  private func installMonitorIfNeeded() {
    guard monitor == nil, let window else { return }
    monitor = NSEvent.addLocalMonitorForEvents(matching: .leftMouseUp) { [weak self] event in
      guard let self, let store = self.store, event.window === window else { return event }
      guard Self.shouldHandleBackgroundTap(event: event, in: window) else { return event }
      store.clearRepositoryListSelection()
      return event
    }
  }

  private func removeMonitor() {
    if let monitor {
      NSEvent.removeMonitor(monitor)
      self.monitor = nil
    }
  }

  private static func shouldHandleBackgroundTap(event: NSEvent, in window: NSWindow) -> Bool {
    guard event.modifierFlags.intersection(.deviceIndependentFlagsMask).isEmpty else { return false }
    let location = event.locationInWindow
    guard let content = window.contentView else { return false }
    let hit = content.hitTest(location)
    guard let hit else { return true }
    return isListBackgroundView(hit)
  }

  private static func isListBackgroundView(_ view: NSView) -> Bool {
    var current: NSView? = view
    while let view = current {
      let name = NSStringFromClass(type(of: view))
      if name.contains("TableRow") || name.contains("ListRow") {
        return false
      }
      if view is NSClipView {
        return true
      }
      current = view.superview
    }
    return false
  }
}