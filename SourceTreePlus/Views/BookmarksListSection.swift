import SwiftUI

/// Обычное дерево закладок — структура и `onMove` как в `FavoritesListSection`.
struct BookmarksListSection: View {
  @ObservedObject var store: SidecarStore
  let roots: [BookmarkItem]
  var parentFolderID: String?
  var allowsReorder = true
  var allowsFinderImport = true
  var expandAllFolders = false

  var body: some View {
    ForEach(roots, id: \.rowInstanceID) { item in
      BookmarkBrowseNodeView(
        item: item,
        store: store,
        allowsReorder: allowsReorder,
        allowsFinderImport: allowsFinderImport,
        expandAllFolders: expandAllFolders
      )
    }
    .onMove { source, destination in
      guard allowsReorder else { return }
      withAnimation(BookmarkListDropSpring.reorder) {
        store.moveDisplayedBookmarks(
          parentFolderID: parentFolderID,
          displayed: roots,
          from: source,
          to: destination
        )
      }
    }
  }
}

private struct BookmarkBrowseNodeView: View {
  let item: BookmarkItem
  @ObservedObject var store: SidecarStore
  var allowsReorder = true
  var allowsFinderImport = true
  var expandAllFolders = false

  var body: some View {
    if item.isRepository, let path = item.path {
      bookmarkRepositoryRow(item, path: path)
    } else {
      DisclosureGroup(isExpanded: folderExpanded) {
        if !item.children.isEmpty {
          BookmarksListSection(
            store: store,
            roots: item.children,
            parentFolderID: item.id,
            allowsReorder: allowsReorder,
            allowsFinderImport: allowsFinderImport,
            expandAllFolders: expandAllFolders
          )
          .padding(.leading, 2)
        }
      } label: {
        BookmarkBrowseFolderLabel(item: item, store: store)
          .modifier(BookmarkBrowseFinderDropModifier(
            enabled: allowsFinderImport,
            bookmarkID: item.id,
            store: store
          ))
      }
      .contentShape(Rectangle())
      .bookmarkFolderDropTarget(folderID: item.id, store: store)
      .bookmarkContextMenuListRowHighlight(bookmarkID: item.id, store: store)
    }
  }

  private var folderExpanded: Binding<Bool> {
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

  private func bookmarkRepositoryRow(_ item: BookmarkItem, path: String) -> some View {
    RepositoryListRow(item: item, store: store)
      .bookmarkListRowStyle()
      .modifier(BookmarkBrowseFinderDropModifier(
        enabled: allowsFinderImport,
        bookmarkID: item.id,
        store: store
      ))
      .repositoryExportDragOverlay(store: store, path: path)
  }
}

private struct BookmarkBrowseFolderLabel: View {
  let item: BookmarkItem
  @ObservedObject var store: SidecarStore

  var body: some View {
    BookmarkRowLabel(
      title: item.name,
      systemImage: "folder",
      style: .folder,
      tag: store.tag(for: item.id)
    )
    .bookmarkListRowInteractiveFrame()
    .bookmarkListTapAdjustsRepositorySelection(store: store)
    .overlay {
      BookmarkFolderContextOverlay(store: store, folderID: item.id, folderTitle: item.name)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
  }
}

private struct BookmarkBrowseFinderDropModifier: ViewModifier {
  let enabled: Bool
  let bookmarkID: String
  @ObservedObject var store: SidecarStore

  func body(content: Content) -> some View {
    if enabled {
      content.bookmarkListInsertionDropTarget(anchorBookmarkID: bookmarkID, store: store)
    } else {
      content
    }
  }
}