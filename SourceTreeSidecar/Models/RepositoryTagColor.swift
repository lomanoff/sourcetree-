import AppKit
import SwiftUI

/// Одна цветная метка на репозиторий — как цветные теги в Finder.
enum RepositoryTagColor: String, CaseIterable, Identifiable, Codable, Hashable {
  case gray
  case red
  case orange
  case yellow
  case green
  case blue
  case purple

  var id: String { rawValue }

  private var chroma: (red: CGFloat, green: CGFloat, blue: CGFloat) {
    switch self {
    case .gray: (0.56, 0.56, 0.58)
    case .red: (1.0, 0.23, 0.19)
    case .orange: (1.0, 0.58, 0.0)
    case .yellow: (1.0, 0.8, 0.0)
    case .green: (0.2, 0.78, 0.35)
    case .blue: (0.0, 0.48, 1.0)
    case .purple: (0.69, 0.32, 0.87)
    }
  }

  var swiftUIColor: Color {
    let c = chroma
    return Color(red: c.red, green: c.green, blue: c.blue)
  }

  var nsColor: NSColor {
    let c = chroma
    return NSColor(calibratedRed: c.red, green: c.green, blue: c.blue, alpha: 1)
  }

  func localizedName(language: AppLanguage) -> String {
    let key: L10n.Key
    switch self {
    case .gray: key = .tagColorGray
    case .red: key = .tagColorRed
    case .orange: key = .tagColorOrange
    case .yellow: key = .tagColorYellow
    case .green: key = .tagColorGreen
    case .blue: key = .tagColorBlue
    case .purple: key = .tagColorPurple
    }
    return L10n.string(key, language: language)
  }
}