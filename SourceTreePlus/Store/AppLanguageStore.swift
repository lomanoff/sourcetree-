import Combine
import Foundation

@MainActor
final class AppLanguageStore: ObservableObject {
  static let shared = AppLanguageStore()

  @Published var language: AppLanguage {
    didSet {
      guard oldValue != language else { return }
      HelpersPersistence.Language.save(language)
    }
  }

  private init() {
    language = HelpersPersistence.Language.load()
  }

  func t(_ key: L10n.Key) -> String {
    L10n.string(key, language: language)
  }
}