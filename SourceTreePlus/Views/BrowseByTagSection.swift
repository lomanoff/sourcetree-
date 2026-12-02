import SwiftUI

struct BrowseByTagSection: View {
  @ObservedObject var store: SidecarStore

  var body: some View {
    ForEach(store.tagGroupedSections) { section in
      Section {
        ForEach(store.repositories(in: section), id: \.rowInstanceID) { item in
          if let path = item.path {
            RepositoryListRow(item: item, store: store)
              .bookmarkListRowStyle()
              .bookmarkListInsertionDropTarget(anchorBookmarkID: item.id, store: store)
              .repositoryExportDragOverlay(store: store, path: path)
          }
        }
        .onMove { source, destination in
          withAnimation(BookmarkListDropSpring.reorder) {
            store.moveTagSectionRepositories(
              section: section,
              displayed: store.repositories(in: section),
              from: source,
              to: destination
            )
          }
        }
      } header: {
        BookmarkTagSectionHeader(tag: section.tag)
      }
    }
  }
}