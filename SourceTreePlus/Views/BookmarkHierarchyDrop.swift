import AppKit
import SwiftUI
import UniformTypeIdentifiers

enum BookmarkListInsertionDropChrome {
  static let bandHeight: CGFloat = 10
}

enum BookmarkDropImportPrompt {
  @MainActor
  static func shouldAddNonGitDirectory(at url: URL) -> Bool {
    let language = AppLanguageStore.shared.language
    let alert = NSAlert()
    alert.alertStyle = .informational
    alert.messageText = L10n.string(.dropImportNotGitTitle, language: language)
    alert.informativeText = L10n.format(.dropImportNotGitMessage, language: language, url.lastPathComponent)
    alert.addButton(withTitle: L10n.string(.dropImportCreateRepo, language: language))
    alert.addButton(withTitle: L10n.string(.alertCancel, language: language))
    return alert.runModal() == .alertFirstButtonReturn
  }
}

extension View {
  func bookmarkListInsertionDropTarget(
    anchorBookmarkID: String,
    store: SidecarStore
  ) -> some View {
    modifier(
      BookmarkListInsertionDropModifier(
        anchorBookmarkID: anchorBookmarkID,
        store: store
      )
    )
  }
}

private enum InsertionBand {
  case before
  case after
}

private struct BookmarkListInsertionDropModifier: ViewModifier {
  let anchorBookmarkID: String
  @ObservedObject var store: SidecarStore
  @State private var highlightsBefore = false
  @State private var highlightsAfter = false

  private let bandHeight = BookmarkListInsertionDropChrome.bandHeight

  func body(content: Content) -> some View {
    content
      .overlay(alignment: .top) {
        dropBand(.before, isHighlighted: $highlightsBefore)
      }
      .overlay(alignment: .bottom) {
        dropBand(.after, isHighlighted: $highlightsAfter)
      }
      .overlay {
        if !store.suppressListInsertionLine {
          if highlightsBefore {
            BookmarkListInsertionLineOverlay(edge: .beforeRow)
          } else if highlightsAfter {
            BookmarkListInsertionLineOverlay(edge: .afterRow)
          }
        }
      }
      .onChange(of: store.roots) { _, _ in
        highlightsBefore = false
        highlightsAfter = false
      }
      .onChange(of: store.suppressListInsertionLine) { _, suppressed in
        if suppressed {
          highlightsBefore = false
          highlightsAfter = false
        }
      }
      .onChange(of: store.isRepositoryExportDragInProgress) { _, exportDrag in
        if exportDrag == false {
          highlightsBefore = false
          highlightsAfter = false
        }
      }
      .onDisappear {
        highlightsBefore = false
        highlightsAfter = false
      }
  }

  private func dropBand(_ band: InsertionBand, isHighlighted: Binding<Bool>) -> some View {
    Color.clear
      .frame(maxWidth: .infinity)
      .frame(height: bandHeight)
      .contentShape(Rectangle())
      .onDrop(
        of: [.fileURL, .plainText],
        delegate: BookmarkListInsertionDropDelegate(
          anchorBookmarkID: anchorBookmarkID,
          band: band,
          isHighlighted: isHighlighted,
          store: store
        )
      )
  }
}

@MainActor
private struct BookmarkListInsertionDropDelegate: DropDelegate {
  let anchorBookmarkID: String
  let band: InsertionBand
  @Binding var isHighlighted: Bool
  @ObservedObject var store: SidecarStore

  func validateDrop(info: DropInfo) -> Bool {
    RepositoryListDropGuard.acceptsInternalDrop(
      isRepositoryExportDragInProgress: store.isRepositoryExportDragInProgress,
      info: info,
      types: [.fileURL, .plainText]
    )
  }

  func dropUpdated(info: DropInfo) -> DropProposal? {
    guard validateDrop(info: info) else {
      isHighlighted = false
      return nil
    }
    guard !store.suppressListInsertionLine else {
      isHighlighted = false
      return DropProposal(operation: .copy)
    }
    isHighlighted = true
    return DropProposal(operation: .copy)
  }

  func dropEntered(info: DropInfo) {
    guard validateDrop(info: info) else { return }
    guard !store.suppressListInsertionLine else {
      isHighlighted = false
      return
    }
    isHighlighted = true
  }

  func dropExited(info: DropInfo) {
    isHighlighted = false
  }

  func dropEnded(info: DropInfo) {
    isHighlighted = false
  }

  func performDrop(info: DropInfo) -> Bool {
    isHighlighted = false
    store.suppressListInsertionLineBriefly()

    let insertion: BookmarkListInsertionTarget = band == .before
      ? .before(bookmarkID: anchorBookmarkID)
      : .after(bookmarkID: anchorBookmarkID)

    let providers = info.itemProviders(for: [.fileURL, .plainText])
    guard let provider = providers.first else { return false }

    if let bookmarkID = Self.readBookmarkID(from: providers), store.bookmark(bookmarkID: bookmarkID) != nil {
      guard bookmarkID != anchorBookmarkID else { return false }
      var succeeded = false
      withAnimation(BookmarkListDropSpring.reorder) {
        succeeded = store.moveRepository(bookmarkID: bookmarkID, insertion: insertion)
      }
      return succeeded
    }

    guard !store.isHandlingHierarchyFinderDrop else { return false }

    var directoryURL: URL?
    let group = DispatchGroup()
    group.enter()
    _ = provider.loadObject(ofClass: URL.self) { url, _ in
      directoryURL = url
      group.leave()
    }
    if group.wait(timeout: .now() + 2) != .success {
      directoryURL = nil
    }

    if directoryURL == nil {
      group.enter()
      provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
        defer { group.leave() }
        if let url = item as? URL {
          directoryURL = url
        } else if let data = item as? Data, let path = String(data: data, encoding: .utf8) {
          directoryURL = URL(fileURLWithPath: path)
        } else if let path = item as? String {
          directoryURL = URL(fileURLWithPath: path)
        }
      }
      if group.wait(timeout: .now() + 2) != .success {
        return false
      }
    }

    guard let url = directoryURL.flatMap(normalizedDirectoryURL) else { return false }

    if let draggedRepositoryID = store.repositoryBookmarkID(forFileURL: url) {
      guard draggedRepositoryID != anchorBookmarkID else { return false }
      var succeeded = false
      withAnimation(BookmarkListDropSpring.reorder) {
        succeeded = store.moveRepository(bookmarkID: draggedRepositoryID, insertion: insertion)
      }
      return succeeded
    }

    var imported = false
    withAnimation(BookmarkListDropSpring.reorder) {
      imported = store.importRepositoryFromFinder(url: url, insertion: insertion)
    }
    return imported
  }

  private static func readBookmarkID(from providers: [NSItemProvider]) -> String? {
    guard let provider = providers.first(where: { $0.hasItemConformingToTypeIdentifier(UTType.plainText.identifier) }) else {
      return nil
    }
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
    return value
  }

  private func normalizedDirectoryURL(_ url: URL) -> URL? {
    let expanded = url.resolvingSymlinksInPath()
    var isDirectory: ObjCBool = false
    let path = expanded.path
    guard FileManager.default.fileExists(atPath: path, isDirectory: &isDirectory), isDirectory.boolValue else {
      return nil
    }
    return URL(fileURLWithPath: path, isDirectory: true)
  }
}