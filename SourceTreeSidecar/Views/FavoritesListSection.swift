import SwiftUI
struct FavoritesListSection: View {
  @ObservedObject var store: SidecarStore
  @ObservedObject private var languageStore = AppLanguageStore.shared

  var body: some View {
    Section {
      ForEach(store.favoriteList) { node in
        FavoriteListNodeView(node: node, store: store)
      }
      .onMove { source, destination in
        withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
          store.moveFavorites(from: source, to: destination)
        }
      }
    } header: {
      HStack(spacing: 6) {
        Text(languageStore.t(.favoritesSection))
          .font(.caption.weight(.semibold))
          .foregroundStyle(.secondary)
        Spacer(minLength: 4)
        Image(systemName: "star")
          .font(.system(size: 11, weight: .medium))
          .foregroundStyle(Color.secondary.opacity(0.72))
          .accessibilityHidden(true)
        BookmarksLayoutPicker(selection: $store.favoritesLayout)
      }
      .textCase(nil)
    }
  }
}

private struct FavoriteListNodeView: View {
  let node: FavoriteListItem
  @ObservedObject var store: SidecarStore

  var body: some View {
    switch node.kind {
    case let .repository(bookmarkID):
      if let item = store.repository(bookmarkID: bookmarkID) {
        favoriteRepositoryRow(item)
      }
    case let .group(title, children):
      DisclosureGroup {
        ForEach(children) { child in
          FavoriteListNodeView(node: child, store: store)
        }
        .onMove { source, destination in
          withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
            store.moveFavorites(inGroup: node.id, from: source, to: destination)
          }
        }
      } label: {
        FavoriteGroupLabel(title: title)
          .bookmarkListRowInteractiveFrame()
          .favoriteDropTarget(targetID: node.id, store: store)
          .overlay {
            FavoriteGroupContextOverlay(store: store, groupID: node.id, groupTitle: title)
              .frame(maxWidth: .infinity, maxHeight: .infinity)
          }
      }
      .bookmarkContextMenuListRowHighlight(bookmarkID: node.id, store: store)
    }
  }

  private func favoriteRepositoryRow(_ item: BookmarkItem) -> some View {
    BookmarkOutlineRow(item: item, store: store, interaction: .favoritesList)
      .bookmarkListRowStyle()
      .draggable(item.id)
      .favoriteDropTarget(targetID: item.id, store: store)
  }
}

private struct FavoriteGroupLabel: View {
  let title: String

  var body: some View {
    HStack(spacing: 8) {
      Image(systemName: "folder.fill")
        .font(.system(size: 15, weight: .medium))
        .symbolRenderingMode(.hierarchical)
        .foregroundStyle(Color.accentColor, Color.accentColor.opacity(0.45))
        .frame(width: 18, alignment: .center)
      Text(title)
        .font(.system(size: 13))
        .foregroundStyle(.primary)
        .lineLimit(1)
      Spacer(minLength: 0)
    }
  }
}

private extension View {
  func favoriteDropTarget(targetID: String, store: SidecarStore) -> some View {
    modifier(FavoriteDropTargetModifier(targetID: targetID, store: store))
  }
}

private struct FavoriteDropTargetModifier: ViewModifier {
  let targetID: String
  @ObservedObject var store: SidecarStore
  @State private var isTargeted = false

  func body(content: Content) -> some View {
    content
      .dropDestination(for: String.self, action: { ids, _ in
        guard let draggedID = ids.first else { return false }
        withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
          store.groupFavorites(draggedRepositoryID: draggedID, onto: targetID)
        }
        return true
      }, isTargeted: { isTargeted = $0 })
      .overlay {
        if isTargeted {
          RoundedRectangle(cornerRadius: 6, style: .continuous)
            .strokeBorder(Color.accentColor.opacity(0.85), lineWidth: 1.5)
            .padding(.horizontal, -4)
            .padding(.vertical, -2)
        }
      }
  }
}