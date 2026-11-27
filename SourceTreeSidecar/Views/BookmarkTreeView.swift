import AppKit
import SwiftUI

struct BookmarkTreeView: View {
  let items: [BookmarkItem]
  @ObservedObject var store: SidecarStore
  var expandAllFolders = false

  var body: some View {
    ForEach(items) { item in
      BookmarkTreeNode(item: item, store: store, expandAllFolders: expandAllFolders)
    }
  }
}

private struct BookmarkTreeNode: View {
  let item: BookmarkItem
  @ObservedObject var store: SidecarStore
  var expandAllFolders = false

  var body: some View {
    if item.isRepository, let path = item.path {
      BookmarkOutlineRow(item: item, store: store)
        .moveDisabled(true)
    } else {
      DisclosureGroup(isExpanded: isExpanded) {
        if !item.children.isEmpty {
          BookmarkTreeView(items: item.children, store: store, expandAllFolders: expandAllFolders)
            .padding(.leading, 2)
        }
      } label: {
        BookmarkFolderRow(item: item, store: store)
      }
      .bookmarkContextMenuListRowHighlight(bookmarkID: item.id, store: store)
      .moveDisabled(true)
    }
  }

  private var isExpanded: Binding<Bool> {
    if expandAllFolders {
      return .constant(true)
    }
    return Binding(
      get: { store.expandedBookmarkIDs.contains(item.id) },
      set: { expanded in
        if expanded {
          store.expandedBookmarkIDs.insert(item.id)
        } else {
          store.expandedBookmarkIDs.remove(item.id)
        }
      }
    )
  }
}

enum BookmarkRowInteraction {
  /// Drag папки в другие приложения + меню через AppKit overlay.
  case tree
  /// Drag reorder в `List` + SwiftUI context menu / onDrag.
  case favoritesList
}

struct BookmarkFolderRow: View {
  let item: BookmarkItem
  @ObservedObject var store: SidecarStore

  var body: some View {
    BookmarkRowLabel(
      title: item.name,
      systemImage: "folder.fill",
      style: .folder,
      tag: store.tag(for: item.id)
    )
    .frame(maxWidth: .infinity, alignment: .leading)
    .overlay {
      BookmarkTagContextOverlay(store: store, bookmarkID: item.id)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
  }
}

struct BookmarkOutlineRow: View {
  let item: BookmarkItem
  @ObservedObject var store: SidecarStore
  @ObservedObject private var languageStore = AppLanguageStore.shared
  var interaction: BookmarkRowInteraction = .tree

  var body: some View {
    if item.isRepository, let path = item.path {
      let isFavorite = store.isFavorite(bookmarkID: item.id)
      let rowLabel = BookmarkRowLabel(
        title: item.name,
        systemImage: "arrow.triangle.branch",
        style: .repository,
        tag: store.tag(for: item.id),
        showsFavoriteStar: store.favoritesLayout == .byTag && isFavorite
      )
      .frame(maxWidth: .infinity, alignment: .leading)

      Group {
        switch interaction {
        case .tree:
          rowLabel
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay {
              BookmarkFileDragSource(
                store: store,
                bookmarkID: item.id,
                path: path,
                isFavorite: isFavorite
              )
              .frame(maxWidth: .infinity, maxHeight: .infinity)
            }

        case .favoritesList:
          rowLabel
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay {
              BookmarkFileDragSource(
                store: store,
                bookmarkID: item.id,
                path: path,
                isFavorite: isFavorite,
                mode: .contextMenuOnly
              )
              .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .highPriorityGesture(
              TapGesture(count: 2).onEnded {
                store.openInSourceTree(path)
              }
            )
        }
      }
      .bookmarkContextMenuListRowHighlight(bookmarkID: item.id, store: store)
    }
  }
}

/// Строка в духе Finder / sidebar macOS: текст primary, иконки читаемые на стекле.
struct BookmarkRowLabel: View {
  enum Style { case folder, repository }

  let title: String
  let systemImage: String
  let style: Style
  var tag: RepositoryTagColor?
  var showsFavoriteStar = false

  var body: some View {
    HStack(spacing: 8) {
      icon
      Text(title)
        .font(.system(size: 13))
        .foregroundStyle(.primary)
        .lineLimit(1)
        .truncationMode(.middle)
      Spacer(minLength: 4)
      if showsFavoriteStar || tag != nil {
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
      }
    }
  }

  @ViewBuilder
  private var icon: some View {
    switch style {
    case .folder:
      Image(systemName: systemImage)
        .font(.system(size: 15, weight: .medium))
        .symbolRenderingMode(.hierarchical)
        .foregroundStyle(Color.accentColor, Color.accentColor.opacity(0.45))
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