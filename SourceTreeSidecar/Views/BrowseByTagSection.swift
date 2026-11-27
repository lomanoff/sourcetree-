import SwiftUI

struct BrowseByTagSection: View {
  @ObservedObject var store: SidecarStore
  var showsLayoutPicker: Bool

  var body: some View {
    ForEach(Array(store.browseTagSections.enumerated()), id: \.element.id) { index, section in
      Section {
        ForEach(store.repositories(in: section), id: \.id) { item in
          BookmarkOutlineRow(item: item, store: store, interaction: .tree)
            .bookmarkListRowStyle()
        }
      } header: {
        BookmarkTagSectionHeader(
          store: store,
          tag: section.tag,
          showsLayoutPicker: showsLayoutPicker && index == 0
        )
      }
    }
  }
}