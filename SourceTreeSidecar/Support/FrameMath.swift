import CoreGraphics

enum FrameMath {
  static func isClose(_ a: CGRect, _ b: CGRect, epsilon: CGFloat) -> Bool {
    abs(a.origin.x - b.origin.x) <= epsilon
      && abs(a.origin.y - b.origin.y) <= epsilon
      && abs(a.width - b.width) <= epsilon
      && abs(a.height - b.height) <= epsilon
  }

  static func lerpOrigin(
    from current: CGRect,
    toward target: CGRect,
    factor: CGFloat,
    size: CGSize
  ) -> CGRect {
    let t = min(1, max(0, factor))
    func mix(_ a: CGFloat, _ b: CGFloat) -> CGFloat { a + (b - a) * t }
    return CGRect(
      x: mix(current.origin.x, target.origin.x),
      y: mix(current.origin.y, target.origin.y),
      width: size.width,
      height: size.height
    )
  }

  static func isOriginClose(_ a: CGRect, _ b: CGRect, epsilon: CGFloat) -> Bool {
    abs(a.origin.x - b.origin.x) <= epsilon && abs(a.origin.y - b.origin.y) <= epsilon
  }

  static func followSmoothing(from current: CGRect, to target: CGRect) -> CGFloat {
    let distance = hypot(abs(target.midX - current.midX), abs(target.midY - current.midY))
    if distance > 280 { return 0.38 }
    if distance > 80 { return 0.28 }
    return 0.2
  }
}