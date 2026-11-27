import AppKit
import SwiftUI

struct BookmarkTreeView: View {
  let items: [BookmarkItem]
  @ObservedObject var store: SidecarStore

  var body: some View {
    ForEach(items) { item in
      BookmarkTreeNode(item: item, store: store)
    }
  }
}

private struct BookmarkTreeNode: View {
  let item: BookmarkItem
  @ObservedObject var store: SidecarStore

  var body: some View {
    if item.isRepository, let path = item.path {
      BookmarkOutlineRow(item: item, store: store)
        .moveDisabled(true)
    } else {
      DisclosureGroup(isExpanded: isExpanded) {
        if !item.children.isEmpty {
          BookmarkTreeView(items: item.children, store: store)
            .padding(.leading, 2)
        }
      } label: {
        BookmarkRowLabel(
          title: item.name,
          systemImage: "folder.fill",
          style: .folder
        )
      }
      .moveDisabled(true)
    }
  }

  private var isExpanded: Binding<Bool> {
    Binding(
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

struct BookmarkOutlineRow: View {
  let item: BookmarkItem
  @ObservedObject var store: SidecarStore
  var interaction: BookmarkRowInteraction = .tree

  var body: some View {
    if item.isRepository, let path = item.path {
      let isFavorite = store.isFavorite(bookmarkID: item.id)
      let rowLabel = BookmarkRowLabel(
        title: item.name,
        systemImage: "arrow.triangle.branch",
        style: .repository
      )
      .frame(maxWidth: .infinity, alignment: .leading)

      Group {
        switch interaction {
        case .tree:
          rowLabel
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay {
              BookmarkFileDragSource(
                path: path,
                isFavorite: isFavorite,
                onToggleFavorite: { store.toggleFavorite(bookmarkID: item.id) },
                onOpenInSourceTree: { store.openInSourceTree($0) },
                onShowInFinder: { store.openInFinder($0) },
                onCopyPath: { NSPasteboard.general.setString($0, forType: .string) }
              )
              .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .help("Двойной клик — Sourcetree. Перетащите — в другое приложение. Правый клик — меню.")

        case .favoritesList:
          rowLabel
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .bookmarkRepositoryContextMenu(
              isFavorite: isFavorite,
              path: path,
              onToggleFavorite: { store.toggleFavorite(bookmarkID: item.id) },
              onShowInFinder: { store.openInFinder($0) },
              onCopyPath: { NSPasteboard.general.setString($0, forType: .string) }
            )
            .highPriorityGesture(
              TapGesture(count: 2).onEnded {
                store.openInSourceTree(path)
              }
            )
            .help("Двойной клик — Sourcetree. Перетащите строку — порядок. Правый клик — меню.")
        }
      }
    }
  }
}

/// Строка в духе Finder / sidebar macOS: текст primary, иконки читаемые на стекле.
struct BookmarkRowLabel: View {
  enum Style { case folder, repository }

  let title: String
  let systemImage: String
  let style: Style

  var body: some View {
    HStack(spacing: 8) {
      icon
      Text(title)
        .font(.system(size: 13))
        .foregroundStyle(.primary)
        .lineLimit(1)
        .truncationMode(.middle)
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