import AppKit
import QuartzCore
import SwiftUI

@MainActor
final class FloatingPanelController: NSObject, SidecarPanelLayoutHandling, NSWindowDelegate {
  private let panel: SidecarPanel
  private let backingView: GlassPanelBackingView
  private let hostingView: NSHostingView<SidecarRootView>
  private var stickToSourcetree: Bool
  private var stickVerticalAlignment: StickVerticalAlignment
  private var trackingTimer: Timer?

  private var compactFrame: NSRect?
  private var isExpandedLayout = false
  private var autoPositioningEnabled = true
  private let statusBarButtonProvider: () -> NSStatusBarButton?
  private var forceNextSnap = false
  private var stickResolveFailures = 0
  private var stickMotionTarget: CGRect?
  private var isStickMotionAnimating = false

  private let stickMotionInterval: TimeInterval = 1.0 / 60.0
  private let stickResolveInterval: TimeInterval = 1.0 / 15.0
  private let stickSnapEpsilon: CGFloat = 0.6
  private var lastStickResolveTime: Date = .distantPast

  var onExpandedLayoutChange: ((Bool) -> Void)?

  var rootStore: SidecarStore {
    didSet { hostingView.rootView = SidecarRootView(store: rootStore) }
  }

  init(store: SidecarStore, statusBarButton: @escaping () -> NSStatusBarButton?) {
    self.rootStore = store
    self.stickToSourcetree = store.stickToSourcetree
    self.stickVerticalAlignment = store.stickVerticalAlignment
    self.statusBarButtonProvider = statusBarButton

    let initialSize = SidecarWindowLayout.compactDefault
    let initialFrame = WindowPlacement.centeredFrame(size: initialSize)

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
    applyStickMovability()
    WindowPlacement.ensureOnScreen(panel)
    presentPanelAggressively()
  }

  func show() {
    WindowPlacement.ensureOnScreen(panel)
    presentPanelAggressively()
  }

  func toggleStick(_ enabled: Bool) {
    stickToSourcetree = enabled
    applyStickMovability()
    if enabled {
      if isExpandedLayout { exitExpandedLayout() }
      beginStickSession(animateIn: true)
    } else {
      stickResolveFailures = 0
      SourcetreeWindowTracker.resetStickCache()
      stopTracking()
    }
  }

  func setStickVerticalAlignment(_ alignment: StickVerticalAlignment) {
    stickVerticalAlignment = alignment
    guard stickToSourcetree, !isExpandedLayout else { return }
    forceNextSnap = true
    updateStickTarget(animateAlignment: true)
  }

  func snapToSourcetree() {
    isExpandedLayout = false
    rootStore.stickToSourcetree = true
    stickToSourcetree = true
    applyStickMovability()
    beginStickSession(animateIn: true)
    WindowPlacement.ensureOnScreen(panel)
    presentPanelAggressively()
  }

  func toggleExpandedLayout() {
    if isExpandedLayout {
      exitExpandedLayout()
      if stickToSourcetree { startTrackingIfNeeded() }
    } else {
      compactFrame = panel.frame
      isExpandedLayout = true
      detachFromSourcetree()

      let screen = panel.screen ?? NSScreen.main ?? NSScreen.screens.first!
      let size = SidecarWindowLayout.expandedSize(on: screen)
      let button = statusBarButtonProvider()
      setPanelFrame(WindowPlacement.expandedBelowStatusBarIcon(button: button, size: size))
    }
    applyStickMovability()
    refreshChromeForCurrentSize()
    onExpandedLayoutChange?(isExpandedLayout)
  }

  private func beginStickSession(animateIn: Bool) {
    autoPositioningEnabled = true
    stickResolveFailures = 0
    forceNextSnap = true
    updateStickTarget(animateAlignment: false)
    if animateIn, let target = stickMotionTarget {
      animateStickFrame(to: target, duration: 0.38)
    }
    compactFrame = panel.frame
    refreshChromeForCurrentSize()
    startTrackingIfNeeded()
  }

  private func exitExpandedLayout() {
    guard isExpandedLayout else { return }
    isExpandedLayout = false
    autoPositioningEnabled = stickToSourcetree

    if let compactFrame {
      setPanelFrame(compactFrame)
    } else {
      let size = SidecarWindowLayout.compactDefault
      setPanelFrame(WindowPlacement.centeredFrame(size: size, on: panel.screen))
    }

    applyStickMovability()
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
  }

  private func configurePanel() {
    panel.title = "SourceTree Sidecar"
    panel.level = .normal
    panel.hidesOnDeactivate = false
    panel.collectionBehavior = [.canJoinAllSpaces]
    panel.isMovableByWindowBackground = true
    panel.isOpaque = false
    panel.backgroundColor = .clear
    panel.hasShadow = true
    panel.titlebarAppearsTransparent = true
    panel.titleVisibility = .hidden
    panel.isReleasedWhenClosed = false
    panel.minSize = NSSize(width: 260, height: 360)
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

  private func updateStickTarget(animateAlignment: Bool) {
    guard autoPositioningEnabled, stickToSourcetree, !isExpandedLayout else { return }

    guard let snap = SourcetreeWindowTracker.resolveStickSnapshot() else {
      stickResolveFailures += 1
      if stickResolveFailures == 1 {
        rootStore.refreshStickPermissions(positioningFailed: true)
      }
      if stickResolveFailures >= 8 { handleStickLost() }
      return
    }

    stickResolveFailures = 0
    rootStore.refreshStickPermissions(positioningFailed: false)

    let target = SourcetreeWindowTracker.sidecarFrame(
      panelSize: panel.frame.size,
      beside: snap.sourcetreeFrame,
      verticalAlignment: stickVerticalAlignment
    )

    let force = forceNextSnap
    forceNextSnap = false

    guard SourcetreeWindowTracker.shouldUpdateStickTarget(
      sourcetreeFrame: snap.sourcetreeFrame,
      targetSidecarFrame: target,
      force: force
    ) else { return }

    stickMotionTarget = target
    SourcetreeWindowTracker.markStickApplied(sourcetree: snap.sourcetreeFrame, sidecar: target)

    if animateAlignment {
      animateStickFrame(to: target, duration: 0.34)
    }
  }

  private func tickStickMotion() {
    guard autoPositioningEnabled, stickToSourcetree, !isExpandedLayout, !isStickMotionAnimating else { return }

    let now = Date()
    if stickMotionTarget == nil || now.timeIntervalSince(lastStickResolveTime) >= stickResolveInterval {
      updateStickTarget(animateAlignment: false)
      lastStickResolveTime = now
    }

    guard let target = stickMotionTarget else { return }
    let current = panel.frame

    if FrameMath.isClose(current, target, epsilon: stickSnapEpsilon) {
      if !FrameMath.isClose(current, target, epsilon: 0.05) {
        setPanelFrame(target)
      }
      return
    }

    let next = FrameMath.lerp(current, toward: target, factor: FrameMath.followSmoothing(from: current, to: target))
    setPanelFrame(next)
  }

  private func handleStickLost() {
    stickResolveFailures = 0
    SourcetreeWindowTracker.resetStickCache()
    guard stickToSourcetree || rootStore.stickToSourcetree else { return }
    stickToSourcetree = false
    rootStore.stickToSourcetree = false
    autoPositioningEnabled = false
    stopTracking()
    applyStickMovability()
  }

  private func setPanelFrame(_ frame: CGRect) {
    guard !FrameMath.isClose(panel.frame, frame, epsilon: 0.05) else { return }
    panel.setFrame(frame, display: true)
    compactFrame = frame
  }

  private func animateStickFrame(to frame: CGRect, duration: TimeInterval) {
    isStickMotionAnimating = true
    NSAnimationContext.runAnimationGroup { context in
      context.duration = duration
      context.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
      context.allowsImplicitAnimation = true
      panel.animator().setFrame(frame, display: true)
    } completionHandler: { [weak self] in
      Task { @MainActor in
        guard let self else { return }
        self.isStickMotionAnimating = false
        self.compactFrame = frame
        self.stickMotionTarget = frame
      }
    }
  }

  private func startTrackingIfNeeded() {
    guard stickToSourcetree, !isExpandedLayout, autoPositioningEnabled, trackingTimer == nil else { return }
    let timer = Timer.scheduledTimer(withTimeInterval: stickMotionInterval, repeats: true) { [weak self] _ in
      Task { @MainActor in self?.tickStickMotion() }
    }
    RunLoop.main.add(timer, forMode: .common)
    trackingTimer = timer
  }

  private func stopTracking() {
    trackingTimer?.invalidate()
    trackingTimer = nil
    stickMotionTarget = nil
    isStickMotionAnimating = false
    lastStickResolveTime = .distantPast
  }

  private func detachFromSourcetree() {
    stickResolveFailures = 0
    SourcetreeWindowTracker.resetStickCache()
    stickToSourcetree = false
    rootStore.stickToSourcetree = false
    autoPositioningEnabled = false
    applyStickMovability()
    stopTracking()
  }

  private func applyStickMovability() {
    let locked = stickToSourcetree && !isExpandedLayout
    panel.isMovable = !locked
    panel.isMovableByWindowBackground = !locked
  }
}