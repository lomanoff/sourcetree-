import SwiftUI

struct FavoritesListSection: View {
  @ObservedObject var store: SidecarStore
  @ObservedObject private var languageStore = AppLanguageStore.shared

  var body: some View {
    Group {
      switch store.favoritesLayout {
      case .manual:
        manualSection
      case .byTag:
        tagGroupedSections
      }
    }
  }

  private var manualSection: some View {
    Section {
      ForEach(store.favoriteRepositories) { item in
        favoriteRow(item)
      }
      .onMove { source, destination in
        withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
          store.moveFavorites(from: source, to: destination)
        }
      }
    } header: {
      favoritesHeader(title: languageStore.t(.favoritesSection), showsStar: true)
    }
  }

  @ViewBuilder
  private var tagGroupedSections: some View {
    ForEach(Array(store.favoriteTagSections.enumerated()), id: \.element.id) { index, section in
      Section {
        ForEach(store.repositories(in: section), id: \.id) { item in
          favoriteRow(item)
        }
        .onMove { source, destination in
          withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
            store.moveFavorites(inSectionTag: section.tag, from: source, to: destination)
          }
        }
      } header: {
        BookmarkTagSectionHeader(store: store, tag: section.tag, showsLayoutPicker: index == 0)
      }
    }
  }

  private func favoritesHeader(title: String, showsStar: Bool) -> some View {
    HStack(spacing: 6) {
      Text(title)
        .font(.caption.weight(.semibold))
        .foregroundStyle(.secondary)
      Spacer(minLength: 4)
      if showsStar {
        Image(systemName: "star")
          .font(.system(size: 11, weight: .medium))
          .foregroundStyle(Color.secondary.opacity(0.72))
          .accessibilityHidden(true)
      }
      BookmarksLayoutPicker(selection: $store.favoritesLayout)
    }
    .textCase(nil)
  }

  private func favoriteRow(_ item: BookmarkItem) -> some View {
    BookmarkOutlineRow(item: item, store: store, interaction: .favoritesList)
      .bookmarkListRowStyle()
  }
}