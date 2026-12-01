import SwiftUI

struct BrowseByTagSection: View {
  @ObservedObject var store: SidecarStore

  var body: some View {
    ForEach(Array(store.tagGroupedSections.enumerated()), id: \.element.id) { index, section in
      Section {
        ForEach(store.repositories(in: section), id: \.id) { item in
          BookmarkOutlineRow(item: item, store: store, interaction: .bookmarksList)
            .bookmarkListRowStyle()
        }
      } header: {
        BookmarkTagSectionHeader(
          store: store,
          tag: section.tag,
          showsLayoutPicker: index == 0
        )
      }
    }
  }
}