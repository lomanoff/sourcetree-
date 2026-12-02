import AppKit
import SwiftUI
import UniformTypeIdentifiers

// MARK: - Drop policy

/// Разделение drag **наружу** (file URL) и drop **внутри** списка.
enum RepositoryListDropGuard {
  static func acceptsInternalDrop(
    isRepositoryExportDragInProgress: Bool,
    info: DropInfo,
    types: [UTType]
  ) -> Bool {
    guard !isRepositoryExportDragInProgress else { return false }
    return info.hasItemsConforming(to: types)
  }
}

extension View {
  func repositoryListClearsDropHighlightOnExportEnd(
    store: SidecarStore,
    isTargeted: Binding<Bool>
  ) -> some View {
    onChange(of: store.isRepositoryExportDragInProgress) { _, exportDrag in
      if exportDrag == false {
        isTargeted.wrappedValue = false
      }
    }
  }
}

// MARK: - Row chrome

enum RepositoryListRowChrome {
  static var exportStripWidth: CGFloat { RepositoryExportDragService.Chrome.leadingStripWidth }
}

/// Единая строка репозитория: избранное, закладки, список по тегам.
struct RepositoryListRow: View {
  let item: BookmarkItem
  @ObservedObject var store: SidecarStore
  @ObservedObject private var languageStore = AppLanguageStore.shared

  @ViewBuilder
  var body: some View {
    if item.isRepository, let path = item.path {
      rowContent(path: path)
    }
  }

  @ViewBuilder
  private func rowContent(path: String) -> some View {
    let bookmarkID = item.id
    let isFavorite = store.isFavorite(bookmarkID: bookmarkID)
    let isGitLoading = store.isGitStatusLoading(bookmarkID: bookmarkID)
    let gitSnapshot = store.gitStatusByBookmarkID[bookmarkID]
    let gitStatusTooltip = RepositoryListGitStatusTooltip.make(
      isLoading: isGitLoading,
      snapshot: gitSnapshot,
      language: languageStore.language
    )
    let absentFromSourceTree = !store.isRegisteredInSourceTree(bookmarkID: bookmarkID)

    BookmarkRowLabel(
      title: item.name,
      systemImage: "arrow.triangle.branch",
      style: .repository,
      tag: store.tag(for: bookmarkID),
      showsFavoriteStar: store.favoritesLayout == .byTag && isFavorite,
      gitSnapshot: gitSnapshot,
      isGitStatusLoading: isGitLoading,
      absentFromSourceTree: absentFromSourceTree,
      absentFromSourceTreeNote: absentFromSourceTree ? languageStore.t(.repositoryAbsentFromSourceTree) : nil
    )
    .overlay {
      RepositoryRowContextMenuHost(
        store: store,
        bookmarkID: bookmarkID,
        path: path,
        isFavorite: isFavorite
      )
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .padding(.trailing, RepositoryListGitStatusChrome.statusStripWidth)
    }
    .bookmarkListRowInteractiveFrame()
    .overlay(alignment: .trailing) {
      RepositoryRowGitStatusHost(
        text: gitStatusTooltip,
        store: store,
        bookmarkID: bookmarkID,
        path: path,
        isFavorite: isFavorite
      )
      .frame(width: RepositoryListGitStatusChrome.statusStripWidth)
      .frame(maxHeight: .infinity)
    }
    .bookmarkContextMenuListRowHighlight(bookmarkID: bookmarkID, store: store)
    .bookmarkListTapAdjustsRepositorySelection(store: store, repositoryBookmarkID: bookmarkID)
    .bookmarkListDoubleClickOpensInSourceTree(store: store, repositoryPath: path)
  }
}

struct BookmarkOutlineRow: View {
  let item: BookmarkItem
  @ObservedObject var store: SidecarStore

  var body: some View {
    RepositoryListRow(item: item, store: store)
  }
}

// MARK: - Подключение export drag ко всем спискам (поверх section modifiers)

extension View {
  /// Внешний file drag — **последний** слой строки (избранное / закладки / теги).
  func repositoryExportDragOverlay(
    store: SidecarStore,
    path: String
  ) -> some View {
    overlay(alignment: .leading) {
      RepositoryExportDragOverlayHost(store: store, path: path)
        .frame(width: RepositoryListRowChrome.exportStripWidth, height: BookmarkListChrome.rowMinHeight)
    }
  }
}

// MARK: - Context menu host

struct RepositoryRowContextMenuHost: NSViewRepresentable {
  @ObservedObject var store: SidecarStore
  let bookmarkID: String
  let path: String
  let isFavorite: Bool

  func makeNSView(context: Context) -> RepositoryRowContextMenuView {
    let view = RepositoryRowContextMenuView()
    view.configure(store: store, bookmarkID: bookmarkID, path: path, isFavorite: isFavorite)
    return view
  }

  func updateNSView(_ nsView: RepositoryRowContextMenuView, context: Context) {
    nsView.configure(store: store, bookmarkID: bookmarkID, path: path, isFavorite: isFavorite)
  }
}

@MainActor
final class RepositoryRowContextMenuView: NSView {
  private weak var store: SidecarStore?
  private var bookmarkID = ""
  private var fileURL: URL?
  private var isFavorite = false

  override init(frame frameRect: NSRect) {
    super.init(frame: frameRect)
    wantsLayer = true
    layer?.backgroundColor = NSColor.clear.cgColor
    autoresizingMask = [.width, .height]
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { nil }

  func configure(store: SidecarStore, bookmarkID: String, path: String, isFavorite: Bool) {
    self.store = store
    self.bookmarkID = bookmarkID
    self.isFavorite = isFavorite
    let expanded = (path as NSString).expandingTildeInPath
    fileURL = URL(fileURLWithPath: expanded, isDirectory: true)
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
}

// MARK: - File export host (`RepositoryExportDragService`)

struct RepositoryExportDragOverlayHost: NSViewRepresentable {
  @ObservedObject var store: SidecarStore
  let path: String

  func makeNSView(context: Context) -> RepositoryExportDragOverlayView {
    let view = RepositoryExportDragOverlayView()
    view.configure(store: store, path: path)
    return view
  }

  func updateNSView(_ nsView: RepositoryExportDragOverlayView, context: Context) {
    nsView.configure(store: store, path: path)
  }
}

@MainActor
final class RepositoryExportDragOverlayView: NSView, NSDraggingSource {
  private weak var store: SidecarStore?
  private var fileURL: URL?
  private var mouseDownEvent: NSEvent?
  private var dragSessionActive = false
  private var preparingDragAccess = false

  override init(frame frameRect: NSRect) {
    super.init(frame: frameRect)
    wantsLayer = true
    layer?.backgroundColor = NSColor.clear.cgColor
    autoresizingMask = [.width, .height]
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { nil }

  func configure(store: SidecarStore, path: String) {
    self.store = store
    let expanded = (path as NSString).expandingTildeInPath
    fileURL = URL(fileURLWithPath: expanded, isDirectory: true)
    Task { @MainActor in
      await RepositoryExportDragService.prepareExportIfNeeded(for: expanded)
    }
  }

  override var acceptsFirstResponder: Bool { true }

  override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

  override func hitTest(_ point: NSPoint) -> NSView? {
    bounds.contains(point) ? self : nil
  }

  override func mouseEntered(with event: NSEvent) {
    guard let fileURL else { return }
    Task { @MainActor in
      await RepositoryExportDragService.prepareExportIfNeeded(for: fileURL.path)
    }
  }

  override func mouseDown(with event: NSEvent) {
    dragSessionActive = false
    mouseDownEvent = event

    guard let fileURL, !RepositoryExportDragService.isReadyToExport(path: fileURL.path) else { return }
    guard !preparingDragAccess else { return }

    preparingDragAccess = true
    let dragPath = fileURL.path
    Task { @MainActor [weak self] in
      defer { self?.preparingDragAccess = false }
      await RepositoryExportDragService.prepareExportIfNeeded(for: dragPath)
    }
  }

  override func mouseDragged(with event: NSEvent) {
    guard !dragSessionActive, let mouseDownEvent, let fileURL, let store else { return }
    if preparingDragAccess { return }

    let start = mouseDownEvent.locationInWindow
    let current = event.locationInWindow
    guard hypot(current.x - start.x, current.y - start.y) >= RepositoryExportDragService.Chrome.distanceThreshold else { return }
    guard RepositoryExportDragService.isReadyToExport(path: fileURL.path) else { return }

    dragSessionActive = true
    self.mouseDownEvent = nil
    _ = RepositoryExportDragService.startDraggingFolder(
      at: fileURL,
      from: self,
      event: event,
      store: store
    )
  }

  override func mouseUp(with event: NSEvent) {
    if dragSessionActive { return }
    mouseDownEvent = nil
  }

  func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation {
    .copy
  }

  func draggingSession(_ session: NSDraggingSession, endedAt screenPoint: NSPoint, operation: NSDragOperation) {
    dragSessionActive = false
    if let store {
      RepositoryExportDragService.draggingSessionEnded(notifying: store)
    }
  }
}

// MARK: - Git status host

struct RepositoryRowGitStatusHost: NSViewRepresentable {
  let text: String
  @ObservedObject var store: SidecarStore
  let bookmarkID: String
  let path: String
  let isFavorite: Bool

  func makeNSView(context: Context) -> RepositoryRowGitStatusView {
    let view = RepositoryRowGitStatusView()
    view.configure(
      text: text,
      store: store,
      bookmarkID: bookmarkID,
      path: path,
      isFavorite: isFavorite
    )
    return view
  }

  func updateNSView(_ nsView: RepositoryRowGitStatusView, context: Context) {
    nsView.configure(
      text: text,
      store: store,
      bookmarkID: bookmarkID,
      path: path,
      isFavorite: isFavorite
    )
  }
}

@MainActor
final class RepositoryRowGitStatusView: NSView {
  private weak var store: SidecarStore?
  private var bookmarkID = ""
  private var repositoryPath = ""
  private var isFavorite = false

  override init(frame frameRect: NSRect) {
    super.init(frame: frameRect)
    wantsLayer = true
    layer?.backgroundColor = NSColor.clear.cgColor
    autoresizingMask = [.height]
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { nil }

  func configure(
    text: String,
    store: SidecarStore,
    bookmarkID: String,
    path: String,
    isFavorite: Bool
  ) {
    self.store = store
    self.bookmarkID = bookmarkID
    self.repositoryPath = (path as NSString).expandingTildeInPath
    self.isFavorite = isFavorite
    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
    toolTip = trimmed.isEmpty ? nil : trimmed
  }

  override func hitTest(_ point: NSPoint) -> NSView? {
    bounds.contains(point) ? self : nil
  }

  override func mouseUp(with event: NSEvent) {
    guard store?.isRepositoryExportDragInProgress != true else { return }
    if event.clickCount >= 2 {
      store?.clearRepositoryListHighlightAfterOpen()
      store?.openInSourceTree(repositoryPath)
      return
    }
    guard event.clickCount == 1, let store else { return }
    let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
    if flags.contains(.shift) || flags.contains(.command) {
      store.selectRepositoryFromListClick(
        bookmarkID: bookmarkID,
        shiftHeld: flags.contains(.shift),
        commandHeld: flags.contains(.command)
      )
    } else {
      store.clearRepositoryListSelection(keepingListFocusOn: bookmarkID)
    }
  }

  override func rightMouseDown(with event: NSEvent) {
    guard let store else { return }
    BookmarkRepositoryContextMenu.present(
      store: store,
      bookmarkID: bookmarkID,
      path: repositoryPath,
      isFavorite: isFavorite,
      event: event,
      for: self
    )
  }
}