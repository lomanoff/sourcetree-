import SwiftUI

struct GroupDetailStats {
  var repositoryCount = 0
  var nestedGroupCount = 0
  var taggedCount = 0
  var untaggedCount = 0
  var favoriteCount = 0
}

enum FavoriteGroupDetailStats {
  static func build(
    group: FavoriteListItem,
    tagLookup: (String) -> RepositoryTagColor?,
    isFavorite: (String) -> Bool
  ) -> GroupDetailStats {
    var stats = GroupDetailStats()
    guard case let .group(_, children) = group.kind else { return stats }
    for child in children {
      accumulate(child, into: &stats, tagLookup: tagLookup, isFavorite: isFavorite)
    }
    return stats
  }

  private static func accumulate(
    _ item: FavoriteListItem,
    into stats: inout GroupDetailStats,
    tagLookup: (String) -> RepositoryTagColor?,
    isFavorite: (String) -> Bool
  ) {
    switch item.kind {
    case let .repository(bookmarkID):
      stats.repositoryCount += 1
      if tagLookup(bookmarkID) != nil {
        stats.taggedCount += 1
      } else {
        stats.untaggedCount += 1
      }
      if isFavorite(bookmarkID) {
        stats.favoriteCount += 1
      }
    case let .group(_, children):
      stats.nestedGroupCount += 1
      for child in children {
        accumulate(child, into: &stats, tagLookup: tagLookup, isFavorite: isFavorite)
      }
    }
  }
}

enum BookmarkFolderDetailStats {
  static func build(
    folder: BookmarkItem,
    tagLookup: (String) -> RepositoryTagColor?,
    isFavorite: (String) -> Bool
  ) -> GroupDetailStats {
    var stats = GroupDetailStats()
    for child in folder.children {
      accumulate(child, into: &stats, tagLookup: tagLookup, isFavorite: isFavorite)
    }
    return stats
  }

  private static func accumulate(
    _ item: BookmarkItem,
    into stats: inout GroupDetailStats,
    tagLookup: (String) -> RepositoryTagColor?,
    isFavorite: (String) -> Bool
  ) {
    if item.isRepository {
      stats.repositoryCount += 1
      if tagLookup(item.id) != nil {
        stats.taggedCount += 1
      } else {
        stats.untaggedCount += 1
      }
      if isFavorite(item.id) {
        stats.favoriteCount += 1
      }
    } else {
      stats.nestedGroupCount += 1
      for child in item.children {
        accumulate(child, into: &stats, tagLookup: tagLookup, isFavorite: isFavorite)
      }
    }
  }
}

struct BookmarkDetailPanel: View {
  @ObservedObject var store: SidecarStore
  @ObservedObject private var languageStore = AppLanguageStore.shared

  private var lang: AppLanguage { languageStore.language }

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 14) {
        headerRow

        switch store.detailSelection {
        case let .repository(bookmarkID):
          if let item = store.repository(bookmarkID: bookmarkID) {
            repositoryDetail(item, bookmarkID: bookmarkID)
          }
        case let .favoriteGroup(groupID):
          if let group = store.favoriteGroup(withID: groupID) {
            favoriteGroupDetail(group, groupID: groupID)
          }
        case let .bookmarkFolder(bookmarkID):
          if let folder = store.bookmark(bookmarkID: bookmarkID), !folder.isRepository {
            bookmarkFolderDetail(folder, bookmarkID: bookmarkID)
          }
        case nil:
          EmptyView()
        }
      }
      .padding(12)
    }
    .frame(maxHeight: .infinity)
    .background {
      RoundedRectangle(cornerRadius: 12, style: .continuous)
        .fill(Color.primary.opacity(0.04))
    }
    .padding(.leading, 6)
    .padding(.trailing, 8)
    .padding(.vertical, 4)
  }

  private var headerRow: some View {
    HStack {
      Text(languageStore.t(.detailPanelTitle))
        .font(.system(size: 11, weight: .semibold))
        .foregroundStyle(.secondary)
      Spacer()
      Button {
        store.closeDetailPanel()
      } label: {
        Image(systemName: "xmark.circle.fill")
          .font(.system(size: 14))
          .symbolRenderingMode(.hierarchical)
          .foregroundStyle(.secondary)
      }
      .buttonStyle(.plain)
      .accessibilityLabel(languageStore.t(.detailClose))
    }
  }

  private func repositoryDetail(_ item: BookmarkItem, bookmarkID: String) -> some View {
    let path = NSString(string: item.path ?? "").expandingTildeInPath
    let cachedSnapshot = store.gitStatusByBookmarkID[bookmarkID]
    let loadingGit = store.isGitStatusLoading(bookmarkID: bookmarkID)

    return Group {
      hero(
        title: item.name,
        systemImage: "arrow.triangle.branch",
        subtitle: shortenedPath(path)
      )

      if let tag = store.tag(for: bookmarkID) {
        detailCapsule {
          HStack(spacing: 6) {
            RepositoryTagDot(color: tag)
            Text(tag.localizedName(language: lang))
              .font(.caption)
          }
        }
      }

      if loadingGit, cachedSnapshot == nil {
        SidecarLoadingView(title: languageStore.t(.loadingGitStatus), expands: false)
      } else {
        let snapshot = cachedSnapshot ?? RepositoryGitSnapshot()
        if snapshot.isGitRepository {
          ZStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 14) {
              gitStatusSection(snapshot)
              gitActionsSection(bookmarkID: bookmarkID, snapshot: snapshot)
            }
            .opacity(loadingGit ? 0.45 : 1)

            if loadingGit {
              ProgressView()
                .controlSize(.regular)
            }
          }
        } else if cachedSnapshot != nil {
          detailCapsule {
            Label(languageStore.t(.detailNotGitRepo), systemImage: "exclamationmark.triangle")
              .font(.caption)
              .foregroundStyle(.secondary)
          }
        }
      }

      shortcutActions(bookmarkID: bookmarkID, path: item.path ?? path)
    }
  }

  private func favoriteGroupDetail(_ group: FavoriteListItem, groupID: String) -> some View {
    let title: String = {
      if case let .group(name, _) = group.kind { return name }
      return L10n.string(.favoriteGroupDefault, language: lang)
    }()
    let stats = store.favoriteGroupStats(groupID: groupID)
    let repos = store.repositories(inFavoriteGroup: groupID)

    return groupFolderContent(
      title: title,
      stats: stats,
      repos: repos,
      favoriteGroupID: groupID,
      favoriteGroupTitle: title,
      bookmarkFolderID: nil
    )
  }

  private func bookmarkFolderDetail(_ folder: BookmarkItem, bookmarkID: String) -> some View {
    let stats = store.bookmarkFolderStats(bookmarkID: bookmarkID)
    let repos = store.repositories(inBookmarkFolder: bookmarkID)
    return groupFolderContent(
      title: folder.name,
      stats: stats,
      repos: repos,
      favoriteGroupID: nil,
      favoriteGroupTitle: nil,
      bookmarkFolderID: bookmarkID
    )
  }

  @ViewBuilder
  private func groupFolderContent(
    title: String,
    stats: GroupDetailStats,
    repos: [BookmarkItem],
    favoriteGroupID: String?,
    favoriteGroupTitle: String?,
    bookmarkFolderID: String? = nil
  ) -> some View {
    hero(title: title, systemImage: "folder", subtitle: nil)

    detailCapsule {
      VStack(alignment: .leading, spacing: 8) {
        statRow(
          languageStore.t(.detailGroupRepoCount),
          value: "\(stats.repositoryCount)",
          icon: "arrow.triangle.branch"
        )
        if stats.nestedGroupCount > 0 {
          statRow(
            languageStore.t(.detailGroupNestedCount),
            value: "\(stats.nestedGroupCount)",
            icon: "folder"
          )
        }
        statRow(
          languageStore.t(.detailGroupTaggedCount),
          value: "\(stats.taggedCount)",
          icon: "tag"
        )
        statRow(
          languageStore.t(.detailGroupUntaggedCount),
          value: "\(stats.untaggedCount)",
          icon: "minus.circle"
        )
        if stats.favoriteCount > 0 {
          statRow(
            languageStore.t(.detailGroupFavoritesCount),
            value: "\(stats.favoriteCount)",
            icon: "star"
          )
        }
      }
    }

    sectionTitle(languageStore.t(.detailGroupRepositories))
    if repos.isEmpty {
      Text(languageStore.t(.detailGroupEmpty))
        .font(.caption)
        .foregroundStyle(.secondary)
    } else {
      VStack(spacing: 6) {
        ForEach(repos) { repo in
          Button {
            store.selectRepositoryDetail(bookmarkID: repo.id)
          } label: {
            HStack(spacing: 8) {
              Image(systemName: "arrow.triangle.branch")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Color.accentColor)
              Text(repo.name)
                .font(.system(size: 12))
                .lineLimit(1)
              Spacer(minLength: 0)
              if store.isFavorite(bookmarkID: repo.id) {
                Image(systemName: "star.fill")
                  .font(.system(size: 9))
                  .foregroundStyle(.secondary)
              }
              if store.isGitStatusLoading(bookmarkID: repo.id) {
                ProgressView()
                  .controlSize(.mini)
              }
              if let tag = store.tag(for: repo.id) {
                RepositoryTagDot(color: tag)
              }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
          }
          .buttonStyle(DetailCapsuleButtonStyle())
        }
      }
    }

    if let favoriteGroupID, let favoriteGroupTitle {
      sectionTitle(languageStore.t(.detailActionsSection))
      detailActionRow(title: languageStore.t(.favoriteGroupMenuRename), systemImage: "pencil") {
        renameGroup(groupID: favoriteGroupID, currentTitle: favoriteGroupTitle)
      }
      detailActionRow(title: languageStore.t(.favoriteGroupMenuDelete), systemImage: "folder.badge.minus", role: .destructive) {
        store.dissolveFavoriteGroup(groupID: favoriteGroupID)
        store.closeDetailPanel()
      }
    }

    if let bookmarkFolderID {
      sectionTitle(languageStore.t(.detailActionsSection))
      detailActionRow(title: languageStore.t(.bookmarkFolderMenuRename), systemImage: "pencil") {
        renameBookmarkFolder(bookmarkID: bookmarkFolderID, currentTitle: title)
      }
      detailActionRow(title: languageStore.t(.bookmarkFolderMenuDelete), systemImage: "folder.badge.minus", role: .destructive) {
        store.dissolveBookmarkFolder(bookmarkID: bookmarkFolderID)
        store.closeDetailPanel()
      }
    }
  }

  private func hero(title: String, systemImage: String, subtitle: String?) -> some View {
    VStack(alignment: .leading, spacing: 6) {
      HStack(alignment: .top, spacing: 10) {
        Group {
          if systemImage == "folder" {
            Image(systemName: systemImage)
              .font(.system(size: 22, weight: .semibold))
              .foregroundStyle(Color.secondary)
          } else {
            Image(systemName: systemImage)
              .font(.system(size: 22, weight: .semibold))
              .symbolRenderingMode(.hierarchical)
              .foregroundStyle(Color.accentColor, Color.accentColor.opacity(0.45))
          }
        }
        VStack(alignment: .leading, spacing: 3) {
          Text(title)
            .font(.system(size: 15, weight: .semibold))
            .lineLimit(2)
          if let subtitle {
            Text(subtitle)
              .font(.system(size: 10, design: .monospaced))
              .foregroundStyle(.secondary)
              .lineLimit(3)
          }
        }
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(10)
    .sidecarGlassCapsule()
  }

  private func gitStatusSection(_ snapshot: RepositoryGitSnapshot) -> some View {
    detailCapsule {
      VStack(alignment: .leading, spacing: 8) {
        sectionTitle(languageStore.t(.detailGitSection), inset: false)
        if let branch = snapshot.branch {
          statRow(languageStore.t(.detailBranch), value: branch, icon: "point.topleft.down.to.point.bottomright.curvepath")
        }
        remoteAvailabilityRow(snapshot.remoteAvailability)
        statRow(
          languageStore.t(.detailChanges),
          value: snapshot.dirtyFileCount == 0
            ? languageStore.t(.detailChangesClean)
            : L10n.format(.detailChangesCount, language: lang, snapshot.dirtyFileCount),
          icon: "doc.badge.ellipsis"
        )
        if snapshot.hasStashEntries {
          statRow(
            languageStore.t(.detailStash),
            value: L10n.format(.detailChangesCount, language: lang, snapshot.stashEntryCount),
            icon: "tray.full"
          )
        }
        if snapshot.hasUpstream {
          statRow(
            languageStore.t(.detailSyncState),
            value: L10n.format(.detailAheadBehind, language: lang, snapshot.ahead, snapshot.behind),
            icon: "arrow.left.arrow.right"
          )
        }
      }
    }
  }

  private func gitActionsSection(bookmarkID: String, snapshot: RepositoryGitSnapshot) -> some View {
    VStack(alignment: .leading, spacing: 8) {
      sectionTitle(languageStore.t(.detailGitActionsSection))
      LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
        ForEach(RepositoryGitCommand.allCases) { command in
          if command == .push, !snapshot.hasUpstream { EmptyView() }
          else {
            gitQuickButton(bookmarkID: bookmarkID, command: command)
          }
        }
      }
    }
  }

  private func gitQuickButton(bookmarkID: String, command: RepositoryGitCommand) -> some View {
    Button {
      store.runGitCommand(bookmarkID: bookmarkID, command: command)
    } label: {
      Label(languageStore.t(gitTitleKey(command)), systemImage: command.systemImage)
        .font(.system(size: 11, weight: .medium))
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
    }
    .buttonStyle(DetailCapsuleButtonStyle())
  }

  private func shortcutActions(bookmarkID: String, path: String) -> some View {
    VStack(alignment: .leading, spacing: 8) {
      sectionTitle(languageStore.t(.detailActionsSection))
      detailActionRow(title: languageStore.t(.repoMenuOpen), systemImage: "arrow.up.forward.app") {
        store.openInSourceTree(path)
      }
      detailActionRow(title: languageStore.t(.repoMenuOpenInTerminal), systemImage: "terminal") {
        RepositoryActionRunner.openInTerminal(path: path)
      }
      detailActionRow(title: languageStore.t(.repoMenuShowInFinder), systemImage: "folder") {
        store.openInFinder(path)
      }
      let favorite = store.isFavorite(bookmarkID: bookmarkID)
      detailActionRow(
        title: favorite ? languageStore.t(.repoMenuRemoveFavorite) : languageStore.t(.repoMenuAddFavorite),
        systemImage: favorite ? "star.slash" : "star"
      ) {
        store.toggleFavorite(bookmarkID: bookmarkID)
      }
    }
  }

  private func detailActionRow(
    title: String,
    systemImage: String,
    role: ButtonRole? = nil,
    action: @escaping () -> Void
  ) -> some View {
    Button(role: role, action: action) {
      Label(title, systemImage: systemImage)
        .font(.system(size: 12))
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
    }
    .buttonStyle(DetailCapsuleButtonStyle())
  }

  private func remoteAvailabilityRow(_ availability: RemoteAvailability) -> some View {
    HStack(spacing: 8) {
      Image(systemName: "globe")
        .font(.system(size: 11, weight: .medium))
        .foregroundStyle(.secondary)
        .frame(width: 16)
      Text(languageStore.t(.detailRemote))
        .font(.caption)
        .foregroundStyle(.secondary)
      Spacer(minLength: 4)
      HStack(spacing: 6) {
        if availability == .unavailable {
          Image(systemName: "bolt.fill")
            .font(.system(size: 10, weight: .semibold))
            .foregroundStyle(Color.orange.opacity(0.95))
        }
        Text(remoteAvailabilityLabel(availability))
          .font(.caption.weight(.medium))
          .foregroundStyle(.primary)
      }
    }
  }

  private func remoteAvailabilityLabel(_ availability: RemoteAvailability) -> String {
    switch availability {
    case .none: return languageStore.t(.detailRemoteNone)
    case .available: return languageStore.t(.detailRemoteAvailable)
    case .unavailable: return languageStore.t(.detailRemoteUnavailable)
    }
  }

  private func statRow(_ label: String, value: String, icon: String) -> some View {
    HStack(spacing: 8) {
      Image(systemName: icon)
        .font(.system(size: 11, weight: .medium))
        .foregroundStyle(.secondary)
        .frame(width: 16)
      Text(label)
        .font(.caption)
        .foregroundStyle(.secondary)
      Spacer(minLength: 4)
      Text(value)
        .font(.caption.weight(.medium))
        .lineLimit(1)
        .truncationMode(.middle)
    }
  }

  private func sectionTitle(_ text: String, inset: Bool = true) -> some View {
    Text(text)
      .font(.caption.weight(.semibold))
      .foregroundStyle(.secondary)
      .padding(.top, inset ? 2 : 0)
  }

  private func detailCapsule<Content: View>(@ViewBuilder content: () -> Content) -> some View {
    content()
      .frame(maxWidth: .infinity, alignment: .leading)
      .padding(10)
      .sidecarGlassCapsule()
  }

  private func shortenedPath(_ path: String) -> String {
    let home = FileManager.default.homeDirectoryForCurrentUser.path
    if path.hasPrefix(home) {
      return "~" + path.dropFirst(home.count)
    }
    return path
  }

  private func gitTitleKey(_ command: RepositoryGitCommand) -> L10n.Key {
    switch command {
    case .pull: return .detailActionPull
    case .fetch: return .detailActionFetch
    case .push: return .detailActionPush
    case .commit: return .detailActionCommit
    }
  }

  private func renameGroup(groupID: String, currentTitle: String) {
    guard
      let title = MacTextInputAlert.prompt(
        title: L10n.string(.favoriteGroupRenamePromptTitle, language: lang),
        message: "",
        defaultText: currentTitle,
        okTitle: L10n.string(.favoriteGroupRenameConfirm, language: lang),
        cancelTitle: L10n.string(.favoriteGroupRenameCancel, language: lang)
      )
    else { return }
    store.renameFavoriteGroup(groupID: groupID, title: title)
  }

  private func renameBookmarkFolder(bookmarkID: String, currentTitle: String) {
    guard
      let title = MacTextInputAlert.prompt(
        title: L10n.string(.bookmarkFolderRenamePromptTitle, language: lang),
        message: "",
        defaultText: currentTitle,
        okTitle: L10n.string(.favoriteGroupRenameConfirm, language: lang),
        cancelTitle: L10n.string(.favoriteGroupRenameCancel, language: lang)
      )
    else { return }
    store.renameBookmarkFolder(bookmarkID: bookmarkID, title: title)
  }
}

private struct DetailCapsuleButtonStyle: ButtonStyle {
  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .background {
        RoundedRectangle(cornerRadius: 8, style: .continuous)
          .fill(Color.primary.opacity(configuration.isPressed ? 0.10 : 0.06))
      }
      .overlay {
        RoundedRectangle(cornerRadius: 8, style: .continuous)
          .stroke(Color.white.opacity(0.12), lineWidth: 0.5)
      }
      .scaleEffect(configuration.isPressed ? 0.98 : 1)
  }
}
