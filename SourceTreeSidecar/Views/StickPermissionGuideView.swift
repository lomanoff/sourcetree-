import SwiftUI

struct StickPermissionGuideView: View {
  let missing: [SidecarPermissions.Kind]
  let language: AppLanguage

  private func t(_ key: L10n.Key) -> String { L10n.string(key, language: language) }

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      Label(t(.permissionsMacAccessTitle), systemImage: "hand.raised.circle.fill")
        .font(.system(size: 12, weight: .semibold))
        .symbolRenderingMode(.hierarchical)
        .foregroundStyle(.secondary)

      Text(String(format: t(.permissionsMacAccessBody), AppBranding.name))
        .font(.system(size: 11))
        .foregroundStyle(.secondary)
        .fixedSize(horizontal: false, vertical: true)

      VStack(spacing: 8) {
        ForEach(missing) { kind in
          permissionRow(kind)
        }
      }

      Button(t(.permissionsShowSystemPrompt)) {
        SidecarPermissions.showAccessibilitySystemPromptIfFirstTime()
      }
      .buttonStyle(.link)
      .font(.system(size: 11))
      .opacity(missing.contains(.accessibility) ? 1 : 0)
      .frame(height: missing.contains(.accessibility) ? nil : 0)
      .clipped()
    }
    .padding(12)
    .background {
      RoundedRectangle(cornerRadius: 10, style: .continuous)
        .fill(Color.primary.opacity(0.04))
    }
    .overlay {
      RoundedRectangle(cornerRadius: 10, style: .continuous)
        .stroke(Color.primary.opacity(0.07), lineWidth: 0.5)
    }
  }

  private func permissionRow(_ kind: SidecarPermissions.Kind) -> some View {
    HStack(alignment: .center, spacing: 10) {
      Image(systemName: kind.systemImage)
        .font(.system(size: 13, weight: .medium))
        .foregroundStyle(.secondary)
        .frame(width: 22)

      VStack(alignment: .leading, spacing: 2) {
        Text(kind.localizedTitle(language: language))
          .font(.system(size: 12, weight: .medium))
        Text(kind.localizedSubtitle(language: language))
          .font(.system(size: 10))
          .foregroundStyle(.secondary)
      }

      Spacer(minLength: 4)

      Button(t(.permissionsOpenSettings)) {
        SidecarPermissions.openSettings(for: kind)
      }
      .controlSize(.small)
      .buttonStyle(.bordered)
    }
  }
}