import AppKit
import SwiftUI
import UniformTypeIdentifiers

@MainActor
final class BookmarkFolderPlacementToken: NSObject {
  let folderID: String
  init(_ folderID: String) { self.folderID = folderID }
}

@MainActor
final class BookmarkFolderMenuActions: NSObject {
  private weak var store: SidecarStore?
  private let folderID: String
  private var folderTitle: String
  private let language: AppLanguage

  init(store: SidecarStore, folderID: String, folderTitle: String, language: AppLanguage) {
    self.store = store
    self.folderID = folderID
    self.folderTitle = folderTitle
    self.language = language
  }

  @objc func renameFolder() {
    guard let store else { return }
    guard
      let title = MacTextInputAlert.prompt(
        title: L10n.string(.bookmarkFolderRenamePromptTitle, language: language),
        message: "",
        defaultText: folderTitle,
        okTitle: L10n.string(.favoriteGroupRenameConfirm, language: language),
        cancelTitle: L10n.string(.favoriteGroupRenameCancel, language: language)
      )
    else { return }
    store.renameBookmarkFolder(bookmarkID: folderID, title: title)
  }

  @objc func deleteFolder() {
    store?.dissolveBookmarkFolder(bookmarkID: folderID)
  }

  @objc func showDetails() {
    store?.selectBookmarkFolderDetail(bookmarkID: folderID)
  }

  @objc func refreshGitStatus() {
    store?.refreshGitStatus(inBookmarkFolder: folderID)
  }

  @objc func setRepositoryTag(_ sender: NSMenuItem) {
    guard let token = sender.representedObject as? RepositoryTagToken else { return }
    store?.setTag(token.tag, for: folderID)
  }
}

enum BookmarkFolderContextMenu {
  @MainActor
  static func makeMenu(
    folderTitle: String,
    handler: BookmarkFolderMenuActions,
    store: SidecarStore,
    folderID: String,
    language: AppLanguage
  ) -> NSMenu {
    let menu = NSMenu()

    let details = NSMenuItem(
      title: L10n.string(.contextMenuShowDetails, language: language),
      action: #selector(BookmarkFolderMenuActions.showDetails),
      keyEquivalent: ""
    )
    details.target = handler
    menu.addItem(details)

    let refreshGit = NSMenuItem(
      title: L10n.string(.contextMenuRefreshGitStatus, language: language),
      action: #selector(BookmarkFolderMenuActions.refreshGitStatus),
      keyEquivalent: ""
    )
    refreshGit.target = handler
    menu.addItem(refreshGit)

    menu.addItem(.separator())
    RepositoryTagsContextMenu.appendTagSubmenu(
      to: menu,
      handler: handler,
      store: store,
      bookmarkID: folderID,
      language: language
    )
    menu.addItem(.separator())

    let rename = NSMenuItem(
      title: L10n.string(.bookmarkFolderMenuRename, language: language),
      action: #selector(BookmarkFolderMenuActions.renameFolder),
      keyEquivalent: ""
    )
    rename.target = handler
    menu.addItem(rename)

    menu.addItem(.separator())

    let remove = NSMenuItem(
      title: L10n.string(.bookmarkFolderMenuDelete, language: language),
      action: #selector(BookmarkFolderMenuActions.deleteFolder),
      keyEquivalent: ""
    )
    remove.target = handler
    menu.addItem(remove)

    return menu
  }
}

enum BookmarkFoldersContextMenu {
  @MainActor
  static func appendMoveToFolderSubmenu(
    to menu: NSMenu,
    handler: BookmarkRepositoryMenuActions,
    store: SidecarStore,
    bookmarkID: String,
    language: AppLanguage
  ) {
    let submenu = NSMenu()

    let newFolder = NSMenuItem(
      title: L10n.string(.bookmarkRepoMenuNewFolderItem, language: language),
      action: #selector(BookmarkRepositoryMenuActions.wrapInNewBookmarkFolder),
      keyEquivalent: ""
    )
    newFolder.target = handler
    submenu.addItem(newFolder)

    let folders = SidecarHierarchyEditor.allFolderMenuEntries(in: store.roots)
    let currentParent = SidecarHierarchyEditor.parentFolderID(containingRepository: bookmarkID, in: store.roots)
    let available = folders.filter { $0.id != currentParent }

    if !available.isEmpty {
      submenu.addItem(.separator())
      for entry in available {
        let indent = String(repeating: "  ", count: entry.depth)
        let item = NSMenuItem(
          title: indent + entry.title,
          action: #selector(BookmarkRepositoryMenuActions.placeInBookmarkFolder(_:)),
          keyEquivalent: ""
        )
        item.target = handler
        item.representedObject = BookmarkFolderPlacementToken(entry.id)
        submenu.addItem(item)
      }
    }

    let parent = NSMenuItem(
      title: L10n.string(.bookmarkRepoMenuPlaceInFolder, language: language),
      action: nil,
      keyEquivalent: ""
    )
    parent.submenu = submenu
    menu.addItem(parent)
  }
}

struct BookmarkFolderContextOverlay: NSViewRepresentable {
  @ObservedObject var store: SidecarStore
  let folderID: String
  let folderTitle: String

  func makeNSView(context: Context) -> BookmarkFolderContextHostView {
    let view = BookmarkFolderContextHostView()
    view.configure(store: store, folderID: folderID, folderTitle: folderTitle)
    return view
  }

  func updateNSView(_ nsView: BookmarkFolderContextHostView, context: Context) {
    nsView.configure(store: store, folderID: folderID, folderTitle: folderTitle)
  }
}

@MainActor
final class BookmarkFolderContextHostView: NSView {
  private weak var store: SidecarStore?
  private var folderID = ""
  private var folderTitle = ""

  override init(frame frameRect: NSRect) {
    super.init(frame: frameRect)
    wantsLayer = true
    layer?.backgroundColor = NSColor.clear.cgColor
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { nil }

  func configure(store: SidecarStore, folderID: String, folderTitle: String) {
    self.store = store
    self.folderID = folderID
    self.folderTitle = folderTitle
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
    BookmarkListRowHoverSupport.mouseEntered(rowID: folderID, store: store)
  }

  override func mouseExited(with event: NSEvent) {
    BookmarkListRowHoverSupport.mouseExited(rowID: folderID, store: store)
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
    let handler = BookmarkFolderMenuActions(
      store: store,
      folderID: folderID,
      folderTitle: folderTitle,
      language: language
    )
    let menu = BookmarkFolderContextMenu.makeMenu(
      folderTitle: folderTitle,
      handler: handler,
      store: store,
      folderID: folderID,
      language: language
    )
    ContextMenuPresentation.popUp(menu, with: event, for: self, store: store, contextBookmarkID: folderID)
  }
}

private struct BookmarkFolderDropModifier: ViewModifier {
  let folderID: String
  @ObservedObject var store: SidecarStore
  @State private var isTargeted = false

  func body(content: Content) -> some View {
    content
      .onDrop(
        of: [.plainText],
        delegate: BookmarkFolderDropDelegate(folderID: folderID, store: store, isTargeted: $isTargeted)
      )
      .onChange(of: store.roots) { _, _ in
        isTargeted = false
      }
      .onChange(of: store.suppressListInsertionLine) { _, suppressed in
        if suppressed { isTargeted = false }
      }
      .repositoryListClearsDropHighlightOnExportEnd(store: store, isTargeted: $isTargeted)
      .onDisappear { isTargeted = false }
      .overlay {
        BookmarkListDropTargetOverlay(isTargeted: isTargeted)
      }
  }
}

@MainActor
private struct BookmarkFolderDropDelegate: DropDelegate {
  let folderID: String
  @ObservedObject var store: SidecarStore
  @Binding var isTargeted: Bool

  func validateDrop(info: DropInfo) -> Bool {
    RepositoryListDropGuard.acceptsInternalDrop(
      isRepositoryExportDragInProgress: store.isRepositoryExportDragInProgress,
      info: info,
      types: [.plainText]
    )
  }

  func dropEntered(info: DropInfo) {
    guard validateDrop(info: info) else { return }
    isTargeted = true
  }

  func dropUpdated(info: DropInfo) -> DropProposal? {
    guard validateDrop(info: info) else {
      isTargeted = false
      return nil
    }
    isTargeted = true
    return DropProposal(operation: .move)
  }

  func dropExited(info: DropInfo) {
    isTargeted = false
  }

  func dropEnded(info: DropInfo) {
    isTargeted = false
  }

  func performDrop(info: DropInfo) -> Bool {
    isTargeted = false
    store.suppressListInsertionLineBriefly()
    guard let draggedID = readRepositoryID(from: info) else { return false }
    guard !store.isFavorite(bookmarkID: draggedID) else { return false }
    store.moveRepositoriesToBookmarkFolder(bookmarkIDs: [draggedID], folderID: folderID)
    return true
  }

  private func readRepositoryID(from info: DropInfo) -> String? {
    let providers = info.itemProviders(for: [.plainText])
    guard let provider = providers.first else { return nil }
    var value: String?
    let group = DispatchGroup()
    group.enter()
    provider.loadItem(forTypeIdentifier: UTType.plainText.identifier, options: nil) { item, _ in
      defer { group.leave() }
      if let string = item as? String {
        value = string
      } else if let data = item as? Data, let string = String(data: data, encoding: .utf8) {
        value = string
      }
    }
    guard group.wait(timeout: .now() + 1) == .success else { return nil }
    guard let value, store.repository(bookmarkID: value) != nil else { return nil }
    return value
  }
}

extension View {
  func bookmarkFolderDropTarget(folderID: String, store: SidecarStore) -> some View {
    modifier(BookmarkFolderDropModifier(folderID: folderID, store: store))
  }
}