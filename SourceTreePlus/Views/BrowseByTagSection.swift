import SwiftUI

struct BrowseByTagSection: View {
  @ObservedObject var store: SidecarStore

  var body: some View {
    ForEach(store.tagGroupedSections) { section in
      Section {
        ForEach(store.repositories(in: section), id: \.id) { item in
          BookmarkOutlineRow(item: item, store: store, interaction: .bookmarksList)
            .bookmarkListRowStyle()
        }
      } header: {
        BookmarkTagSectionHeader(tag: section.tag)
      }
    }
  }
}