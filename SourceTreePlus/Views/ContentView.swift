import AppKit
import SwiftUI

struct ContentView: View {
  @ObservedObject var store: SidecarStore
  @ObservedObject private var languageStore = AppLanguageStore.shared
  @State private var showsDockingSettings = false

  private var lang: AppLanguage { languageStore.language }

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      header
      glassDivider
      if let error = store.errorMessage {
        errorBanner(error)
      }
      treeList
      glassDivider
      footer
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .frame(
      minWidth: store.detailSelection == nil ? 260 : SidecarWindowLayout.compactWithDetailWidth,
      minHeight: 360
    )
    .background {
      BookmarkListKeyboardMonitor(store: store)
        .frame(width: 0, height: 0)
    }
    .onAppear {
      store.reload()
      store.finishBookmarkLoadForLaunchIfNeeded()
    }
  }

  private var glassDivider: some View {
    Rectangle()
      .fill(
        LinearGradient(
          colors: [Color.white.opacity(0.35), Color.white.opacity(0.05)],
          startPoint: .leading,
          endPoint: .trailing
        )
      )
      .frame(height: 0.5)
      .padding(.horizontal, 12)
  }

  private var header: some View {
    HStack(spacing: 10) {
      Image(systemName: "arrow.triangle.branch")
        .font(.system(size: 15, weight: .semibold))
        .symbolRenderingMode(.hierarchical)
        .foregroundStyle(Color.accentColor)

      VStack(alignment: .leading, spacing: 2) {
        Text(AppBranding.name)
          .font(.system(size: 14, weight: .semibold))
        Text(L10n.format(.repositoryCount, language: lang, store.repositoryCount))
          .font(.caption2)
          .foregroundStyle(.secondary)
      }

      Spacer(minLength: 4)

      if showsBookmarksLayoutPicker {
        BookmarksLayoutPicker(selection: $store.favoritesLayout)
      }

      HStack(spacing: 6) {
        Menu {
          Button(SourceTreeNewMenuCopy.cloneFromURL(lang)) {
            SourcetreeNewMenuActions.cloneFromURL()
          }
          Button(SourceTreeNewMenuCopy.createRemoteRepository(lang)) {
            SourcetreeNewMenuActions.createRemoteRepository()
          }
          Divider()
          Button(SourceTreeNewMenuCopy.addExistingLocalRepository(lang)) {
            SourcetreeNewMenuActions.addExistingLocalRepository(store: store)
          }
          Button(SourceTreeNewMenuCopy.createLocalRepository(lang)) {
            SourcetreeNewMenuActions.createLocalRepository(store: store)
          }
          Button(SourceTreeNewMenuCopy.scanDirectory(lang)) {
            SourcetreeNewMenuActions.scanDirectory()
          }
          Divider()
          Button(SourceTreeNewMenuCopy.newRepositoryGroup(lang)) {
            SourcetreeNewMenuActions.newRepositoryGroup(store: store)
          }
        } label: {
          Image(systemName: "folder.badge.plus")
            .font(.system(size: 13, weight: .medium))
            .frame(width: 28, height: 28)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .buttonStyle(GlassIconButtonStyle())
        .help(languageStore.t(.helpNewMenu))

        Button { showsDockingSettings.toggle() } label: {
          Image(systemName: "gearshape")
            .font(.system(size: 13, weight: .medium))
            .frame(width: 28, height: 28)
        }
        .buttonStyle(GlassIconButtonStyle())
        .help(languageStore.t(.helpDockingSettings))
        .popover(isPresented: $showsDockingSettings, arrowEdge: .top) {
          DockingSettingsPopover(store: store)
        }
      }
    }
    .padding(.horizontal, 14)
    .padding(.top, 12)
    .padding(.bottom, 10)
  }

  private var showsBookmarksLayoutPicker: Bool {
    !store.isLoading && !store.isSearchActive && store.repositoryCount > 0
  }

  private func errorBanner(_ message: String) -> some View {
    HStack(alignment: .top, spacing: 8) {
      Image(systemName: "exclamationmark.triangle.fill")
        .foregroundStyle(.orange)
      Text(message)
        .font(.caption)
        .foregroundStyle(.secondary)
    }
    .padding(.horizontal, 12)
    .padding(.vertical, 10)
    .frame(maxWidth: .infinity, alignment: .leading)
    .sidecarGlassCapsule()
    .padding(.horizontal, 12)
    .padding(.vertical, 6)
  }

  private var treeList: some View {
    HStack(spacing: 0) {
      Group {
        if store.isLoading {
          SidecarLoadingView(title: languageStore.t(.loadingBookmarks))
        } else if store.isSearchActive {
          searchResultsPanel
        } else if store.repositoryCount == 0 {
          ContentUnavailableView(languageStore.t(.noBookmarks), systemImage: "tray")
            .symbolRenderingMode(.hierarchical)
        } else {
          browseTreePanel
        }
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity)

      if store.detailSelection != nil {
        BookmarkDetailPanel(store: store)
          .frame(width: SidecarWindowLayout.detailPanelWidth)
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .padding(.horizontal, 6)
    .animation(.easeInOut(duration: 0.22), value: store.isSearchActive)
    .animation(.easeInOut(duration: 0.22), value: store.searchQuery)
    .animation(.easeInOut(duration: 0.24), value: store.detailSelection != nil)
  }

  private var browseTreePanel: some View {
    List {
      if store.favoritesLayout == .manual {
        if store.showsFavoritesSection {
          FavoritesListSection(store: store)
        }
        if !store.browseRoots.isEmpty {
          Section {
            browseTreeRows
          } header: {
            browseManualHeader
          }
        }
      } else {
        BrowseByTagSection(store: store)
      }
    }
    .listStyle(.sidebar)
    .scrollContentBackground(.hidden)
    .environment(\.controlSize, .regular)
    .background {
      BookmarkListEmptyAreaClickClear(store: store)
        .frame(width: 0, height: 0)
    }
  }

  private var browseTreeRows: some View {
    BookmarksListSection(store: store, roots: store.browseRoots)
  }

  private var browseManualHeader: some View {
    Text(languageStore.t(.bookmarksSection))
      .font(.caption.weight(.semibold))
      .foregroundStyle(.secondary)
      .textCase(nil)
  }

  @ViewBuilder
  private var searchResultsPanel: some View {
    if store.searchResults.isEmpty {
      SearchEmptyResultsView(query: store.searchQuery) {
        store.clearSearch()
      }
    } else {
      List {
        Section {
          BookmarksListSection(
            store: store,
            roots: store.searchResults,
            allowsReorder: false,
            allowsFinderImport: false,
            expandAllFolders: true
          )
        } header: {
          searchResultsSectionHeader
        }
      }
      .listStyle(.sidebar)
      .scrollContentBackground(.hidden)
      .environment(\.controlSize, .regular)
      .background {
        BookmarkListEmptyAreaClickClear(store: store)
          .frame(width: 0, height: 0)
      }
    }
  }

  private var searchResultsSectionHeader: some View {
    HStack(spacing: 8) {
      Image(systemName: "magnifyingglass")
        .font(.caption.weight(.semibold))
        .foregroundStyle(Color.accentColor.opacity(0.9))
      Text(store.searchQuery)
        .font(.caption.weight(.semibold))
        .foregroundStyle(.primary)
        .lineLimit(1)
        .truncationMode(.middle)
      Spacer(minLength: 4)
      Text(L10n.format(.searchMatchCount, language: lang, store.searchMatchCount))
        .font(.caption2)
        .foregroundStyle(.secondary)
    }
    .textCase(nil)
  }

  private var footer: some View {
    VStack(alignment: .leading, spacing: 10) {
      HStack(spacing: 8) {
        Image(systemName: "magnifyingglass")
          .foregroundStyle(.secondary)
          .font(.caption)
        TextField(languageStore.t(.searchPlaceholder), text: $store.searchText)
          .textFieldStyle(.plain)
          .font(.system(size: 13))

        if store.isSearchActive {
          Button {
            store.clearSearch()
          } label: {
            Image(systemName: "xmark.circle.fill")
              .font(.system(size: 14))
              .symbolRenderingMode(.hierarchical)
              .foregroundStyle(.secondary)
          }
          .buttonStyle(.plain)
          .accessibilityLabel(languageStore.t(.searchClearAction))
        }
      }
      .padding(.horizontal, 10)
      .padding(.vertical, 8)
      .sidecarGlassCapsule()

      if let progress = store.gitBatchRefreshProgress, progress.total > 0 {
        gitBatchRefreshProgressBar(progress)
      }
    }
    .padding(.horizontal, 14)
    .padding(.vertical, 12)
  }

  private func gitBatchRefreshProgressBar(_ progress: (completed: Int, total: Int)) -> some View {
    VStack(alignment: .leading, spacing: 4) {
      HStack(spacing: 8) {
        Text(languageStore.t(.loadingGitSnapshots))
          .font(.caption2)
          .foregroundStyle(.secondary)
        Spacer(minLength: 4)
        Text(
          L10n.format(
            .loadingGitSnapshotsProgress,
            language: lang,
            progress.completed,
            progress.total
          )
        )
        .font(.caption2.monospacedDigit())
        .foregroundStyle(.secondary)
      }
      ProgressView(value: Double(progress.completed), total: Double(progress.total))
        .progressViewStyle(.linear)
    }
  }
}

private struct DockingSettingsPopover: View {
  @ObservedObject var store: SidecarStore
  @ObservedObject private var languageStore = AppLanguageStore.shared

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      Text(languageStore.t(.settingsTitle))
        .font(.system(size: 13, weight: .semibold))

      LanguageSettingsSection()
      RefreshBookmarksSection(store: store)
      RefreshGitStatusSection(store: store)
    }
    .padding(14)
    .frame(width: 320)
  }
}

private extension View {
  func glassHeaderIconCircle(isPressed: Bool = false) -> some View {
    foregroundStyle(Color.white.opacity(0.9))
      .background {
        Circle()
          .fill(Color.white.opacity(isPressed ? 0.08 : 0.14))
      }
      .overlay {
        Circle().stroke(Color.white.opacity(0.22), lineWidth: 0.5)
      }
  }
}

private struct GlassIconButtonStyle: ButtonStyle {
  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .glassHeaderIconCircle(isPressed: configuration.isPressed)
      .scaleEffect(configuration.isPressed ? 0.94 : 1)
  }
}


