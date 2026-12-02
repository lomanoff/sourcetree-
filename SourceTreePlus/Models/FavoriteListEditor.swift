import Foundation

enum FavoriteListEditor {
  static func allRepositoryIDs(_ items: [FavoriteListItem]) -> Set<String> {
    items.reduce(into: Set<String>()) { result, item in
      collectRepositoryIDs(from: item, into: &result)
    }
  }

  static func allGroupIDs(_ items: [FavoriteListItem]) -> Set<String> {
    items.reduce(into: Set<String>()) { result, item in
      collectGroupIDs(from: item, into: &result)
    }
  }

  static func repositoryIDsInOrder(_ items: [FavoriteListItem]) -> [String] {
    var result: [String] = []
    walk(items) { item in
      if case let .repository(bookmarkID) = item.kind {
        result.append(bookmarkID)
      }
    }
    return result
  }

  static func prune(_ items: [FavoriteListItem], validRepositoryIDs: Set<String>) -> [FavoriteListItem] {
    items.compactMap { prune(item: $0, validRepositoryIDs: validRepositoryIDs) }
  }

  static func legacyIDToPathMap(in roots: [BookmarkItem]) -> [String: String] {
    var map: [String: String] = [:]
    for repo in BookmarkTreeSupport.repositories(in: roots, where: { _ in true }) {
      guard let path = repo.path else { continue }
      map[repo.id] = RepositoryBookmarkPaths.normalizedStoredPath(path)
    }
    return map
  }

  /// Сопоставляет устаревшие bookmark id избранного с актуальными id в sidecar по пути репозитория.
  static func remapRepositoryIDs(
    _ items: [FavoriteListItem],
    validRepositoryIDs: Set<String>,
    pathToCurrentID: [String: String],
    legacyIDToPath: [String: String],
    idSubstitutions: [String: String] = [:]
  ) -> [FavoriteListItem] {
    func remap(_ item: FavoriteListItem) -> FavoriteListItem {
      switch item.kind {
      case let .repository(bookmarkID):
        let resolved = resolvedRepositoryID(
          bookmarkID,
          validRepositoryIDs: validRepositoryIDs,
          pathToCurrentID: pathToCurrentID,
          legacyIDToPath: legacyIDToPath,
          idSubstitutions: idSubstitutions
        )
        return FavoriteListItem.repository(resolved)
      case let .group(title, children):
        return FavoriteListItem(
          id: item.id,
          kind: .group(title: title, children: children.map(remap))
        )
      }
    }
    return items.map(remap)
  }

  private static func resolvedRepositoryID(
    _ bookmarkID: String,
    validRepositoryIDs: Set<String>,
    pathToCurrentID: [String: String],
    legacyIDToPath: [String: String],
    idSubstitutions: [String: String]
  ) -> String {
    if validRepositoryIDs.contains(bookmarkID) { return bookmarkID }
    if let substituted = idSubstitutions[bookmarkID], validRepositoryIDs.contains(substituted) {
      return substituted
    }
    guard let path = legacyIDToPath[bookmarkID], let currentID = pathToCurrentID[path] else {
      return bookmarkID
    }
    return currentID
  }

  /// Сопоставляет устаревшие bookmark id (Sidecar / старый plist) с актуальными по git-снимкам из SourceTreeSidecar.
  static func obsoleteIDSubstitutions(
    obsoleteIDs: Set<String>,
    validRepositoryIDs: Set<String>,
    currentSnapshots: [String: RepositoryGitSnapshot]
  ) -> [String: String] {
    guard !obsoleteIDs.isEmpty else { return [:] }

    let legacySnapshots = HelpersPersistence.RepositoryGitSnapshots.loadLegacySidecar()
    guard !legacySnapshots.isEmpty else { return [:] }

    var currentByFull: [String: [String]] = [:]
    var currentByPartial: [String: [String]] = [:]
    for (id, snap) in currentSnapshots where validRepositoryIDs.contains(id) {
      currentByFull[snapshotFingerprint(snap), default: []].append(id)
      currentByPartial[partialFingerprint(snap), default: []].append(id)
    }

    var result: [String: String] = [:]
    for obsoleteID in obsoleteIDs where !validRepositoryIDs.contains(obsoleteID) {
      guard let legacySnap = legacySnapshots[obsoleteID] else { continue }

      if let match = currentByFull[snapshotFingerprint(legacySnap)], match.count == 1 {
        result[obsoleteID] = match[0]
        continue
      }
      if let match = currentByPartial[partialFingerprint(legacySnap)], match.count == 1 {
        result[obsoleteID] = match[0]
      }
    }
    return result
  }

  private static func snapshotFingerprint(_ snap: RepositoryGitSnapshot) -> String {
    [
      snap.isGitRepository ? "1" : "0",
      snap.branch ?? "",
      String(snap.dirtyFileCount),
      String(snap.stashEntryCount),
      String(snap.ahead),
      String(snap.behind),
      snap.remoteAvailability.rawValue,
      snap.hasUpstream ? "1" : "0",
    ].joined(separator: "|")
  }

  private static func partialFingerprint(_ snap: RepositoryGitSnapshot) -> String {
    [snap.branch ?? "", String(snap.stashEntryCount), String(snap.dirtyFileCount)].joined(separator: "|")
  }

  static func move(
    _ items: inout [FavoriteListItem],
    parentGroupID: String?,
    from source: IndexSet,
    to destination: Int
  ) {
    guard let parentGroupID else {
      items.move(fromOffsets: source, toOffset: destination)
      return
    }
    _ = mutateGroup(id: parentGroupID, in: &items) { children in
      children.move(fromOffsets: source, toOffset: destination)
    }
  }

  static func group(
    _ items: inout [FavoriteListItem],
    draggedRepositoryID: String,
    onto targetID: String,
    defaultGroupTitle: String
  ) -> Bool {
    guard draggedRepositoryID != targetID else { return false }
    guard let draggedNode = removeRepository(bookmarkID: draggedRepositoryID, from: &items) else { return false }
    guard case .repository = draggedNode.kind else {
      items = normalize(items)
      return false
    }

    let merged = insertIntoTarget(
      dragged: draggedNode,
      targetID: targetID,
      in: &items,
      defaultGroupTitle: defaultGroupTitle
    )
    items = normalize(items)
    if !merged {
      items.append(draggedNode)
    }
    return merged
  }

  static func appendRepository(_ bookmarkID: String, to items: inout [FavoriteListItem]) {
    items.append(.repository(bookmarkID))
  }

  /// Оборачивает репозиторий в новую группу на его текущем уровне (без drag merge).
  @discardableResult
  static func wrapRepositoryInNewGroup(
    bookmarkID: String,
    groupTitle: String,
    in items: inout [FavoriteListItem]
  ) -> String? {
    guard wrapRepositoryInNewGroupAtLevel(
      bookmarkID: bookmarkID,
      groupTitle: groupTitle,
      in: &items
    ) else { return nil }
    return findGroupContainingRepository(bookmarkID, in: items)?.id
  }

  private static func wrapRepositoryInNewGroupAtLevel(
    bookmarkID: String,
    groupTitle: String,
    in items: inout [FavoriteListItem]
  ) -> Bool {
    for index in items.indices {
      if case .repository(let id) = items[index].kind, id == bookmarkID {
        let repository = items[index]
        items[index] = .group(title: groupTitle, children: [repository])
        return true
      }
      if case .group(let title, var children) = items[index].kind {
        if wrapRepositoryInNewGroupAtLevel(bookmarkID: bookmarkID, groupTitle: groupTitle, in: &children) {
          items[index].kind = .group(title: title, children: children)
          return true
        }
      }
    }
    return false
  }

  private static func findGroupContainingRepository(
    _ bookmarkID: String,
    in items: [FavoriteListItem]
  ) -> FavoriteListItem? {
    for item in items {
      if case let .group(_, children) = item.kind,
         children.contains(where: { repositoryID(of: $0) == bookmarkID })
      {
        return item
      }
      if case let .group(_, children) = item.kind,
         let found = findGroupContainingRepository(bookmarkID, in: children)
      {
        return found
      }
    }
    return nil
  }

  struct FavoriteGroupMenuEntry: Identifiable {
    let id: String
    let title: String
    let depth: Int
  }

  static func allGroupMenuEntries(_ items: [FavoriteListItem]) -> [FavoriteGroupMenuEntry] {
    var result: [FavoriteGroupMenuEntry] = []
    collectGroupMenuEntries(items, depth: 0, into: &result)
    return result
  }

  static func parentGroupID(containingRepository bookmarkID: String, in items: [FavoriteListItem]) -> String? {
    parentGroupID(containingRepository: bookmarkID, in: items, parentID: nil)
  }

  @discardableResult
  static func moveRepository(
    bookmarkID: String,
    toGroupID groupID: String,
    in items: inout [FavoriteListItem]
  ) -> Bool {
    guard bookmarkID != groupID else { return false }
    if parentGroupID(containingRepository: bookmarkID, in: items) == groupID { return false }
    guard let dragged = removeRepository(bookmarkID: bookmarkID, from: &items) else { return false }
    let defaultTitle = ""
    let merged = insertIntoTarget(
      dragged: dragged,
      targetID: groupID,
      in: &items,
      defaultGroupTitle: defaultTitle
    )
    if !merged {
      items = normalize(items)
      items.append(dragged)
      items = normalize(items)
      return false
    }
    items = normalize(items)
    return true
  }

  static func findItem(withID id: String, in items: [FavoriteListItem]) -> FavoriteListItem? {
    for node in items {
      if node.id == id { return node }
      if case let .group(_, children) = node.kind, let found = findItem(withID: id, in: children) {
        return found
      }
    }
    return nil
  }

  static func renameGroup(id: String, title: String, in items: inout [FavoriteListItem]) -> Bool {
    mutateItem(id: id, in: &items) { item in
      guard case let .group(_, children) = item.kind else { return false }
      item.kind = .group(title: title, children: children)
      return true
    }
  }

  /// Убирает обёртку группы; репозитории остаются в избранном.
  static func dissolveGroup(id: String, in items: inout [FavoriteListItem]) -> Bool {
    if dissolveAtLevel(id: id, in: &items) {
      items = normalize(items)
      return true
    }
    return false
  }

  static func removeRepositoryFromTree(bookmarkID: String, from items: inout [FavoriteListItem]) {
    _ = removeRepository(bookmarkID: bookmarkID, from: &items)
    items = normalize(items)
  }

  private static func insertIntoTarget(
    dragged: FavoriteListItem,
    targetID: String,
    in items: inout [FavoriteListItem],
    defaultGroupTitle: String
  ) -> Bool {
    for index in items.indices {
      if items[index].id == targetID {
        return mergeOntoNode(dragged: dragged, target: &items[index], defaultGroupTitle: defaultGroupTitle)
      }
      if case .group(let title, var children) = items[index].kind,
         insertIntoTarget(dragged: dragged, targetID: targetID, in: &children, defaultGroupTitle: defaultGroupTitle)
      {
        items[index].kind = .group(title: title, children: children)
        return true
      }
    }
    return false
  }

  private static func mergeOntoNode(
    dragged: FavoriteListItem,
    target: inout FavoriteListItem,
    defaultGroupTitle: String
  ) -> Bool {
    guard let draggedID = repositoryID(of: dragged) else { return false }
    switch target.kind {
    case let .repository(bookmarkID):
      guard bookmarkID != draggedID else { return false }
      target = .group(title: defaultGroupTitle, children: [.repository(bookmarkID), dragged])
      return true
    case let .group(title, children):
      guard !children.contains(where: { containsRepository($0, id: draggedID) }) else { return false }
      target.kind = .group(title: title, children: children + [dragged])
      return true
    }
  }

  @discardableResult
  private static func removeRepository(bookmarkID: String, from items: inout [FavoriteListItem]) -> FavoriteListItem? {
    for index in items.indices {
      if case .repository(let id) = items[index].kind, id == bookmarkID {
        return items.remove(at: index)
      }
      if case .group(let title, var children) = items[index].kind,
         let removed = removeRepository(bookmarkID: bookmarkID, from: &children)
      {
        children = normalize(children)
        if children.isEmpty {
          items.remove(at: index)
        } else {
          items[index].kind = .group(title: title, children: children)
        }
        return removed
      }
    }
    return nil
  }

  private static func normalize(_ items: [FavoriteListItem]) -> [FavoriteListItem] {
    items.compactMap { normalize(item: $0) }
  }

  private static func normalize(item: FavoriteListItem) -> FavoriteListItem? {
    switch item.kind {
    case .repository:
      return item
    case let .group(title, children):
      let next = normalize(children)
      if next.isEmpty { return nil }
      return FavoriteListItem(id: item.id, kind: .group(title: title, children: next))
    }
  }

  private static func prune(item: FavoriteListItem, validRepositoryIDs: Set<String>) -> FavoriteListItem? {
    switch item.kind {
    case let .repository(bookmarkID):
      return validRepositoryIDs.contains(bookmarkID) ? item : nil
    case let .group(title, children):
      let next = children.compactMap { prune(item: $0, validRepositoryIDs: validRepositoryIDs) }
      guard !next.isEmpty else { return nil }
      return FavoriteListItem(id: item.id, kind: .group(title: title, children: next))
    }
  }

  @discardableResult
  private static func dissolveAtLevel(id: String, in items: inout [FavoriteListItem]) -> Bool {
    if let index = items.firstIndex(where: { $0.id == id }),
       case let .group(_, children) = items[index].kind
    {
      items.remove(at: index)
      items.insert(contentsOf: children, at: index)
      return true
    }
    for index in items.indices {
      if case .group(let title, var children) = items[index].kind,
         dissolveAtLevel(id: id, in: &children)
      {
        items[index].kind = .group(title: title, children: children)
        return true
      }
    }
    return false
  }

  private static func mutateItem(
    id: String,
    in items: inout [FavoriteListItem],
    _ body: (inout FavoriteListItem) -> Bool
  ) -> Bool {
    for index in items.indices {
      if items[index].id == id {
        return body(&items[index])
      }
      if case .group(let title, var children) = items[index].kind,
         mutateItem(id: id, in: &children, body)
      {
        items[index].kind = .group(title: title, children: children)
        return true
      }
    }
    return false
  }

  private static func mutateGroup(
    id: String,
    in items: inout [FavoriteListItem],
    _ body: (inout [FavoriteListItem]) -> Void
  ) -> Bool {
    for index in items.indices {
      if items[index].id == id, case .group(let title, var children) = items[index].kind {
        body(&children)
        items[index].kind = .group(title: title, children: children)
        return true
      }
      if case .group(let title, var children) = items[index].kind,
         mutateGroup(id: id, in: &children, body)
      {
        items[index].kind = .group(title: title, children: children)
        return true
      }
    }
    return false
  }

  private static func collectRepositoryIDs(from item: FavoriteListItem, into result: inout Set<String>) {
    switch item.kind {
    case let .repository(bookmarkID):
      result.insert(bookmarkID)
    case let .group(_, children):
      children.forEach { collectRepositoryIDs(from: $0, into: &result) }
    }
  }

  private static func collectGroupMenuEntries(
    _ items: [FavoriteListItem],
    depth: Int,
    into result: inout [FavoriteGroupMenuEntry]
  ) {
    for item in items {
      guard case let .group(title, children) = item.kind else { continue }
      result.append(FavoriteGroupMenuEntry(id: item.id, title: title, depth: depth))
      collectGroupMenuEntries(children, depth: depth + 1, into: &result)
    }
  }

  private static func parentGroupID(
    containingRepository bookmarkID: String,
    in items: [FavoriteListItem],
    parentID: String?
  ) -> String? {
    for item in items {
      if case let .repository(id) = item.kind, id == bookmarkID {
        return parentID
      }
      if case let .group(_, children) = item.kind {
        if let found = parentGroupID(containingRepository: bookmarkID, in: children, parentID: item.id) {
          return found
        }
      }
    }
    return nil
  }

  private static func collectGroupIDs(from item: FavoriteListItem, into result: inout Set<String>) {
    guard case let .group(_, children) = item.kind else { return }
    result.insert(item.id)
    children.forEach { collectGroupIDs(from: $0, into: &result) }
  }

  private static func walk(_ items: [FavoriteListItem], visit: (FavoriteListItem) -> Void) {
    for item in items {
      visit(item)
      if case let .group(_, children) = item.kind {
        walk(children, visit: visit)
      }
    }
  }

  private static func repositoryID(of item: FavoriteListItem) -> String? {
    if case let .repository(bookmarkID) = item.kind { return bookmarkID }
    return nil
  }

  private static func containsRepository(_ item: FavoriteListItem, id: String) -> Bool {
    if case let .repository(bookmarkID) = item.kind { return bookmarkID == id }
    if case let .group(_, children) = item.kind {
      return children.contains { containsRepository($0, id: id) }
    }
    return false
  }
}