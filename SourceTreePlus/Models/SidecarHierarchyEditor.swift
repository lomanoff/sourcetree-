import Foundation

enum SidecarHierarchyEditor {
  static func setChildren(
    _ children: [BookmarkItem],
    parentFolderID: String?,
    in roots: inout [BookmarkItem]
  ) {
    guard let parentFolderID else {
      roots = children
      return
    }
    _ = mutateFolder(id: parentFolderID, in: &roots) { folder in
      folder = folder.withChildren(children)
    }
  }

  static func moveChildren(
    parentFolderID: String?,
    from source: IndexSet,
    to destination: Int,
    in roots: inout [BookmarkItem]
  ) {
    if parentFolderID == nil {
      roots.move(fromOffsets: source, toOffset: destination)
      return
    }
    _ = mutateFolder(id: parentFolderID!, in: &roots) { folder in
      var children = folder.children
      children.move(fromOffsets: source, toOffset: destination)
      folder = folder.withChildren(children)
    }
  }

  @discardableResult
  static func renameFolder(id: String, title: String, in roots: inout [BookmarkItem]) -> String? {
    let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return nil }
    var newID: String?
    guard mutateFolder(id: id, in: &roots, mutate: { folder in
      let renamed = folder.renamedFolder(to: trimmed)
      newID = renamed.id
      folder = renamed
    }) else { return nil }
    return newID
  }

  @discardableResult
  static func moveRepository(
    bookmarkID: String,
    insertion: BookmarkListInsertionTarget,
    in roots: inout [BookmarkItem]
  ) -> Bool {
    guard insertion.anchorBookmarkID != bookmarkID else { return false }
    guard let repo = removeRepository(bookmarkID: bookmarkID, from: &roots) else { return false }
    insertItem(repo, insertion: insertion, in: &roots)
    return true
  }

  @discardableResult
  static func addRepository(
    at directoryURL: URL,
    displayName: String?,
    insertion: BookmarkListInsertionTarget,
    in roots: inout [BookmarkItem]
  ) -> String {
    let path = RepositoryBookmarkPaths.normalizedDirectoryPath(for: directoryURL)
    let name = displayName?.trimmingCharacters(in: .whitespacesAndNewlines).nonEmpty
      ?? directoryURL.lastPathComponent
    let id = bookmarkID(forNormalizedPath: path)
    let leaf = BookmarkItem.leaf(id: id, name: name, path: path)
    insertItem(leaf, insertion: insertion, in: &roots)
    return id
  }

  static func repositoryExists(normalizedPath: String, in roots: [BookmarkItem]) -> Bool {
    let target = RepositoryBookmarkPaths.normalizedStoredPath(normalizedPath)
    return BookmarkTreeSupport.repositories(in: roots) { item in
      guard let path = item.path else { return false }
      return RepositoryBookmarkPaths.pathsEqual(path, target)
    }.first != nil
  }

  private static func bookmarkID(forNormalizedPath path: String) -> String {
    let hash = SidecarBookmarkHash.value(forStandardizedPath: path)
    return "st:\(hash)"
  }

  private static func insertItem(
    _ item: BookmarkItem,
    insertion: BookmarkListInsertionTarget,
    in roots: inout [BookmarkItem]
  ) {
    switch insertion {
    case let .before(anchorID):
      insertItem(item, relativeTo: anchorID, after: false, in: &roots)
    case let .after(anchorID):
      insertItem(item, relativeTo: anchorID, after: true, in: &roots)
    }
  }

  private static func insertItem(
    _ item: BookmarkItem,
    relativeTo anchorID: String,
    after: Bool,
    in roots: inout [BookmarkItem]
  ) {
    guard let (parentID, index) = siblingIndex(of: anchorID, in: roots) else { return }
    var siblings = children(parentFolderID: parentID, in: roots)
    let insertAt = min(after ? index + 1 : index, siblings.count)
    siblings.insert(item, at: insertAt)
    setChildren(siblings, parentFolderID: parentID, in: &roots)
  }

  private static func siblingIndex(of bookmarkID: String, in roots: [BookmarkItem]) -> (parentFolderID: String?, index: Int)? {
    if let index = roots.firstIndex(where: { $0.id == bookmarkID }) {
      return (nil, index)
    }
    return searchSiblingIndex(of: bookmarkID, parentFolderID: nil, in: roots)
  }

  private static func searchSiblingIndex(
    of bookmarkID: String,
    parentFolderID: String?,
    in nodes: [BookmarkItem]
  ) -> (parentFolderID: String?, index: Int)? {
    for folder in nodes where !folder.isRepository {
      if let index = folder.children.firstIndex(where: { $0.id == bookmarkID }) {
        return (folder.id, index)
      }
      if let found = searchSiblingIndex(of: bookmarkID, parentFolderID: folder.id, in: folder.children) {
        return found
      }
    }
    return nil
  }

  private static func children(parentFolderID: String?, in roots: [BookmarkItem]) -> [BookmarkItem] {
    guard let parentFolderID else { return roots }
    guard let folder = BookmarkTreeSupport.bookmark(withID: parentFolderID, in: roots) else { return [] }
    return folder.children
  }

  private static func removeRepository(bookmarkID: String, from roots: inout [BookmarkItem]) -> BookmarkItem? {
    if let index = roots.firstIndex(where: { $0.id == bookmarkID && $0.isRepository }) {
      return roots.remove(at: index)
    }
    for index in roots.indices where !roots[index].isRepository {
      var children = roots[index].children
      if let removed = removeRepository(bookmarkID: bookmarkID, from: &children) {
        roots[index] = roots[index].withChildren(children)
        return removed
      }
    }
    return nil
  }

  @discardableResult
  private static func mutateFolder(
    id: String,
    in roots: inout [BookmarkItem],
    mutate: (inout BookmarkItem) -> Void
  ) -> Bool {
    if let index = roots.firstIndex(where: { $0.id == id && !$0.isRepository }) {
      mutate(&roots[index])
      return true
    }
    for index in roots.indices where !roots[index].isRepository {
      var children = roots[index].children
      if mutateFolder(id: id, in: &children, mutate: mutate) {
        roots[index] = roots[index].withChildren(children)
        return true
      }
    }
    return false
  }
}

private extension String {
  var nonEmpty: String? { isEmpty ? nil : self }
}

enum SidecarBookmarkHash {
  static func value(forStandardizedPath path: String) -> UInt64 {
    var hash: UInt64 = 14_695_981_039_346_656_037
    for byte in path.utf8 {
      hash ^= UInt64(byte)
      hash = hash &* 1_099_511_628_211
    }
    return hash & 0x7FFF_FFFF_FFFF_FFFF
  }
}