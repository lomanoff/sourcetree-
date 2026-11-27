import AppKit
import Combine
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
  private var panelController: FloatingPanelController?
  private(set) var statusItem: NSStatusItem?
  private let store = SidecarStore()

  func applicationDidFinishLaunching(_ notification: Notification) {
    NSApp.setActivationPolicy(.regular)

    setupStatusItem()
    panelController = FloatingPanelController(store: store) { [weak self] in
      self?.statusItem?.button
    }
    panelController?.onExpandedLayoutChange = { [weak self] expanded in
      self?.statusItem?.button?.state = expanded ? .on : .off
    }
    setupStoreObservation()
    store.onDetailLayoutNeeded = { [weak self] active in
      self?.panelController?.setDetailLayoutActive(active)
    }
    store.beginSourcetreeAvailabilityMonitoring()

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

  private func setupStatusItem() {
    statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    guard let button = statusItem?.button else { return }

    let icon = NSImage(systemSymbolName: "arrow.triangle.branch", accessibilityDescription: AppBranding.name)
    icon?.isTemplate = true
    button.image = icon
    button.imagePosition = .imageOnly
    button.toolTip = AppBranding.name
    button.action = #selector(statusItemClicked(_:))
    button.target = self
    button.sendAction(on: [.leftMouseUp, .rightMouseUp])
    button.state = .off
  }

  @objc private func statusItemClicked(_ sender: NSStatusBarButton) {
    let event = NSApp.currentEvent
    if event?.type == .rightMouseUp {
      let language = AppLanguageStore.shared.language
      let menu = NSMenu()
      menu.addItem(withTitle: L10n.string(.statusShowPanel, language: language), action: #selector(togglePanel), keyEquivalent: "")
      menu.addItem(withTitle: L10n.string(.statusSnapToSourcetree, language: language), action: #selector(snapToSourceTree), keyEquivalent: "")
      menu.addItem(withTitle: L10n.string(.statusReloadBookmarks, language: language), action: #selector(reloadBookmarks), keyEquivalent: "r")
      menu.addItem(.separator())
      menu.addItem(withTitle: L10n.string(.statusQuit, language: language), action: #selector(quit), keyEquivalent: "q")
      for item in menu.items { item.target = self }
      menu.popUp(positioning: nil, at: NSPoint(x: 0, y: sender.bounds.height), in: sender)
      return
    }
    togglePanel()
  }

  @objc private func quit() {
    NSApp.terminate(nil)
  }

  private func setupStoreObservation() {
    store.$stickToSourcetree
      .dropFirst()
      .sink { [weak self] enabled in
        self?.panelController?.toggleStick(enabled)
      }
      .store(in: &cancellables)

    store.$stickVerticalAlignment
      .dropFirst()
      .sink { [weak self] alignment in
        self?.panelController?.setStickVerticalAlignment(alignment)
      }
      .store(in: &cancellables)
  }

  private var cancellables = Set<AnyCancellable>()

  @objc private func togglePanel() {
    panelController?.show()
    NSApp.activate(ignoringOtherApps: true)
  }

  @objc private func snapToSourceTree() {
    panelController?.snapToSourcetree()
  }

  @objc private func reloadBookmarks() {
    store.reload()
  }
}