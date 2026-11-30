import SwiftUI

enum BookmarkListChrome {
  static let rowInsets = EdgeInsets(top: 3, leading: 4, bottom: 3, trailing: 6)
  static let rowMinHeight: CGFloat = 28
}

extension View {
  func bookmarkListRowStyle() -> some View {
    listRowInsets(BookmarkListChrome.rowInsets)
      .listRowSeparator(.hidden)
  }

  /// Кликабельная область на всю ширину и высоту строки списка.
  func bookmarkListRowInteractiveFrame(alignment: Alignment = .leading) -> some View {
    frame(maxWidth: .infinity, minHeight: BookmarkListChrome.rowMinHeight, alignment: alignment)
      .contentShape(Rectangle())
  }

  func bookmarkContextMenuListRowHighlight(bookmarkID: String, store: SidecarStore) -> some View {
    listRowBackground(
      BookmarkContextMenuRowListBackground(bookmarkID: bookmarkID, store: store)
    )
  }
}

private struct BookmarkContextMenuRowListBackground: View {
  let bookmarkID: String
  @ObservedObject var store: SidecarStore

  private var isDetailSelected: Bool {
    store.detailHighlightRowID == bookmarkID
  }

  private var isContextMenuSelected: Bool {
    store.contextMenuBookmarkID == bookmarkID
  }

  private var isHovered: Bool {
    store.hoveredListRowID == bookmarkID
  }

  var body: some View {
    Group {
      if isDetailSelected {
        selectionBackground(fill: Color.accentColor.opacity(0.22), stroke: Color.accentColor.opacity(0.42))
      } else if isContextMenuSelected {
        selectionBackground(
          fill: Color(nsColor: .selectedContentBackgroundColor).opacity(0.65),
          stroke: Color.clear
        )
      } else if isHovered {
        selectionBackground(
          fill: Color.primary.opacity(0.07),
          stroke: Color.primary.opacity(0.1)
        )
      } else {
        Color.clear
      }
    }
    .animation(.easeOut(duration: 0.12), value: isHovered)
  }

  private func selectionBackground(fill: Color, stroke: Color) -> some View {
    RoundedRectangle(cornerRadius: 7, style: .continuous)
      .fill(fill)
      .overlay {
        RoundedRectangle(cornerRadius: 7, style: .continuous)
          .stroke(stroke, lineWidth: stroke == .clear ? 0 : 0.5)
      }
      .padding(.horizontal, -8)
      .padding(.vertical, 1)
  }
}

struct BookmarksLayoutPicker: View {
  @Binding var selection: FavoritesLayoutMode
  @ObservedObject private var languageStore = AppLanguageStore.shared

  var body: some View {
    Picker("", selection: $selection) {
      Image(systemName: "list.number")
        .tag(FavoritesLayoutMode.manual)
        .accessibilityLabel(languageStore.t(.favoritesLayoutManual))
      Image(systemName: "tag.fill")
        .tag(FavoritesLayoutMode.byTag)
        .accessibilityLabel(languageStore.t(.favoritesLayoutByTag))
    }
    .pickerStyle(.segmented)
    .labelsHidden()
    .frame(width: 72)
    .controlSize(.mini)
  }
}

struct BookmarkTagSectionHeader: View {
  @ObservedObject var store: SidecarStore
  let tag: RepositoryTagColor?
  var showsLayoutPicker = false
  @ObservedObject private var languageStore = AppLanguageStore.shared

  var body: some View {
    HStack(spacing: 6) {
      if let tag {
        RepositoryTagDot(color: tag)
        Text(tag.localizedName(language: languageStore.language))
      } else {
        Image(systemName: "minus.circle")
          .font(.system(size: 10, weight: .semibold))
        Text(languageStore.t(.tagSectionUntagged))
      }
      Spacer(minLength: 4)
      if showsLayoutPicker {
        BookmarksLayoutPicker(selection: $store.favoritesLayout)
      }
    }
    .font(.caption.weight(.semibold))
    .foregroundStyle(.secondary)
    .textCase(nil)
  }
}