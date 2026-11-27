import Foundation

enum StickVerticalAlignment: String, CaseIterable, Identifiable, Hashable {
  case top
  case center
  case bottom

  var id: String { rawValue }

  func localizedTitle(language: AppLanguage) -> String {
    let key: L10n.Key
    switch self {
    case .top: key = .stickAlignmentTop
    case .center: key = .stickAlignmentCenter
    case .bottom: key = .stickAlignmentBottom
    }
    return L10n.string(key, language: language)
  }

  var systemImage: String {
    switch self {
    case .top: return "align.vertical.top"
    case .center: return "align.vertical.center"
    case .bottom: return "align.vertical.bottom"
    }
  }
}