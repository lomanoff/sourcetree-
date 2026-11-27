import AppKit
import SwiftUI

/// Полная строка репозитория: drag file URL + контекстное меню по правому клику.
struct BookmarkFileDragSource: NSViewRepresentable {
  let path: String
  let isFavorite: Bool
  let onToggleFavorite: () -> Void
  let onOpenInSourceTree: (String) -> Void
  let onShowInFinder: (String) -> Void
  let onCopyPath: (String) -> Void

  func makeNSView(context: Context) -> FileDragHostView {
    let view = FileDragHostView()
    view.configure(
      path: path,
      isFavorite: isFavorite,
      onToggleFavorite: onToggleFavorite,
      onOpenInSourceTree: onOpenInSourceTree,
      onShowInFinder: onShowInFinder,
      onCopyPath: onCopyPath
    )
    return view
  }

  func updateNSView(_ nsView: FileDragHostView, context: Context) {
    nsView.configure(
      path: path,
      isFavorite: isFavorite,
      onToggleFavorite: onToggleFavorite,
      onOpenInSourceTree: onOpenInSourceTree,
      onShowInFinder: onShowInFinder,
      onCopyPath: onCopyPath
    )
  }
}

@MainActor
final class FileDragHostView: NSView, NSDraggingSource {
  private var fileURL: URL?
  private var mouseDownEvent: NSEvent?
  private var dragSessionBegan = false
  private var preparingDragAccess = false

  private var isFavorite = false
  private var onToggleFavorite: (() -> Void)?
  private var onOpenInSourceTree: ((String) -> Void)?
  private var onShowInFinder: ((String) -> Void)?
  private var onCopyPath: ((String) -> Void)?
  private var menuActions: BookmarkRepositoryMenuActions?

  override init(frame frameRect: NSRect) {
    super.init(frame: frameRect)
    wantsLayer = true
    layer?.backgroundColor = NSColor.clear.cgColor
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    nil
  }

  func configure(
    path: String,
    isFavorite: Bool,
    onToggleFavorite: @escaping () -> Void,
    onOpenInSourceTree: @escaping (String) -> Void,
    onShowInFinder: @escaping (String) -> Void,
    onCopyPath: @escaping (String) -> Void
  ) {
    self.isFavorite = isFavorite
    self.onToggleFavorite = onToggleFavorite
    self.onOpenInSourceTree = onOpenInSourceTree
    self.onShowInFinder = onShowInFinder
    self.onCopyPath = onCopyPath
    let expanded = (path as NSString).expandingTildeInPath
    fileURL = URL(fileURLWithPath: expanded, isDirectory: true)
  }

  override func hitTest(_ point: NSPoint) -> NSView? {
    guard bounds.contains(point) else { return nil }
    return self
  }

  override func rightMouseDown(with event: NSEvent) {
    guard let onToggleFavorite, let onShowInFinder, let onCopyPath else { return }
    let path = fileURL?.path ?? ""
    let actions = BookmarkRepositoryMenuActions(
      path: path,
      onToggleFavorite: onToggleFavorite,
      onShowInFinder: onShowInFinder,
      onCopyPath: onCopyPath
    )
    menuActions = actions
    let menu = BookmarkRepositoryContextMenu.makeMenu(isFavorite: isFavorite, actions: actions)
    NSMenu.popUpContextMenu(menu, with: event, for: self)
  }

  override func mouseDown(with event: NSEvent) {
    if event.clickCount == 2 && event.modifierFlags.contains(.control) {
      rightMouseDown(with: event)
      return
    }
    if event.clickCount == 2, let path = fileURL?.path {
      onOpenInSourceTree?(path)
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

  override func mouseUp(with: NSEvent) {
    RepositoryDragAccess.endAccessForActiveDrag()
    mouseDownEvent = nil
    dragSessionBegan = false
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

  private func centeredDragFrame(imageSize: NSSize) -> NSRect {
    NSRect(
      x: bounds.midX - imageSize.width / 2,
      y: bounds.midY - imageSize.height / 2,
      width: imageSize.width,
      height: imageSize.height
    )
  }
}