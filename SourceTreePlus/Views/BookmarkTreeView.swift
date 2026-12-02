import AppKit
import SwiftUI

enum RepositoryListGitStatusChrome {
  static let titleBranchGap: CGFloat = 12
  static let branchStatusSpacing: CGFloat = 6
  static let statusItemSpacing: CGFloat = 4
  static let statusClusterMaxWidth: CGFloat = 88
  static let statusClusterMinWidth: CGFloat = 18
  static var statusStripWidth: CGFloat { statusClusterMaxWidth }
}

/// Строка в духе Finder / sidebar macOS: текст primary, иконки читаемые на стекле.
struct BookmarkRowLabel: View {
  enum Style { case folder, repository }

  let title: String
  let systemImage: String
  let style: Style
  var tag: RepositoryTagColor?
  var showsFavoriteStar = false
  var gitSnapshot: RepositoryGitSnapshot?
  var isGitStatusLoading = false
  var absentFromSourceTree = false
  var absentFromSourceTreeNote: String?

  var body: some View {
    switch style {
    case .folder:
      folderRow
    case .repository:
      repositoryRow
    }
  }

  private var folderRow: some View {
    HStack(alignment: .center, spacing: 8) {
      icon
      Text(title)
        .font(.system(size: 13))
        .foregroundStyle(.primary)
        .lineLimit(1)
        .truncationMode(.tail)
      if showsFavoriteStar || tag != nil {
        tagOrFavoriteIcons
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  /// Слева — имя репозитория и ветка (делят доступную ширину); справа — фиксированный блок статусов.
  private var repositoryRow: some View {
    HStack(alignment: .center, spacing: RepositoryListGitStatusChrome.branchStatusSpacing) {
      repositoryTitleBranchContainer
        .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)

      RepositoryListGitStatusContainer(
        isLoading: isGitStatusLoading,
        snapshot: gitSnapshot
      )
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  private var repositoryTitleBranchContainer: some View {
    HStack(alignment: .center, spacing: RepositoryListGitStatusChrome.titleBranchGap) {
      HStack(alignment: .center, spacing: 8) {
        icon
        repositoryTitleCluster
        if showsFavoriteStar || tag != nil {
          tagOrFavoriteIcons
        }
      }
      .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)

      Text(showsBranchLabel ? (gitSnapshot?.branch ?? "") : "")
        .font(.system(size: 10, weight: .medium, design: .monospaced))
        .foregroundStyle(.secondary)
        .lineLimit(1)
        .truncationMode(.tail)
        .multilineTextAlignment(.trailing)
        .layoutPriority(0)
        .frame(minWidth: 0, alignment: .trailing)
    }
  }

  @ViewBuilder
  private var repositoryTitleCluster: some View {
    if absentFromSourceTree, let absentFromSourceTreeNote {
      HStack(spacing: 6) {
        Text(title)
          .font(.system(size: 13))
          .foregroundStyle(.secondary)
          .lineLimit(1)
          .truncationMode(.tail)
        Text(absentFromSourceTreeNote)
          .font(.system(size: 11))
          .foregroundStyle(.tertiary)
          .lineLimit(1)
      }
      .layoutPriority(-1)
      .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
    } else {
      Text(title)
        .font(.system(size: 13))
        .foregroundStyle(.primary)
        .lineLimit(1)
        .truncationMode(.tail)
        .layoutPriority(-1)
        .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
    }
  }

  private var showsBranchLabel: Bool {
    guard let gitSnapshot,
          gitSnapshot.isGitRepository,
          let branch = gitSnapshot.branch,
          !branch.isEmpty
    else { return false }
    return true
  }

  @ViewBuilder
  private var tagOrFavoriteIcons: some View {
    HStack(spacing: 5) {
      if showsFavoriteStar {
        Image(systemName: "star")
          .font(.system(size: 10, weight: .medium))
          .foregroundStyle(.secondary)
          .accessibilityLabel(AppLanguageStore.shared.t(.favoritesSection))
      }
      if let tag {
        RepositoryTagDot(color: tag)
          .accessibilityLabel(tag.localizedName(language: AppLanguageStore.shared.language))
      }
    }
    .fixedSize(horizontal: true, vertical: false)
  }

  @ViewBuilder
  private var icon: some View {
    switch style {
    case .folder:
      Image(systemName: systemImage)
        .font(.system(size: 15, weight: .medium))
        .foregroundStyle(Color.secondary)
        .frame(width: 18, alignment: .center)
    case .repository:
      Image(systemName: systemImage)
        .font(.system(size: 13, weight: .semibold))
        .symbolRenderingMode(.hierarchical)
        .foregroundStyle(Color.accentColor, Color.accentColor.opacity(0.4))
        .frame(width: 18, alignment: .center)
    }
  }
}

/// Отдельный контейнер статусов — фиксированная ширина у правого края строки.
private struct RepositoryListGitStatusContainer: View {
  let isLoading: Bool
  let snapshot: RepositoryGitSnapshot?

  var body: some View {
    RepositoryListGitStatusTrailing(isLoading: isLoading, snapshot: snapshot)
      .frame(width: RepositoryListGitStatusChrome.statusClusterMaxWidth, alignment: .trailing)
      .fixedSize(horizontal: true, vertical: false)
      .layoutPriority(1)
  }
}

/// Компактный git-статус у правой границы строки репозитория.
struct RepositoryListGitStatusTrailing: View {
  let isLoading: Bool
  let snapshot: RepositoryGitSnapshot?
  @ObservedObject private var languageStore = AppLanguageStore.shared

  var body: some View {
    statusColumn
      .frame(minWidth: RepositoryListGitStatusChrome.statusClusterMinWidth, alignment: .trailing)
      .frame(maxHeight: .infinity, alignment: .center)
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(statusDescriptionText)
      .fixedSize(horizontal: true, vertical: false)
  }

  @ViewBuilder
  private var statusColumn: some View {
    if isLoading {
      ProgressView()
        .controlSize(.mini)
    } else if let snapshot, snapshot.isGitRepository {
      statusCluster(for: snapshot)
    }
  }

  private func statusCluster(for snapshot: RepositoryGitSnapshot) -> some View {
    HStack(spacing: RepositoryListGitStatusChrome.statusItemSpacing) {
      if snapshot.hasUncommittedChanges {
        Image(systemName: "circle.fill")
          .font(.system(size: 7))
          .foregroundStyle(.white)
      }
      if snapshot.hasUnpushedCommits {
        syncGlyph(text: "↑\(snapshot.ahead)")
      }
      if snapshot.hasUnpulledCommits {
        syncGlyph(text: "↓\(snapshot.behind)")
      }
      if snapshot.hasStashEntries {
        Image(systemName: "tray.full")
          .font(.system(size: 9, weight: .medium))
          .foregroundStyle(.secondary)
      }
      if snapshot.remoteAvailability == .unavailable {
        RepositoryRemoteUnavailableIcon()
      }
    }
    .frame(maxWidth: RepositoryListGitStatusChrome.statusClusterMaxWidth, alignment: .trailing)
    .fixedSize(horizontal: true, vertical: false)
    .frame(height: 14, alignment: .trailing)
  }

  private func syncGlyph(text: String) -> some View {
    Text(text)
      .font(.system(size: 10, weight: .semibold, design: .monospaced))
      .foregroundStyle(.secondary)
      .lineLimit(1)
      .minimumScaleFactor(0.75)
  }

  private var statusDescriptionText: String {
    let lang = languageStore.language
    if isLoading {
      return L10n.string(.loadingGitStatus, language: lang)
    }
    guard let snapshot, snapshot.isGitRepository else { return "" }
    let summary = RepositoryListGitStatusTooltip.statusSummary(for: snapshot, language: lang)
    guard let branch = snapshot.branch, !branch.isEmpty else { return summary }
    guard !summary.isEmpty else { return branch }
    return "\(branch), \(summary)"
  }
}

enum RepositoryListGitStatusTooltip {
  static func make(isLoading: Bool, snapshot: RepositoryGitSnapshot?, language: AppLanguage) -> String {
    if isLoading {
      return L10n.string(.loadingGitStatus, language: language)
    }
    guard let snapshot, snapshot.isGitRepository else { return "" }
    let summary = statusSummary(for: snapshot, language: language)
    guard let branch = snapshot.branch, !branch.isEmpty else { return summary }
    if summary.isEmpty {
      return L10n.format(.listGitStatusTooltipBranch, language: language, branch)
    }
    return "\(L10n.format(.listGitStatusTooltipBranch, language: language, branch))\n\(summary)"
  }

  static func statusSummary(for snapshot: RepositoryGitSnapshot, language: AppLanguage) -> String {
    var parts: [String] = []
    if snapshot.remoteAvailability == .unavailable {
      parts.append(RepositoryRemoteAvailabilityGlyph.localizedLabel(snapshot.remoteAvailability, language: language))
    }
    if isSyncedClean(snapshot) {
      return parts.joined(separator: ", ")
    }
    if snapshot.hasUncommittedChanges {
      parts.append(L10n.format(.listGitStatusDirty, language: language, snapshot.dirtyFileCount))
    }
    if snapshot.hasUnpushedCommits {
      parts.append(L10n.format(.listGitStatusAhead, language: language, snapshot.ahead))
    }
    if snapshot.hasUnpulledCommits {
      parts.append(L10n.format(.listGitStatusBehind, language: language, snapshot.behind))
    }
    if snapshot.hasStashEntries {
      parts.append(L10n.format(.listGitStatusStash, language: language, snapshot.stashEntryCount))
    }
    return parts.joined(separator: ", ")
  }

  private static func isSyncedClean(_ snapshot: RepositoryGitSnapshot) -> Bool {
    !snapshot.hasUncommittedChanges
      && !snapshot.hasUnpushedCommits
      && !snapshot.hasUnpulledCommits
      && !snapshot.hasStashEntries
  }
}

enum RepositoryRemoteAvailabilityGlyph {
  static func localizedLabel(_ availability: RemoteAvailability, language: AppLanguage) -> String {
    switch availability {
    case .none: return L10n.string(.detailRemoteNone, language: language)
    case .available: return L10n.string(.detailRemoteAvailable, language: language)
    case .unavailable: return L10n.string(.detailRemoteUnavailable, language: language)
    }
  }
}

struct RepositoryRemoteUnavailableIcon: View {
  var body: some View {
    Image(systemName: "bolt.fill")
      .font(.system(size: 9, weight: .semibold))
      .foregroundStyle(Color.orange.opacity(0.95))
      .accessibilityLabel(AppLanguageStore.shared.t(.detailRemoteUnavailable))
  }
}

