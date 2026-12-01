import SwiftUI

struct RefreshBookmarksSection: View {
  @ObservedObject var store: SidecarStore
  @ObservedObject private var languageStore = AppLanguageStore.shared

  var body: some View {
    Button {
      store.refreshFromSourceTree()
    } label: {
      HStack(alignment: .center, spacing: 12) {
        RefreshBookmarksIcon(isLoading: store.isLoading)

        VStack(alignment: .leading, spacing: 2) {
          Text(languageStore.t(.settingsRefresh))
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(.primary)
          Text(languageStore.t(.settingsRefreshHint))
            .font(.system(size: 11))
            .foregroundStyle(.secondary)
        }

        Spacer(minLength: 8)

        if store.isLoading {
          ProgressView()
            .controlSize(.small)
        }
      }
      .padding(.horizontal, 12)
      .padding(.vertical, 11)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .sidecarGlassCapsule()
    .disabled(store.isLoading)
  }
}

private struct RefreshBookmarksIcon: View {
  let isLoading: Bool

  var body: some View {
    Image(systemName: "arrow.clockwise")
      .font(.system(size: 14, weight: .semibold))
      .symbolRenderingMode(.hierarchical)
      .foregroundStyle(.white)
      .rotationEffect(.degrees(isLoading ? 360 : 0))
      .animation(isLoading ? .linear(duration: 1).repeatForever(autoreverses: false) : .default, value: isLoading)
      .frame(width: 28, height: 28)
      .background {
        RoundedRectangle(cornerRadius: 7, style: .continuous)
          .fill(
            LinearGradient(
              colors: [Color.green, Color.green.opacity(0.72)],
              startPoint: .topLeading,
              endPoint: .bottomTrailing
            )
          )
      }
      .shadow(color: Color.green.opacity(0.25), radius: 2, y: 1)
  }
}

struct RefreshGitStatusSection: View {
  @ObservedObject var store: SidecarStore
  @ObservedObject private var languageStore = AppLanguageStore.shared
  @State private var refreshOnLaunch = HelpersPersistence.GitStatusRefresh.loadOnLaunch()

  private var isBatchRunning: Bool { store.gitBatchRefreshProgress != nil }

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Button {
        store.refreshAllGitStatuses()
      } label: {
        HStack(alignment: .center, spacing: 12) {
          RefreshGitStatusIcon(isLoading: isBatchRunning)

          VStack(alignment: .leading, spacing: 2) {
            Text(languageStore.t(.settingsRefreshGitStatus))
              .font(.system(size: 13, weight: .medium))
              .foregroundStyle(.primary)
            Text(languageStore.t(.settingsRefreshGitStatusHint))
              .font(.system(size: 11))
              .foregroundStyle(.secondary)
          }

          Spacer(minLength: 8)

          if isBatchRunning {
            ProgressView()
              .controlSize(.small)
          }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 11)
        .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .disabled(isBatchRunning || store.repositoryCount == 0)

      Rectangle()
        .fill(Color.primary.opacity(0.08))
        .frame(height: 0.5)
        .padding(.horizontal, 12)

      Toggle(isOn: $refreshOnLaunch) {
        VStack(alignment: .leading, spacing: 2) {
          Text(languageStore.t(.settingsGitStatusOnLaunch))
            .font(.system(size: 12, weight: .medium))
            .multilineTextAlignment(.leading)
          Text(languageStore.t(.settingsGitStatusOnLaunchHint))
            .font(.system(size: 11))
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.leading)
        }
      }
      .toggleStyle(.switch)
      .padding(.horizontal, 12)
      .padding(.vertical, 10)
      .onChange(of: refreshOnLaunch) { _, newValue in
        HelpersPersistence.GitStatusRefresh.saveOnLaunch(newValue)
      }
    }
    .sidecarGlassCapsule()
  }
}

private struct RefreshGitStatusIcon: View {
  let isLoading: Bool

  var body: some View {
    Image(systemName: "arrow.triangle.2.circlepath")
      .font(.system(size: 14, weight: .semibold))
      .symbolRenderingMode(.hierarchical)
      .foregroundStyle(.white)
      .rotationEffect(.degrees(isLoading ? 360 : 0))
      .animation(isLoading ? .linear(duration: 1).repeatForever(autoreverses: false) : .default, value: isLoading)
      .frame(width: 28, height: 28)
      .background {
        RoundedRectangle(cornerRadius: 7, style: .continuous)
          .fill(
            LinearGradient(
              colors: [Color.purple, Color.purple.opacity(0.72)],
              startPoint: .topLeading,
              endPoint: .bottomTrailing
            )
          )
      }
      .shadow(color: Color.purple.opacity(0.25), radius: 2, y: 1)
  }
}