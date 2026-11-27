import AppKit
import ApplicationServices
import Foundation

/// Доступы macOS без навязчивых системных диалогов — только тихая проверка и переход в «Настройки».
enum SidecarPermissions {
  private static let axSystemPromptShownKey = "SidecarPermissions.axSystemPromptShown"

  enum Kind: String, CaseIterable, Identifiable, Hashable {
    case accessibility
    case screenRecording
    case automation

    var id: String { rawValue }

    var title: String {
      switch self {
      case .accessibility: return "Универсальный доступ"
      case .screenRecording: return "Запись экрана"
      case .automation: return "Автоматизация"
      }
    }

    var subtitle: String {
      switch self {
      case .accessibility:
        return "Чтобы \(AppBranding.name) видел окно Sourcetree"
      case .screenRecording:
        return "Если координаты окна всё ещё не определяются"
      case .automation:
        return "Разрешите System Events — запасной способ"
      }
    }

    var systemImage: String {
      switch self {
      case .accessibility: return "accessibility"
      case .screenRecording: return "record.circle"
      case .automation: return "gearshape.2"
      }
    }
  }

  static var isAccessibilityGranted: Bool {
    AXIsProcessTrusted()
  }

  /// Системный диалог AX — только по явной кнопке пользователя, не чаще одного раза.
  static func showAccessibilitySystemPromptIfFirstTime() {
    guard !isAccessibilityGranted else { return }
    guard !UserDefaults.standard.bool(forKey: axSystemPromptShownKey) else { return }
    UserDefaults.standard.set(true, forKey: axSystemPromptShownKey)

    let promptKey = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
    let options = [promptKey: true] as CFDictionary
    _ = AXIsProcessTrustedWithOptions(options)
  }

  /// Что нужно для привязки, если Sourcetree запущен, а окно не находится.
  static func missingForStick(detectingFrame: Bool) -> [Kind] {
    guard detectingFrame else { return [] }
    guard SourcetreeWindowTracker.runningSourcetreeApplication() != nil else { return [] }
    if SourcetreeWindowTracker.canStickNow { return [] }

    var missing: [Kind] = []
    if !isAccessibilityGranted {
      missing.append(.accessibility)
      return missing
    }

    if SourcetreeWindowTracker.probeWindowFrameWithoutAutomation() == nil {
      missing.append(.screenRecording)
    }
    if SourcetreeWindowTracker.mainWindowFrame() == nil {
      missing.append(.automation)
    }
    return dedupe(missing)
  }

  static func openSettings(for kind: Kind) {
    let urlString: String
    switch kind {
    case .accessibility:
      urlString = "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
    case .screenRecording:
      urlString = "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture"
    case .automation:
      urlString = "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation"
    }
    guard let url = URL(string: urlString) else { return }
    NSWorkspace.shared.open(url)
  }

  private static func dedupe(_ items: [Kind]) -> [Kind] {
    var seen = Set<Kind>()
    return items.filter { seen.insert($0).inserted }
  }
}