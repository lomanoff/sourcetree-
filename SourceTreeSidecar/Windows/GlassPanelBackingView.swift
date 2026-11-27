import AppKit

final class GlassPanelBackingView: NSVisualEffectView {
  var usesRoundedShell: Bool = true {
    didSet { applyCornerStyle() }
  }

  override init(frame frameRect: NSRect) {
    super.init(frame: frameRect)
    material = .popover
    blendingMode = .withinWindow
    state = .active
    wantsLayer = true
    applyCornerStyle()
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  override func layout() {
    super.layout()
    applyCornerStyle()
  }

  private func applyCornerStyle() {
    if usesRoundedShell {
      layer?.cornerRadius = SidecarGlass.cornerRadius
      layer?.cornerCurve = .continuous
      layer?.masksToBounds = true
    } else {
      layer?.cornerRadius = 0
      layer?.masksToBounds = false
    }
  }
}