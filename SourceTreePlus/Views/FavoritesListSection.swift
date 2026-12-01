import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// Id репозитория для drag между строками избранного (drop на группу / другой репозиторий).
private struct FavoriteRepositoryBookmarkID: Codable, Transferable, Hashable {
  let raw: String

  static var transferRepresentation: some TransferRepresentation {
    CodableRepresentation(contentType: .plainText)
    ProxyRepresentation(exporting: \.raw)
  }

  init(_ bookmarkID: String) {
    raw = bookmarkID
  }
}

private struct FavoriteRepositoryDragModifier: ViewModifier {
  let bookmarkID: String

  func body(content: Content) -> some View {
    content
      .draggable(FavoriteRepositoryBookmarkID(bookmarkID))
      .onDrag {
        NSItemProvider(object: bookmarkID as NSString)
      }
  }
}

private extension View {
  func favoriteListRepositoryDrag(bookmarkID: String) -> some View {
    modifier(FavoriteRepositoryDragModifier(bookmarkID: bookmarkID))
  }
}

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
      }
      .textCase(nil)
    } footer: {
      if !store.browseRoots.isEmpty, store.favoritesLayout == .manual, !store.isSearchActive {
        favoritesSectionDivider
      }
    }
  }

  private var favoritesSectionDivider: some View {
    Rectangle()
      .fill(
        LinearGradient(
          colors: [Color.secondary.opacity(0.05), Color.secondary.opacity(0.28), Color.secondary.opacity(0.05)],
          startPoint: .leading,
          endPoint: .trailing
        )
      )
      .frame(height: 1)
      .padding(.top, 10)
      .padding(.bottom, 2)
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
      DisclosureGroup(isExpanded: isGroupExpanded) {
        ForEach(children) { child in
          FavoriteListNodeView(node: child, store: store)
        }
        .onMove { source, destination in
          withAnimation(BookmarkListDropSpring.reorder) {
            store.moveFavorites(inGroup: node.id, from: source, to: destination)
          }
        }
        .padding(.leading, 2)
      } label: {
        FavoriteGroupLabel(title: title)
          .bookmarkListRowInteractiveFrame()
          .bookmarkListTapAdjustsRepositorySelection(store: store)
          .overlay {
            FavoriteGroupContextOverlay(store: store, groupID: node.id, groupTitle: title)
              .frame(maxWidth: .infinity, maxHeight: .infinity)
          }
      }
      .contentShape(Rectangle())
      .favoriteDropTarget(targetID: node.id, store: store)
      .bookmarkContextMenuListRowHighlight(bookmarkID: node.id, store: store)
    }
  }

  private var isGroupExpanded: Binding<Bool> {
    Binding(
      get: { store.expandedFavoriteGroupIDs.contains(node.id) },
      set: { expanded in
        if expanded {
          store.expandedFavoriteGroupIDs.insert(node.id)
        } else {
          store.expandedFavoriteGroupIDs.remove(node.id)
        }
      }
    )
  }

  private func favoriteRepositoryRow(_ item: BookmarkItem) -> some View {
    BookmarkOutlineRow(item: item, store: store, interaction: .favoritesList)
      .bookmarkListRowStyle()
      .favoriteListRepositoryDrag(bookmarkID: item.id)
      .favoriteDropTarget(targetID: item.id, store: store)
  }
}

private struct FavoriteGroupLabel: View {
  let title: String

  var body: some View {
    HStack(spacing: 8) {
      Image(systemName: "folder")
        .font(.system(size: 15, weight: .medium))
        .foregroundStyle(Color.secondary)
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
      .dropDestination(for: URL.self, action: { urls, _ in
        performGroupDrop(draggedRepositoryID: urls.first.flatMap { store.repositoryBookmarkID(forFileURL: $0) })
      }, isTargeted: { setTargeted($0) })
      .dropDestination(for: FavoriteRepositoryBookmarkID.self, action: { items, _ in
        performGroupDrop(draggedRepositoryID: items.first?.raw)
      }, isTargeted: { setTargeted($0) })
      .dropDestination(for: String.self, action: { ids, _ in
        guard let draggedID = ids.first, store.isFavorite(bookmarkID: draggedID) else { return false }
        return performGroupDrop(draggedRepositoryID: draggedID)
      }, isTargeted: { setTargeted($0) })
      .onDisappear { isTargeted = false }
      .overlay {
        BookmarkListDropTargetOverlay(isTargeted: isTargeted)
      }
  }

  private func setTargeted(_ targeted: Bool) {
    isTargeted = targeted
  }

  private func performGroupDrop(draggedRepositoryID: String?) -> Bool {
    defer { isTargeted = false }
    guard let draggedRepositoryID, draggedRepositoryID != targetID else { return false }
    guard store.isFavorite(bookmarkID: draggedRepositoryID) else { return false }
    withAnimation(BookmarkListDropSpring.reorder) {
      if store.favoriteGroup(withID: targetID) != nil {
        store.moveFavoriteRepositoryToGroup(bookmarkID: draggedRepositoryID, groupID: targetID)
      } else {
        store.groupFavorites(draggedRepositoryID: draggedRepositoryID, onto: targetID)
      }
    }
    return true
  }
}