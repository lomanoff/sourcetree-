import SwiftUI

enum BookmarkListChrome {
  static let rowInsets = EdgeInsets(top: 3, leading: 4, bottom: 3, trailing: 6)
}

extension View {
  func bookmarkListRowStyle() -> some View {
    listRowInsets(BookmarkListChrome.rowInsets)
      .listRowSeparator(.hidden)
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

  var body: some View {
    Group {
      if store.contextMenuBookmarkID == bookmarkID {
        RoundedRectangle(cornerRadius: 7, style: .continuous)
          .fill(Color(nsColor: .selectedContentBackgroundColor).opacity(0.65))
          .padding(.horizontal, -6)
          .padding(.vertical, 2)
      } else {
        Color.clear
      }
    }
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