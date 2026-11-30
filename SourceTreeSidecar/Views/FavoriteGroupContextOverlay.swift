import AppKit
import SwiftUI

struct FavoriteGroupContextOverlay: NSViewRepresentable {
  @ObservedObject var store: SidecarStore
  let groupID: String
  let groupTitle: String

  func makeNSView(context: Context) -> FavoriteGroupContextHostView {
    let view = FavoriteGroupContextHostView()
    view.configure(store: store, groupID: groupID, groupTitle: groupTitle)
    return view
  }

  func updateNSView(_ nsView: FavoriteGroupContextHostView, context: Context) {
    nsView.configure(store: store, groupID: groupID, groupTitle: groupTitle)
  }
}

@MainActor
final class FavoriteGroupContextHostView: NSView {
  private weak var store: SidecarStore?
  private var groupID = ""
  private var groupTitle = ""

  override init(frame frameRect: NSRect) {
    super.init(frame: frameRect)
    wantsLayer = true
    layer?.backgroundColor = NSColor.clear.cgColor
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { nil }

  func configure(store: SidecarStore, groupID: String, groupTitle: String) {
    self.store = store
    self.groupID = groupID
    self.groupTitle = groupTitle
  }

  override func viewDidMoveToSuperview() {
    super.viewDidMoveToSuperview()
    autoresizingMask = [.width, .height]
  }

  override func updateTrackingAreas() {
    super.updateTrackingAreas()
    BookmarkListRowHoverSupport.resetTrackingAreas(on: self)
  }

  override func mouseEntered(with event: NSEvent) {
    BookmarkListRowHoverSupport.mouseEntered(rowID: groupID, store: store)
  }

  override func mouseExited(with event: NSEvent) {
    BookmarkListRowHoverSupport.mouseExited(rowID: groupID, store: store)
  }

  override func hitTest(_ point: NSPoint) -> NSView? {
    guard bounds.contains(point) else { return nil }
    guard let event = NSApp.currentEvent else { return nil }
    switch event.type {
    case .rightMouseDown, .rightMouseUp, .rightMouseDragged:
      return self
    default:
      return nil
    }
  }

  override func rightMouseDown(with event: NSEvent) {
    guard let store else { return }
    let language = AppLanguageStore.shared.language
    let handler = FavoriteGroupMenuActions(
      store: store,
      groupID: groupID,
      groupTitle: groupTitle,
      language: language
    )
    let menu = FavoriteGroupContextMenu.makeMenu(
      groupTitle: groupTitle,
      handler: handler,
      language: language
    )
    ContextMenuPresentation.popUp(menu, with: event, for: self, store: store, contextBookmarkID: groupID)
  }
}