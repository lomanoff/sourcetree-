import SwiftUI

/// Блок привязки в духе «Системные настройки»: строка с иконкой, подпись и switch; положение — иконки.
struct StickDockingSection: View {
  @ObservedObject var store: SidecarStore
  @ObservedObject private var languageStore = AppLanguageStore.shared

  private var lang: AppLanguage { languageStore.language }

  var body: some View {
    VStack(spacing: 0) {
      stickRow

      if store.stickToSourcetree {
        settingsDivider
        alignmentRow
      }

      if store.stickToSourcetree, !store.stickPermissionMissing.isEmpty {
        settingsDivider
        StickPermissionGuideView(missing: store.stickPermissionMissing, language: lang)
          .padding(.horizontal, 8)
          .padding(.vertical, 8)
      }
    }
    .sidecarGlassCapsule()
    .animation(.easeInOut(duration: 0.2), value: store.stickToSourcetree)
  }

  private var stickSubtitle: String {
    if !store.canStickToSourcetree {
      return languageStore.t(.stickSubtitleLaunchSourcetree)
    }
    if store.stickToSourcetree {
      return languageStore.t(.stickSubtitleFollowing)
    }
    return languageStore.t(.stickSubtitleDockBeside)
  }

  private var stickRow: some View {
    HStack(alignment: .center, spacing: 12) {
      SettingsTintedIcon(systemName: "macwindow.on.rectangle", tint: .accentColor)

      VStack(alignment: .leading, spacing: 2) {
        Text(languageStore.t(.stickTitle))
          .font(.system(size: 13, weight: .medium))
        Text(stickSubtitle)
          .font(.system(size: 11))
          .foregroundStyle(.secondary)
          .fixedSize(horizontal: false, vertical: true)
      }

      Spacer(minLength: 8)

      Toggle(languageStore.t(.stickTitle), isOn: $store.stickToSourcetree)
        .toggleStyle(.switch)
        .labelsHidden()
        .disabled(!store.canStickToSourcetree)
        .help(stickHelp)
        .onChange(of: store.stickToSourcetree) { _, enabled in
          if enabled {
            store.refreshStickPermissions(positioningFailed: !SourcetreeWindowTracker.canStickNow)
          } else {
            store.stickPermissionMissing = []
          }
        }
    }
    .padding(.horizontal, 12)
    .padding(.vertical, 11)
    .opacity(store.canStickToSourcetree ? 1 : 0.72)
  }

  private var stickHelp: String {
    store.canStickToSourcetree
      ? languageStore.t(.stickHelpWhenAvailable)
      : languageStore.t(.stickHelpLaunchFirst)
  }

  private var alignmentRow: some View {
    HStack(alignment: .center, spacing: 12) {
      Text(languageStore.t(.stickAlignmentLabel))
        .font(.system(size: 13))
        .foregroundStyle(.primary)

      Spacer(minLength: 8)

      Picker(languageStore.t(.stickAlignmentLabel), selection: $store.stickVerticalAlignment) {
        ForEach(StickVerticalAlignment.allCases) { option in
          Image(systemName: option.systemImage)
            .accessibilityLabel(option.localizedTitle(language: lang))
            .tag(option)
        }
      }
      .pickerStyle(.segmented)
      .labelsHidden()
      .frame(maxWidth: 132)
      .help(languageStore.t(.stickAlignmentHelp))
    }
    .padding(.horizontal, 12)
    .padding(.vertical, 10)
  }

  private var settingsDivider: some View {
    Rectangle()
      .fill(Color.primary.opacity(0.08))
      .frame(height: 0.5)
      .padding(.leading, 12)
  }
}

private struct SettingsTintedIcon: View {
  let systemName: String
  let tint: Color

  var body: some View {
    Image(systemName: systemName)
      .font(.system(size: 14, weight: .semibold))
      .symbolRenderingMode(.hierarchical)
      .foregroundStyle(.white)
      .frame(width: 28, height: 28)
      .background {
        RoundedRectangle(cornerRadius: 7, style: .continuous)
          .fill(
            LinearGradient(
              colors: [tint, tint.opacity(0.72)],
              startPoint: .topLeading,
              endPoint: .bottomTrailing
            )
          )
      }
      .shadow(color: tint.opacity(0.25), radius: 2, y: 1)
  }
}