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
  private var isProgrammaticResize = false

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
    applyStickMovability()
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

  func setDetailLayoutActive(_ active: Bool) {
    guard !isExpandedLayout else { return }
    let minWidth = active
      ? SidecarWindowLayout.compactWithDetailWidth
      : SidecarWindowLayout.minSize.width
    panel.minSize = NSSize(width: minWidth, height: SidecarWindowLayout.minSize.height)
    if active, panel.frame.width < minWidth {
      isProgrammaticResize = true
      var frame = panel.frame
      frame.size.width = minWidth
      setPanelFrame(frame)
      isProgrammaticResize = false
      compactFrame = panel.frame
    }
    refreshChromeForCurrentSize()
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
    guard !isProgrammaticResize, !isExpandedLayout else { return }
    compactFrame = panel.frame
    HelpersPersistence.Window.save(panel.frame)
  }

  func windowDidMove(_ notification: Notification) {
    guard !isProgrammaticResize, !isExpandedLayout, !stickToSourcetree else { return }
    compactFrame = panel.frame
    HelpersPersistence.Window.save(panel.frame)
  }

  private func configurePanel() {
    panel.title = AppBranding.name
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

    let sizedTarget = framePreservingUserSize(target)
    stickMotionTarget = sizedTarget
    SourcetreeWindowTracker.markStickApplied(sourcetree: snap.sourcetreeFrame, sidecar: sizedTarget)

    if animateAlignment {
      animateStickFrame(to: sizedTarget, duration: 0.34)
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
    let size = panel.frame.size
    if FrameMath.isOriginClose(current, target, epsilon: stickSnapEpsilon) {
      if !FrameMath.isOriginClose(current, target, epsilon: 0.05) {
        setPanelFrame(target, preserveUserSize: true)
      }
      return
    }

    let next = FrameMath.lerpOrigin(
      from: current,
      toward: target,
      factor: FrameMath.followSmoothing(from: current, to: target),
      size: size
    )
    setPanelFrame(next, preserveUserSize: true)
  }

  private func framePreservingUserSize(_ frame: CGRect) -> CGRect {
    CGRect(origin: frame.origin, size: panel.frame.size)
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

  private func setPanelFrame(_ frame: CGRect, preserveUserSize: Bool = false) {
    var applied = frame
    if preserveUserSize {
      applied = framePreservingUserSize(frame)
    }
    guard !FrameMath.isClose(panel.frame, applied, epsilon: 0.05) else { return }
    isProgrammaticResize = true
    panel.setFrame(applied, display: true)
    isProgrammaticResize = false
    if !preserveUserSize { compactFrame = applied }
  }

  private func animateStickFrame(to frame: CGRect, duration: TimeInterval) {
    let applied = framePreservingUserSize(frame)
    isStickMotionAnimating = true
    isProgrammaticResize = true
    NSAnimationContext.runAnimationGroup { context in
      context.duration = duration
      context.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
      context.allowsImplicitAnimation = true
      panel.animator().setFrame(applied, display: true)
    } completionHandler: { [weak self] in
      Task { @MainActor in
        guard let self else { return }
        self.isStickMotionAnimating = false
        self.isProgrammaticResize = false
        self.stickMotionTarget = applied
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