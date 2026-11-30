import SwiftUI

struct LanguageSettingsSection: View {
  @ObservedObject private var languageStore = AppLanguageStore.shared

  var body: some View {
    HStack(alignment: .center, spacing: 12) {
    LanguageSettingsIcon()

    VStack(alignment: .leading, spacing: 2) {
      Text(languageStore.t(.settingsLanguage))
        .font(.system(size: 13, weight: .medium))
      Text(languageStore.t(.settingsLanguageHint))
        .font(.system(size: 11))
        .foregroundStyle(.secondary)
    }

    Spacer(minLength: 8)

    Picker("", selection: $languageStore.language) {
      ForEach(AppLanguage.allCases) { option in
        Text(option.displayName).tag(option)
      }
    }
    .pickerStyle(.menu)
    .labelsHidden()
    .frame(maxWidth: 120)
  }
    .padding(.horizontal, 12)
    .padding(.vertical, 11)
    .sidecarGlassCapsule()
  }
}

private struct LanguageSettingsIcon: View {
  var body: some View {
    Image(systemName: "globe")
      .font(.system(size: 14, weight: .semibold))
      .symbolRenderingMode(.hierarchical)
      .foregroundStyle(.white)
      .frame(width: 28, height: 28)
      .background {
        RoundedRectangle(cornerRadius: 7, style: .continuous)
          .fill(
            LinearGradient(
              colors: [Color.blue, Color.blue.opacity(0.72)],
              startPoint: .topLeading,
              endPoint: .bottomTrailing
            )
          )
      }
      .shadow(color: Color.blue.opacity(0.25), radius: 2, y: 1)
  }
}