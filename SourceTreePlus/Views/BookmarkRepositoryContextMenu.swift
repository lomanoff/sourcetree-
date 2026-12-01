import AppKit

enum SourceTreeRepositoryMenuCopy {
  static func new(_ language: AppLanguage) -> String { L10n.string(.repoMenuNew, language: language) }
  static func open(_ language: AppLanguage) -> String { L10n.string(.repoMenuOpen, language: language) }
  static func quickLook(_ language: AppLanguage) -> String { L10n.string(.repoMenuQuickLook, language: language) }
  static func showInFinder(_ language: AppLanguage) -> String { L10n.string(.repoMenuShowInFinder, language: language) }
  static func openInTerminal(_ language: AppLanguage) -> String { L10n.string(.repoMenuOpenInTerminal, language: language) }
  static func rename(_ language: AppLanguage) -> String { L10n.string(.repoMenuRename, language: language) }
  static func delete(_ language: AppLanguage) -> String { L10n.string(.repoMenuDelete, language: language) }
  static func convertSSH(_ language: AppLanguage) -> String { L10n.string(.repoMenuConvertSSH, language: language) }
  static func publishRemote(_ language: AppLanguage) -> String { L10n.string(.repoMenuPublishRemote, language: language) }
  static func viewRemote(_ language: AppLanguage) -> String { L10n.string(.repoMenuViewRemote, language: language) }
  static func refreshAvatar(_ language: AppLanguage) -> String { L10n.string(.repoMenuRefreshAvatar, language: language) }
  static func copyPath(_ language: AppLanguage) -> String { L10n.string(.repoMenuCopyPath, language: language) }
  static func customActions(_ language: AppLanguage) -> String { L10n.string(.repoMenuCustomActions, language: language) }
  static func customActionsEmpty(_ language: AppLanguage) -> String { L10n.string(.repoMenuCustomActionsEmpty, language: language) }

  static func favoriteTitle(isFavorite: Bool, language: AppLanguage) -> String {
    let key: L10n.Key = isFavorite ? .repoMenuRemoveFavorite : .repoMenuAddFavorite
    return L10n.string(key, language: language)
  }

  static func showDetails(_ language: AppLanguage) -> String {
    L10n.string(.contextMenuShowDetails, language: language)
  }

  static func refreshGitStatus(_ language: AppLanguage) -> String {
    L10n.string(.contextMenuRefreshGitStatus, language: language)
  }

}

@MainActor
final class SourceTreeCustomActionToken: NSObject {
  let action: SourceTreeCustomAction
  init(_ action: SourceTreeCustomAction) { self.action = action }
}

@MainActor
final class BookmarkRepositoryMenuActions: NSObject {
  private weak var store: SidecarStore?
  private let path: String
  private let bookmarkID: String
  private let isFavorite: Bool

  init(
    store: SidecarStore,
    path: String,
    bookmarkID: String,
    isFavorite: Bool
  ) {
    self.store = store
    self.path = path
    self.bookmarkID = bookmarkID
    self.isFavorite = isFavorite
  }

  @objc func newRepository() {
    SourcetreeNewMenuActions.newRepositoryGroup(store: store!)
  }

  @objc func open() {
    forEachContextTarget { _, repoPath in
      store?.openInSourceTree(repoPath)
    }
  }

  @objc func showDetails() {
    store?.selectRepositoryDetail(bookmarkID: bookmarkID)
  }

  @objc func refreshGitStatus() {
    guard let store else { return }
    let ids = store.repositoryContextMenuTargetIDs(primaryBookmarkID: bookmarkID)
    store.refreshGitStatus(bookmarkIDs: ids)
  }

  @objc func quickLook() {
    forEachContextTarget { _, repoPath in
      RepositoryActionRunner.quickLook(path: repoPath)
    }
  }

  @objc func showInFinder() {
    forEachContextTarget { _, repoPath in
      store?.openInFinder(repoPath)
    }
  }

  @objc func openInTerminal() {
    forEachContextTarget { _, repoPath in
      RepositoryActionRunner.openInTerminal(path: repoPath)
    }
  }

  @objc func rename() {
    SourcetreeLauncher.launchApplication()
  }

  @objc func deleteRepo() {
    SourcetreeLauncher.launchApplication()
  }

  @objc func convertSSH() {
    SourcetreeLauncher.launchApplication()
  }

  @objc func publishRemote() {
    SourcetreeLauncher.launchApplication()
  }

  @objc func viewRemote() {
    forEachContextTarget { _, repoPath in
      RepositoryActionRunner.viewRemote(path: repoPath)
    }
  }

  @objc func refreshAvatar() {
    forEachContextTarget { _, repoPath in
      RepositoryActionRunner.refreshAvatar(path: repoPath)
    }
  }

  @objc func toggleFavorite() {
    forEachContextTarget { bookmarkID, _ in
      store?.toggleFavorite(bookmarkID: bookmarkID)
    }
  }

  @objc func wrapInNewFavoriteGroup() {
    guard let store else { return }
    let ids = store.favoriteRepositoryContextMenuTargetIDs(primaryBookmarkID: bookmarkID)
    store.wrapFavoriteRepositoriesInNewGroup(bookmarkIDs: ids)
  }

  @objc func placeInFavoriteGroup(_ sender: NSMenuItem) {
    guard let store, let token = sender.representedObject as? FavoriteGroupPlacementToken else { return }
    let ids = store.favoriteRepositoryContextMenuTargetIDs(primaryBookmarkID: bookmarkID)
    store.moveFavoriteRepositoriesToGroup(bookmarkIDs: ids, groupID: token.groupID)
  }

  @objc func wrapInNewBookmarkFolder() {
    guard let store else { return }
    let ids = store.bookmarkRepositoryContextMenuTargetIDs(primaryBookmarkID: bookmarkID)
    store.wrapRepositoriesInNewBookmarkFolder(bookmarkIDs: ids)
  }

  @objc func placeInBookmarkFolder(_ sender: NSMenuItem) {
    guard let store, let token = sender.representedObject as? BookmarkFolderPlacementToken else { return }
    let ids = store.bookmarkRepositoryContextMenuTargetIDs(primaryBookmarkID: bookmarkID)
    store.moveRepositoriesToBookmarkFolder(bookmarkIDs: ids, folderID: token.folderID)
  }

  @objc func copyPath() {
    let paths = contextTargetPaths()
    guard !paths.isEmpty else { return }
    NSPasteboard.general.clearContents()
    NSPasteboard.general.setString(paths.joined(separator: "\n"), forType: .string)
  }

  @objc func setRepositoryTag(_ sender: NSMenuItem) {
    guard let token = sender.representedObject as? RepositoryTagToken else { return }
    forEachContextTarget { bookmarkID, _ in
      store?.setTag(token.tag, for: bookmarkID)
    }
  }

  @objc func runCustomAction(_ sender: NSMenuItem) {
    guard let token = sender.representedObject as? SourceTreeCustomActionToken else { return }
    forEachContextTarget { _, repoPath in
      RepositoryActionRunner.runCustomAction(token.action, repositoryPath: repoPath)
    }
  }

  private func forEachContextTarget(_ body: (String, String) -> Void) {
    guard let store else { return }
    for bookmarkID in store.repositoryContextMenuTargetIDs(primaryBookmarkID: bookmarkID) {
      guard let path = store.repository(bookmarkID: bookmarkID)?.path else { continue }
      let expanded = NSString(string: path).expandingTildeInPath
      body(bookmarkID, expanded)
    }
  }

  private func contextTargetPaths() -> [String] {
    guard let store else { return [] }
    return store.repositoryContextMenuTargetIDs(primaryBookmarkID: bookmarkID).compactMap { id in
      guard let path = store.repository(bookmarkID: id)?.path else { return nil }
      return NSString(string: path).expandingTildeInPath
    }
  }
}

enum BookmarkRepositoryContextMenu {
  @MainActor
  static func present(
    store: SidecarStore,
    bookmarkID: String,
    path: String,
    isFavorite: Bool,
    event: NSEvent,
    for view: NSView
  ) {
    store.prepareRepositoryContextMenu(for: bookmarkID)
    store.refreshCustomActions()
    let handler = BookmarkRepositoryMenuActions(
      store: store,
      path: path,
      bookmarkID: bookmarkID,
      isFavorite: isFavorite
    )
    let language = AppLanguageStore.shared.language
    let menu = makeMenu(
      store: store,
      bookmarkID: bookmarkID,
      isFavorite: isFavorite,
      customActions: store.sourcetreeCustomActions,
      actions: handler,
      language: language
    )
    ContextMenuPresentation.popUp(menu, with: event, for: view, store: store, contextBookmarkID: bookmarkID)
  }

  @MainActor
  private static func appendCustomActionsSubmenu(
    to menu: NSMenu,
    actions: [SourceTreeCustomAction],
    handler: BookmarkRepositoryMenuActions,
    language: AppLanguage
  ) {
    let submenu = NSMenu()
    if actions.isEmpty {
      let empty = NSMenuItem(title: SourceTreeRepositoryMenuCopy.customActionsEmpty(language), action: nil, keyEquivalent: "")
      empty.isEnabled = false
      submenu.addItem(empty)
    } else {
      for action in actions {
        let item = NSMenuItem(
          title: action.name,
          action: #selector(BookmarkRepositoryMenuActions.runCustomAction(_:)),
          keyEquivalent: ""
        )
        item.target = handler
        item.representedObject = SourceTreeCustomActionToken(action)
        submenu.addItem(item)
      }
    }

    let parent = NSMenuItem(title: SourceTreeRepositoryMenuCopy.customActions(language), action: nil, keyEquivalent: "")
    parent.submenu = submenu
    menu.addItem(parent)
  }

  @MainActor
  static func makeMenu(
    store: SidecarStore,
    bookmarkID: String,
    isFavorite: Bool,
    customActions: [SourceTreeCustomAction],
    actions handler: BookmarkRepositoryMenuActions,
    language: AppLanguage
  ) -> NSMenu {
    let menu = NSMenu()

    append(
      menu,
      title: SourceTreeRepositoryMenuCopy.new(language),
      action: #selector(BookmarkRepositoryMenuActions.newRepository),
      target: handler
    )
    menu.addItem(.separator())

    append(
      menu,
      title: SourceTreeRepositoryMenuCopy.showDetails(language),
      action: #selector(BookmarkRepositoryMenuActions.showDetails),
      target: handler
    )
    append(
      menu,
      title: SourceTreeRepositoryMenuCopy.refreshGitStatus(language),
      action: #selector(BookmarkRepositoryMenuActions.refreshGitStatus),
      target: handler
    )
    append(menu, title: SourceTreeRepositoryMenuCopy.open(language), action: #selector(BookmarkRepositoryMenuActions.open), target: handler)
    append(menu, title: SourceTreeRepositoryMenuCopy.quickLook(language), action: #selector(BookmarkRepositoryMenuActions.quickLook), target: handler)
    append(menu, title: SourceTreeRepositoryMenuCopy.showInFinder(language), action: #selector(BookmarkRepositoryMenuActions.showInFinder), target: handler)
    append(menu, title: SourceTreeRepositoryMenuCopy.openInTerminal(language), action: #selector(BookmarkRepositoryMenuActions.openInTerminal), target: handler)

    RepositoryTagsContextMenu.appendTagSubmenu(
      to: menu,
      handler: handler,
      store: store,
      bookmarkID: bookmarkID,
      language: language
    )

    let fav = NSMenuItem(
      title: SourceTreeRepositoryMenuCopy.favoriteTitle(isFavorite: isFavorite, language: language),
      action: #selector(BookmarkRepositoryMenuActions.toggleFavorite),
      keyEquivalent: ""
    )
    fav.target = handler
    fav.image = menuSymbol(named: "star")
    menu.addItem(fav)

    if isFavorite {
      FavoriteGroupsContextMenu.appendPlaceInGroupSubmenu(
        to: menu,
        handler: handler,
        store: store,
        bookmarkID: bookmarkID,
        language: language
      )
    } else if store.repository(bookmarkID: bookmarkID) != nil {
      BookmarkFoldersContextMenu.appendMoveToFolderSubmenu(
        to: menu,
        handler: handler,
        store: store,
        bookmarkID: bookmarkID,
        language: language
      )
    }

    menu.addItem(.separator())

    append(menu, title: SourceTreeRepositoryMenuCopy.rename(language), action: #selector(BookmarkRepositoryMenuActions.rename), target: handler)
    append(menu, title: SourceTreeRepositoryMenuCopy.delete(language), action: #selector(BookmarkRepositoryMenuActions.deleteRepo), target: handler)
    append(menu, title: SourceTreeRepositoryMenuCopy.convertSSH(language), action: #selector(BookmarkRepositoryMenuActions.convertSSH), target: handler)
    append(menu, title: SourceTreeRepositoryMenuCopy.publishRemote(language), action: #selector(BookmarkRepositoryMenuActions.publishRemote), target: handler)
    menu.addItem(.separator())

    append(menu, title: SourceTreeRepositoryMenuCopy.viewRemote(language), action: #selector(BookmarkRepositoryMenuActions.viewRemote), target: handler)
    append(menu, title: SourceTreeRepositoryMenuCopy.refreshAvatar(language), action: #selector(BookmarkRepositoryMenuActions.refreshAvatar), target: handler)
    menu.addItem(.separator())

    append(menu, title: SourceTreeRepositoryMenuCopy.copyPath(language), action: #selector(BookmarkRepositoryMenuActions.copyPath), target: handler)
    menu.addItem(.separator())

    appendCustomActionsSubmenu(to: menu, actions: customActions, handler: handler, language: language)
    return menu
  }

  private static func append(_ menu: NSMenu, title: String, action: Selector, target: AnyObject) {
    let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
    item.target = target
    menu.addItem(item)
  }

  private static func menuSymbol(named name: String) -> NSImage? {
    let config = NSImage.SymbolConfiguration(pointSize: 13, weight: .medium)
    return NSImage(systemSymbolName: name, accessibilityDescription: nil)?
      .withSymbolConfiguration(config)
  }
}