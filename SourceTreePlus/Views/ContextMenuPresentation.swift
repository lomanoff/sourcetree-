import AppKit
import ObjectiveC

enum ContextMenuPresentation {
  @MainActor
  static func popUp(
    _ menu: NSMenu,
    with event: NSEvent,
    for view: NSView,
    store: SidecarStore,
    contextBookmarkID: String
  ) {
    store.contextMenuBookmarkID = contextBookmarkID
    attachMenuDelegates(to: menu) { [weak store] in
      store?.contextMenuBookmarkID = nil
    }
    NSMenu.popUpContextMenu(menu, with: event, for: view)
  }

  @MainActor
  private static func attachMenuDelegates(to menu: NSMenu, onRootDidClose: (() -> Void)?) {
    let delegate = MenuHighlightDelegate()
    delegate.onDidClose = onRootDidClose
    menu.delegate = delegate
    objc_setAssociatedObject(
      menu,
      &MenuAssociateKeys.highlightDelegate,
      delegate,
      .OBJC_ASSOCIATION_RETAIN_NONATOMIC
    )
    for item in menu.items {
      if let submenu = item.submenu {
        attachMenuDelegates(to: submenu, onRootDidClose: nil)
      }
    }
  }
}

private enum MenuAssociateKeys {
  static var highlightDelegate: UInt8 = 0
}

private final class MenuHighlightDelegate: NSObject, NSMenuDelegate {
  var onDidClose: (() -> Void)?

  func menu(_ menu: NSMenu, willHighlight item: NSMenuItem?) {
    for menuItem in menu.items {
      menuItem.view?.needsDisplay = true
    }
  }

  func menuDidClose(_ menu: NSMenu) {
    onDidClose?()
  }
}