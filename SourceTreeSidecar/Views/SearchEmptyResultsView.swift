import SwiftUI

struct SearchEmptyResultsView: View {
  let query: String
  var onClear: () -> Void

  @ObservedObject private var languageStore = AppLanguageStore.shared

  private var lang: AppLanguage { languageStore.language }

  var body: some View {
    VStack(spacing: 18) {
      Spacer(minLength: 12)

      ZStack {
        Circle()
          .fill(
            RadialGradient(
              colors: [Color.accentColor.opacity(0.18), Color.clear],
              center: .center,
              startRadius: 4,
              endRadius: 52
            )
          )
          .frame(width: 100, height: 100)

        Image(systemName: "doc.text.magnifyingglass")
          .font(.system(size: 38, weight: .light))
          .symbolRenderingMode(.hierarchical)
          .foregroundStyle(Color.accentColor, Color.secondary.opacity(0.55))
      }

      VStack(spacing: 8) {
        Text(languageStore.t(.searchNoResultsTitle))
          .font(.system(size: 15, weight: .semibold))
        Text(L10n.format(.searchNoResultsSubtitle, language: lang, query))
          .font(.system(size: 12))
          .foregroundStyle(.secondary)
          .multilineTextAlignment(.center)
          .fixedSize(horizontal: false, vertical: true)
      }
      .padding(.horizontal, 20)

      Button(languageStore.t(.searchClearAction)) {
        onClear()
      }
      .controlSize(.regular)
      .buttonStyle(.bordered)

      Spacer(minLength: 12)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .padding(.horizontal, 16)
  }
}