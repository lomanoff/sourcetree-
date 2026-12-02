import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct FavoritesListSection: View {
  @ObservedObject var store: SidecarStore
  @ObservedObject private var languageStore = AppLanguageStore.shared

  var body: some View {
    Section {
      ForEach(store.favoriteList) { node in
        FavoriteListNodeView(node: node, store: store)
      }
      .onMove { source, destination in
        withAnimation(BookmarkListDropSpring.reorder) {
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

  @ViewBuilder
  private func favoriteRepositoryRow(_ item: BookmarkItem) -> some View {
    if let path = item.path {
      RepositoryListRow(item: item, store: store)
        .bookmarkListRowStyle()
        .favoriteDropTarget(targetID: item.id, store: store)
        .repositoryExportDragOverlay(store: store, path: path)
    } else {
      RepositoryListRow(item: item, store: store)
        .bookmarkListRowStyle()
    }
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
      .onDrop(
        of: [.plainText, .fileURL],
        delegate: FavoriteGroupDropDelegate(
          targetID: targetID,
          store: store,
          isTargeted: $isTargeted
        )
      )
      .onChange(of: store.favoriteList) { _, _ in
        isTargeted = false
      }
      .onChange(of: store.suppressListInsertionLine) { _, suppressed in
        if suppressed { isTargeted = false }
      }
      .repositoryListClearsDropHighlightOnExportEnd(store: store, isTargeted: $isTargeted)
      .onDisappear { isTargeted = false }
      .overlay {
        BookmarkListDropTargetOverlay(isTargeted: isTargeted)
      }
  }
}

@MainActor
private struct FavoriteGroupDropDelegate: DropDelegate {
  let targetID: String
  @ObservedObject var store: SidecarStore
  @Binding var isTargeted: Bool

  func validateDrop(info: DropInfo) -> Bool {
    RepositoryListDropGuard.acceptsInternalDrop(
      isRepositoryExportDragInProgress: store.isRepositoryExportDragInProgress,
      info: info,
      types: [.plainText, .fileURL]
    )
  }

  func dropEntered(info: DropInfo) {
    guard validateDrop(info: info) else { return }
    isTargeted = true
  }

  func dropUpdated(info: DropInfo) -> DropProposal? {
    guard validateDrop(info: info) else {
      isTargeted = false
      return nil
    }
    isTargeted = true
    return DropProposal(operation: .move)
  }

  func dropExited(info: DropInfo) {
    isTargeted = false
  }

  func dropEnded(info: DropInfo) {
    isTargeted = false
  }

  func performDrop(info: DropInfo) -> Bool {
    isTargeted = false
    store.suppressListInsertionLineBriefly()

    var draggedRepositoryID = Self.readFavoriteRepositoryID(from: info, store: store)
    if draggedRepositoryID == nil, let url = Self.readFileURL(from: info) {
      draggedRepositoryID = store.repositoryBookmarkID(forFileURL: url)
    }
    return performGroupDrop(draggedRepositoryID: draggedRepositoryID)
  }

  private func performGroupDrop(draggedRepositoryID: String?) -> Bool {
    guard let draggedRepositoryID, draggedRepositoryID != targetID else { return false }
    guard store.isFavorite(bookmarkID: draggedRepositoryID) else { return false }
    var succeeded = false
    withAnimation(BookmarkListDropSpring.reorder) {
      if store.favoriteGroup(withID: targetID) != nil {
        store.moveFavoriteRepositoryToGroup(bookmarkID: draggedRepositoryID, groupID: targetID)
        succeeded = true
      } else {
        store.groupFavorites(draggedRepositoryID: draggedRepositoryID, onto: targetID)
        succeeded = true
      }
    }
    return succeeded
  }

  private static func readFavoriteRepositoryID(from info: DropInfo, store: SidecarStore) -> String? {
    let providers = info.itemProviders(for: [.plainText])
    guard let provider = providers.first else { return nil }
    var value: String?
    let group = DispatchGroup()
    group.enter()
    provider.loadItem(forTypeIdentifier: UTType.plainText.identifier, options: nil) { item, _ in
      defer { group.leave() }
      if let string = item as? String {
        value = string
      } else if let data = item as? Data, let string = String(data: data, encoding: .utf8) {
        value = string
      }
    }
    guard group.wait(timeout: .now() + 1) == .success else { return nil }
    guard let value, store.isFavorite(bookmarkID: value) else { return nil }
    return value
  }

  private static func readFileURL(from info: DropInfo) -> URL? {
    let providers = info.itemProviders(for: [.fileURL])
    guard let provider = providers.first else { return nil }
    var url: URL?
    let group = DispatchGroup()
    group.enter()
    _ = provider.loadObject(ofClass: URL.self) { loaded, _ in
      url = loaded
      group.leave()
    }
    guard group.wait(timeout: .now() + 2) == .success else { return nil }
    return url
  }
}