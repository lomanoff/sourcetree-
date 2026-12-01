import AppKit
import SwiftUI

/// Правый клик — только подменю «Теги» (папки и прочие закладки без полного меню репозитория).
struct BookmarkTagContextOverlay: NSViewRepresentable {
  @ObservedObject var store: SidecarStore
  let bookmarkID: String

  func makeNSView(context: Context) -> TagContextHostView {
    let view = TagContextHostView()
    view.configure(store: store, bookmarkID: bookmarkID)
    return view
  }

  func updateNSView(_ nsView: TagContextHostView, context: Context) {
    nsView.configure(store: store, bookmarkID: bookmarkID)
  }
}

@MainActor
final class TagContextHostView: NSView {
  private weak var store: SidecarStore?
  private var bookmarkID = ""
  private var menuHandler: BookmarkTagMenuActions?

  override init(frame frameRect: NSRect) {
    super.init(frame: frameRect)
    wantsLayer = true
    layer?.backgroundColor = NSColor.clear.cgColor
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { nil }

  func configure(store: SidecarStore, bookmarkID: String) {
    self.store = store
    self.bookmarkID = bookmarkID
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
    BookmarkListRowHoverSupport.mouseEntered(rowID: bookmarkID, store: store)
  }

  override func mouseExited(with event: NSEvent) {
    BookmarkListRowHoverSupport.mouseExited(rowID: bookmarkID, store: store)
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
    let handler = BookmarkTagMenuActions(store: store, bookmarkID: bookmarkID)
    menuHandler = handler
    let language = AppLanguageStore.shared.language
    let menu = NSMenu()
    let details = NSMenuItem(
      title: L10n.string(.contextMenuShowDetails, language: language),
      action: #selector(BookmarkTagMenuActions.showDetails),
      keyEquivalent: ""
    )
    details.target = handler
    menu.addItem(details)
    menu.addItem(.separator())
    RepositoryTagsContextMenu.appendTagSubmenu(
      to: menu,
      handler: handler,
      store: store,
      bookmarkID: bookmarkID,
      language: language
    )
    if store.bookmark(bookmarkID: bookmarkID)?.isRepository == false {
      menu.addItem(.separator())
      let rename = NSMenuItem(
        title: L10n.string(.bookmarkFolderMenuRename, language: language),
        action: #selector(BookmarkTagMenuActions.renameFolder),
        keyEquivalent: ""
      )
      rename.target = handler
      menu.addItem(rename)
    }
    ContextMenuPresentation.popUp(menu, with: event, for: self, store: store, contextBookmarkID: bookmarkID)
  }
}