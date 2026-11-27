import Foundation

enum StickVerticalAlignment: String, CaseIterable, Identifiable, Hashable {
  case top
  case center
  case bottom

  var id: String { rawValue }

  var title: String {
    switch self {
    case .top: return "Сверху"
    case .center: return "По центру"
    case .bottom: return "Снизу"
    }
  }

  var systemImage: String {
    switch self {
    case .top: return "align.vertical.top"
    case .center: return "align.vertical.center"
    case .bottom: return "align.vertical.bottom"
    }
  }
}