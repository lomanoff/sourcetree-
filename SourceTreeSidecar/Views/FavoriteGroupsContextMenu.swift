import AppKit

@MainActor
final class FavoriteGroupPlacementToken: NSObject {
  let groupID: String
  init(_ groupID: String) { self.groupID = groupID }
}

enum FavoriteGroupsContextMenu {
  @MainActor
  static func appendPlaceInGroupSubmenu(
    to menu: NSMenu,
    handler: BookmarkRepositoryMenuActions,
    store: SidecarStore,
    bookmarkID: String,
    language: AppLanguage
  ) {
    let submenu = NSMenu()

    let newGroup = NSMenuItem(
      title: L10n.string(.favoriteRepoMenuNewGroupItem, language: language),
      action: #selector(BookmarkRepositoryMenuActions.wrapInNewFavoriteGroup),
      keyEquivalent: ""
    )
    newGroup.target = handler
    submenu.addItem(newGroup)

    let groups = FavoriteListEditor.allGroupMenuEntries(store.favoriteList)
    let currentParent = FavoriteListEditor.parentGroupID(containingRepository: bookmarkID, in: store.favoriteList)
    let available = groups.filter { $0.id != currentParent }

    if !available.isEmpty {
      submenu.addItem(.separator())
      for entry in available {
        let indent = String(repeating: "  ", count: entry.depth)
        let item = NSMenuItem(
          title: indent + entry.title,
          action: #selector(BookmarkRepositoryMenuActions.placeInFavoriteGroup(_:)),
          keyEquivalent: ""
        )
        item.target = handler
        item.representedObject = FavoriteGroupPlacementToken(entry.id)
        submenu.addItem(item)
      }
    }

    let parent = NSMenuItem(
      title: L10n.string(.favoriteRepoMenuPlaceInGroup, language: language),
      action: nil,
      keyEquivalent: ""
    )
    parent.submenu = submenu
    menu.addItem(parent)
  }
}