import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
  private var panelController: FloatingPanelController?
  private let store = SidecarStore()

  func applicationDidFinishLaunching(_ notification: Notification) {
    NSApp.setActivationPolicy(.regular)
    setupMainMenu()

    panelController = FloatingPanelController(store: store) { nil }
    store.onDetailLayoutNeeded = { [weak self] active in
      self?.panelController?.setDetailLayoutActive(active)
    }

    DispatchQueue.main.async { [weak self] in
      self?.panelController?.show()
    }
  }

  func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
    panelController?.show()
    return true
  }

  func applicationWillTerminate(_ notification: Notification) {
    panelController?.saveWindowLayout()
  }

  private func setupMainMenu() {
    let mainMenu = NSMenu()

    let appMenuItem = NSMenuItem()
    mainMenu.addItem(appMenuItem)

    let appMenu = NSMenu()
    appMenuItem.submenu = appMenu

    let language = AppLanguageStore.shared.language
    appMenu.addItem(
      withTitle: L10n.string(.statusReloadBookmarks, language: language),
      action: #selector(reloadBookmarks),
      keyEquivalent: "r"
    )
    appMenu.addItem(.separator())
    appMenu.addItem(
      withTitle: L10n.string(.statusQuit, language: language),
      action: #selector(quit),
      keyEquivalent: "q"
    )
    for item in appMenu.items { item.target = self }

    NSApp.mainMenu = mainMenu
  }

  @objc private func quit() {
    NSApp.terminate(nil)
  }

  @objc private func reloadBookmarks() {
    store.reload()
  }
}