import AppKit

@MainActor
final class FavoriteGroupMenuActions: NSObject {
  private weak var store: SidecarStore?
  private let groupID: String
  private var groupTitle: String
  private let language: AppLanguage

  init(store: SidecarStore, groupID: String, groupTitle: String, language: AppLanguage) {
    self.store = store
    self.groupID = groupID
    self.groupTitle = groupTitle
    self.language = language
  }

  @objc func renameGroup() {
    guard let store else { return }
    guard
      let title = MacTextInputAlert.prompt(
        title: L10n.string(.favoriteGroupRenamePromptTitle, language: language),
        message: "",
        defaultText: groupTitle,
        okTitle: L10n.string(.favoriteGroupRenameConfirm, language: language),
        cancelTitle: L10n.string(.favoriteGroupRenameCancel, language: language)
      )
    else { return }
    store.renameFavoriteGroup(groupID: groupID, title: title)
  }

  @objc func deleteGroup() {
    store?.dissolveFavoriteGroup(groupID: groupID)
  }

  @objc func showDetails() {
    store?.selectFavoriteGroupDetail(groupID: groupID)
  }

  @objc func refreshGitStatus() {
    store?.refreshGitStatus(inFavoriteGroup: groupID)
  }
}

enum FavoriteGroupContextMenu {
  @MainActor
  static func makeMenu(
    groupTitle: String,
    handler: FavoriteGroupMenuActions,
    language: AppLanguage
  ) -> NSMenu {
    let menu = NSMenu()

    let details = NSMenuItem(
      title: L10n.string(.contextMenuShowDetails, language: language),
      action: #selector(FavoriteGroupMenuActions.showDetails),
      keyEquivalent: ""
    )
    details.target = handler
    menu.addItem(details)

    let refreshGit = NSMenuItem(
      title: L10n.string(.contextMenuRefreshGitStatus, language: language),
      action: #selector(FavoriteGroupMenuActions.refreshGitStatus),
      keyEquivalent: ""
    )
    refreshGit.target = handler
    menu.addItem(refreshGit)

    menu.addItem(.separator())

    let rename = NSMenuItem(
      title: L10n.string(.favoriteGroupMenuRename, language: language),
      action: #selector(FavoriteGroupMenuActions.renameGroup),
      keyEquivalent: ""
    )
    rename.target = handler
    menu.addItem(rename)

    menu.addItem(.separator())

    let remove = NSMenuItem(
      title: L10n.string(.favoriteGroupMenuDelete, language: language),
      action: #selector(FavoriteGroupMenuActions.deleteGroup),
      keyEquivalent: ""
    )
    remove.target = handler
    menu.addItem(remove)

    return menu
  }
}