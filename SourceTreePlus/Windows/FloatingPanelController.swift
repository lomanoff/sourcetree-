import AppKit
import SwiftUI

@MainActor
final class FloatingPanelController: NSObject, SidecarPanelLayoutHandling, NSWindowDelegate {
  private let panel: SidecarPanel
  private let backingView: GlassPanelBackingView
  private let hostingView: NSHostingView<SidecarRootView>

  private var compactFrame: NSRect?
  /// Frame окна до расширения под панель деталей (восстанавливается при закрытии).
  private var frameBeforeDetail: NSRect?
  private var isExpandedLayout = false
  private let statusBarButtonProvider: () -> NSStatusBarButton?
  private var isProgrammaticResize = false

  var onExpandedLayoutChange: ((Bool) -> Void)?

  var rootStore: SidecarStore {
    didSet { hostingView.rootView = SidecarRootView(store: rootStore) }
  }

  init(store: SidecarStore, statusBarButton: @escaping () -> NSStatusBarButton?) {
    self.rootStore = store
    self.statusBarButtonProvider = statusBarButton

    let initialFrame = HelpersPersistence.Window.load()
      ?? WindowPlacement.centeredFrame(size: SidecarWindowLayout.compactDefault)
    let initialSize = initialFrame.size

    panel = SidecarPanel(
      contentRect: initialFrame,
      styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
      backing: .buffered,
      defer: false
    )

    backingView = GlassPanelBackingView(frame: NSRect(origin: .zero, size: initialSize))
    backingView.autoresizingMask = [.width, .height]

    let content = SidecarRootView(store: store)
    hostingView = NSHostingView(rootView: content)
    hostingView.wantsLayer = true
    hostingView.layer?.backgroundColor = NSColor.clear.cgColor
    hostingView.translatesAutoresizingMaskIntoConstraints = false
    hostingView.sizingOptions = [.minSize]
    hostingView.setContentHuggingPriority(.defaultLow, for: .horizontal)
    hostingView.setContentHuggingPriority(.defaultLow, for: .vertical)
    hostingView.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
    hostingView.setContentCompressionResistancePriority(.defaultLow, for: .vertical)
    backingView.addSubview(hostingView)
    NSLayoutConstraint.activate([
      hostingView.leadingAnchor.constraint(equalTo: backingView.leadingAnchor),
      hostingView.trailingAnchor.constraint(equalTo: backingView.trailingAnchor),
      hostingView.topAnchor.constraint(equalTo: backingView.topAnchor),
      hostingView.bottomAnchor.constraint(equalTo: backingView.bottomAnchor),
    ])

    super.init()

    configurePanel()
    panel.delegate = self
    panel.layoutDelegate = self
    panel.contentView = backingView

    compactFrame = initialFrame
    refreshChromeForCurrentSize()
    WindowPlacement.ensureOnScreen(panel)
    presentPanelAggressively()
  }

  func show() {
    WindowPlacement.ensureOnScreen(panel)
    presentPanelAggressively()
  }

  func saveWindowLayout() {
    guard !isExpandedLayout else { return }
    HelpersPersistence.Window.save(panel.frame)
  }

  func setDetailLayoutActive(_ active: Bool) {
    guard !isExpandedLayout else { return }
    if active {
      let minWidth = SidecarWindowLayout.compactWithDetailWidth
      panel.minSize = NSSize(width: minWidth, height: SidecarWindowLayout.minSize.height)
      if frameBeforeDetail == nil {
        frameBeforeDetail = panel.frame
      }
      if panel.frame.width < minWidth {
        isProgrammaticResize = true
        var frame = panel.frame
        frame.size.width = minWidth
        panel.setFrame(frame, display: true)
        isProgrammaticResize = false
      }
    } else {
      panel.minSize = SidecarWindowLayout.minSize
      if let saved = frameBeforeDetail {
        isProgrammaticResize = true
        panel.setFrame(saved, display: true)
        isProgrammaticResize = false
        compactFrame = saved
        HelpersPersistence.Window.save(saved)
        frameBeforeDetail = nil
      }
    }
    refreshChromeForCurrentSize()
  }

  func toggleExpandedLayout() {
    if isExpandedLayout {
      exitExpandedLayout()
    } else {
      compactFrame = panel.frame
      isExpandedLayout = true

      let screen = panel.screen ?? NSScreen.main ?? NSScreen.screens.first!
      let size = SidecarWindowLayout.expandedSize(on: screen)
      let button = statusBarButtonProvider()
      isProgrammaticResize = true
      panel.setFrame(WindowPlacement.expandedBelowStatusBarIcon(button: button, size: size), display: true)
      isProgrammaticResize = false
    }
    refreshChromeForCurrentSize()
    onExpandedLayoutChange?(isExpandedLayout)
  }

  private func exitExpandedLayout() {
    guard isExpandedLayout else { return }
    isExpandedLayout = false

    if let compactFrame {
      isProgrammaticResize = true
      panel.setFrame(compactFrame, display: true)
      isProgrammaticResize = false
    } else {
      let size = SidecarWindowLayout.compactDefault
      isProgrammaticResize = true
      panel.setFrame(WindowPlacement.centeredFrame(size: size, on: panel.screen), display: true)
      isProgrammaticResize = false
    }

    refreshChromeForCurrentSize()
    onExpandedLayoutChange?(false)
  }

  func refreshChromeForCurrentSize() {
    let rounded = !isExpandedLayout && panel.frame.width < 560 && panel.frame.height < 780
    backingView.usesRoundedShell = rounded
  }

  func windowShouldClose(_ sender: NSWindow) -> Bool {
    panel.orderOut(nil)
    return false
  }

  func windowDidResize(_ notification: Notification) {
    refreshChromeForCurrentSize()
    guard !isProgrammaticResize, !isExpandedLayout else { return }
    compactFrame = panel.frame
    HelpersPersistence.Window.save(panel.frame)
  }

  func windowDidMove(_ notification: Notification) {
    guard !isProgrammaticResize, !isExpandedLayout else { return }
    compactFrame = panel.frame
    HelpersPersistence.Window.save(panel.frame)
  }

  private func configurePanel() {
    panel.title = AppBranding.name
    panel.level = .normal
    panel.hidesOnDeactivate = false
    panel.collectionBehavior = [.canJoinAllSpaces]
    panel.isMovableByWindowBackground = true
    panel.isMovable = true
    panel.isOpaque = false
    panel.backgroundColor = .clear
    panel.hasShadow = true
    panel.titlebarAppearsTransparent = true
    panel.titleVisibility = .hidden
    panel.isReleasedWhenClosed = false
    panel.minSize = SidecarWindowLayout.minSize
  }

  private func presentPanelAggressively() {
    if !panel.isVisible {
      panel.setIsVisible(true)
    }
    NSApp.setActivationPolicy(.accessory)
    NSApp.activate(ignoringOtherApps: true)
    panel.makeKeyAndOrderFront(nil)
    panel.orderFrontRegardless()
  }
}