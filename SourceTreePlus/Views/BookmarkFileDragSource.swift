import AppKit
import SwiftUI

/// Полная строка репозитория: drag file URL + контекстное меню по правому клику.
enum BookmarkFileDragHostMode {
  /// Drag папки + AppKit-меню по правому клику.
  case dragAndContextMenu
  /// Только AppKit-контекстное меню (избранное: левый клик и reorder проходят в List).
  case contextMenuOnly
}

struct BookmarkFileDragSource: NSViewRepresentable {
  @ObservedObject var store: SidecarStore
  let bookmarkID: String
  let path: String
  let isFavorite: Bool
  var mode: BookmarkFileDragHostMode = .dragAndContextMenu

  func makeNSView(context: Context) -> FileDragHostView {
    let view = FileDragHostView()
    view.configure(
      store: store,
      bookmarkID: bookmarkID,
      path: path,
      isFavorite: isFavorite,
      mode: mode
    )
    return view
  }

  func updateNSView(_ nsView: FileDragHostView, context: Context) {
    nsView.configure(
      store: store,
      bookmarkID: bookmarkID,
      path: path,
      isFavorite: isFavorite,
      mode: mode
    )
  }
}

@MainActor
final class FileDragHostView: NSView, NSDraggingSource {
  private weak var store: SidecarStore?
  private var bookmarkID = ""
  private var fileURL: URL?
  private var mouseDownEvent: NSEvent?
  private var dragSessionBegan = false
  private var preparingDragAccess = false
  private var isFavorite = false
  private var mode: BookmarkFileDragHostMode = .dragAndContextMenu
  override init(frame frameRect: NSRect) {
    super.init(frame: frameRect)
    wantsLayer = true
    layer?.backgroundColor = NSColor.clear.cgColor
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

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    nil
  }

  func configure(
    store: SidecarStore,
    bookmarkID: String,
    path: String,
    isFavorite: Bool,
    mode: BookmarkFileDragHostMode = .dragAndContextMenu
  ) {
    self.store = store
    self.bookmarkID = bookmarkID
    self.isFavorite = isFavorite
    self.mode = mode
    let expanded = (path as NSString).expandingTildeInPath
    fileURL = URL(fileURLWithPath: expanded, isDirectory: true)
  }

  override func hitTest(_ point: NSPoint) -> NSView? {
    guard bounds.contains(point) else { return nil }
    switch mode {
    case .dragAndContextMenu:
      return self
    case .contextMenuOnly:
      guard let event = NSApp.currentEvent else { return nil }
      switch event.type {
      case .rightMouseDown, .rightMouseUp, .rightMouseDragged:
        return self
      default:
        return nil
      }
    }
  }

  override func rightMouseDown(with event: NSEvent) {
    presentRepositoryContextMenu(with: event)
  }

  private func presentRepositoryContextMenu(with event: NSEvent) {
    guard let store, let fileURL else { return }
    BookmarkRepositoryContextMenu.present(
      store: store,
      bookmarkID: bookmarkID,
      path: fileURL.path,
      isFavorite: isFavorite,
      event: event,
      for: self
    )
  }

  override func mouseDown(with event: NSEvent) {
    guard mode == .dragAndContextMenu else { return }
    if event.clickCount == 2 && event.modifierFlags.contains(.control) {
      rightMouseDown(with: event)
      return
    }
    if event.clickCount >= 2, let path = fileURL?.path {
      openRepositoryInSourceTree(path: path)
      mouseDownEvent = nil
      dragSessionBegan = false
      return
    }
    dragSessionBegan = false
    mouseDownEvent = event

    guard let fileURL, !RepositoryDragAccess.isPreparedForDrag(to: fileURL.path) else { return }
    guard !preparingDragAccess else { return }

    preparingDragAccess = true
    let path = fileURL.path
    Task { @MainActor [weak self] in
      defer { self?.preparingDragAccess = false }
      _ = await RepositoryDragAccess.prepareForDragIfNeeded(to: path)
    }
  }

  override func mouseDragged(with event: NSEvent) {
    guard mode == .dragAndContextMenu else { return }
    guard !dragSessionBegan, let mouseDownEvent, let fileURL else { return }
    if preparingDragAccess { return }

    let start = mouseDownEvent.locationInWindow
    let current = event.locationInWindow
    let dx = current.x - start.x
    let dy = current.y - start.y
    guard hypot(dx, dy) >= 4 else { return }

    guard RepositoryDragAccess.isPreparedForDrag(to: fileURL.path) else { return }

    beginDragging(fileURL: fileURL, event: event)
  }

  override func mouseUp(with event: NSEvent) {
    defer {
      RepositoryDragAccess.endAccessForActiveDrag()
      mouseDownEvent = nil
      dragSessionBegan = false
    }

    guard mode == .dragAndContextMenu, !dragSessionBegan, mouseDownEvent != nil else { return }
    if event.clickCount >= 2, let path = fileURL?.path {
      openRepositoryInSourceTree(path: path)
      return
    }
    guard event.clickCount == 1, let store else { return }
    let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
    let shift = flags.contains(.shift)
    let command = flags.contains(.command)
    if shift || command {
      store.selectRepositoryFromListClick(
        bookmarkID: bookmarkID,
        shiftHeld: shift,
        commandHeld: command
      )
    } else {
      store.clearRepositoryListSelection(keepingListFocusOn: bookmarkID)
    }
  }

  private func beginDragging(fileURL: URL, event: NSEvent) {
    guard !dragSessionBegan else { return }
    dragSessionBegan = true

    RepositoryDragAccess.beginAccessForActiveDrag(repositoryPath: fileURL.path)

    let item = NSDraggingItem(pasteboardWriter: fileURL as NSURL)
    let icon = NSWorkspace.shared.icon(forFile: fileURL.path)
    let imageSize = NSSize(width: 32, height: 32)
    item.setDraggingFrame(centeredDragFrame(imageSize: imageSize), contents: nil)
    item.imageComponentsProvider = {
      let component = NSDraggingImageComponent(key: .icon)
      component.contents = icon
      component.frame = NSRect(origin: .zero, size: imageSize)
      return [component]
    }

    _ = beginDraggingSession(with: [item], event: event, source: self)
  }

  func draggingSession(
    _ session: NSDraggingSession,
    sourceOperationMaskFor context: NSDraggingContext
  ) -> NSDragOperation {
    .copy
  }

  func draggingSession(
    _ session: NSDraggingSession,
    endedAt screenPoint: NSPoint,
    operation: NSDragOperation
  ) {
    RepositoryDragAccess.endAccessForActiveDrag()
    dragSessionBegan = false
    mouseDownEvent = nil
  }

  private func openRepositoryInSourceTree(path: String) {
    store?.clearRepositoryListHighlightAfterOpen()
    store?.openInSourceTree(path)
  }

  private func centeredDragFrame(imageSize: NSSize) -> NSRect {
    NSRect(
      x: bounds.midX - imageSize.width / 2,
      y: bounds.midY - imageSize.height / 2,
      width: imageSize.width,
      height: imageSize.height
    )
  }
}