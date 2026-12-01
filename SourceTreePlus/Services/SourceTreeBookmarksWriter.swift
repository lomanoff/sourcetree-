import Foundation

enum SourceTreeBookmarksWriter {
  enum DropParent {
  case root
  case folder(bookmarkID: String, name: String?)
  case siblingOfRepository(bookmarkID: String)
  }

  enum WriterError: LocalizedError {
  case fileMissing
  case invalidFormat
  case missingRoot
  case targetNotFound
  case pathAlreadyRegistered
  case writeFailed(underlying: Error?)

  var errorDescription: String? {
    let language = HelpersPersistence.Language.load()
    switch self {
    case .fileMissing: return L10n.string(.errorBrowserPlistMissing, language: language)
    case .invalidFormat: return L10n.string(.errorInvalidPlistFormat, language: language)
    case .missingRoot: return L10n.string(.errorMissingBookmarkRoot, language: language)
    case .targetNotFound: return L10n.string(.dropImportTargetMissing, language: language)
    case .pathAlreadyRegistered: return L10n.string(.dropImportAlreadyInTree, language: language)
    case let .writeFailed(underlying):
      let base = L10n.string(.errorBookmarksWriteFailed, language: language)
      guard let underlying else { return base }
      return "\(base) (\(underlying.localizedDescription))"
    }
  }
  }

  /// Добавляет локальную папку в `browser.plist` Sourcetree и возвращает стабильный id закладки (`st:…`).
  @discardableResult
  static func addLocalRepository(
    at directoryURL: URL,
    displayName: String? = nil,
    insertion: BookmarkListInsertionTarget,
    plistURL: URL = SourceTreeBookmarksReader.defaultPlistURL
  ) throws -> String {
    guard FileManager.default.fileExists(atPath: plistURL.path) else { throw WriterError.fileMissing }

    let standardizedPath = RepositoryBookmarkPaths.normalizedDirectoryPath(for: directoryURL)
    guard !repositoryExists(in: plistURL, path: standardizedPath) else {
      throw WriterError.pathAlreadyRegistered
    }

    var format = PropertyListSerialization.PropertyListFormat.binary
    let data = try Data(contentsOf: plistURL)
    guard
      let plist = try PropertyListSerialization.propertyList(
        from: data,
        options: [.mutableContainers],
        format: &format
      ) as? NSMutableDictionary,
      let objects = plist["$objects"] as? NSMutableArray
    else {
      throw WriterError.invalidFormat
    }

    let graph = KeyedPlistGraph(plist: plist, objects: objects)
    let (placement, childIndex) = try graph.resolveInsertion(insertion)

    let name = displayName?.trimmingCharacters(in: .whitespacesAndNewlines).nonEmpty
      ?? directoryURL.lastPathComponent
    let hash = browserHashValue(forStandardizedPath: standardizedPath)
    let nodeIndex = graph.appendRepositoryNode(
      name: name,
      path: standardizedPath,
      hashValue: hash,
      parentObjectIndex: placement.parentNodeIndex
    )
    graph.insertChild(nodeIndex: nodeIndex, at: childIndex, in: placement.childrenContainer)

    let output = try PropertyListSerialization.data(fromPropertyList: plist, format: .binary, options: 0)
    try validateRepositoryAppearance(path: standardizedPath, plistData: output)

    do {
      try BrowserPlistFileAccess.writeAtomically(output, to: plistURL)
    } catch {
      throw WriterError.writeFailed(underlying: error)
    }

    return "st:\(hash)"
  }

  /// Перемещает закладку (репозиторий или папку) на позицию между соседями.
  static func moveBookmark(
    bookmarkID: String,
    insertion: BookmarkListInsertionTarget,
    plistURL: URL = SourceTreeBookmarksReader.defaultPlistURL
  ) throws {
    try mutatePlist(plistURL: plistURL) { graph, _ in
      try graph.moveNode(bookmarkID: bookmarkID, insertion: insertion)
    }
  }

  /// Переставляет видимые в UI соседей по индексам в `NS.objects`, не трогая остальные слоты plist.
  /// Переименование группы в `browser.plist` (если папка найдена).
  static func renameFolder(
    bookmarkID: String,
    title: String,
    plistURL: URL = SourceTreeBookmarksReader.defaultPlistURL
  ) throws {
    let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return }
    try mutatePlist(plistURL: plistURL) { graph, _ in
      try graph.renameFolderNode(bookmarkID: bookmarkID, title: trimmed)
    }
  }

  static func reorderVisibleChildSlots(
    parentFolderID: String?,
    visibleSlotIndexes: [Int],
    from source: IndexSet,
    to destination: Int,
    plistURL: URL = SourceTreeBookmarksReader.defaultPlistURL
  ) throws {
    try mutatePlist(plistURL: plistURL) { graph, _ in
      try graph.reorderVisibleChildSlots(
        parentFolderID: parentFolderID,
        visibleSlotIndexes: visibleSlotIndexes,
        from: source,
        to: destination
      )
    }
  }

  private static func mutatePlist(
    plistURL: URL,
    edit: (KeyedPlistGraph, NSMutableDictionary) throws -> Void
  ) throws {
    guard FileManager.default.fileExists(atPath: plistURL.path) else { throw WriterError.fileMissing }

    var format = PropertyListSerialization.PropertyListFormat.binary
    let data = try Data(contentsOf: plistURL)
    guard
      let plist = try PropertyListSerialization.propertyList(
        from: data,
        options: [.mutableContainers],
        format: &format
      ) as? NSMutableDictionary,
      let objects = plist["$objects"] as? NSMutableArray
    else {
      throw WriterError.invalidFormat
    }

    let graph = KeyedPlistGraph(plist: plist, objects: objects)
    try edit(graph, plist)

    let output = try PropertyListSerialization.data(fromPropertyList: plist, format: .binary, options: 0)
    do {
      try BrowserPlistFileAccess.writeAtomically(output, to: plistURL)
    } catch {
      throw WriterError.writeFailed(underlying: error)
    }
  }

  static func repositoryExists(in plistURL: URL, path: String) -> Bool {
    let target = RepositoryBookmarkPaths.normalizedStoredPath(path)
    guard let roots = try? SourceTreeBookmarksReader.load(from: plistURL) else { return false }
    return BookmarkTreeSupport.repositories(in: roots) { item in
      guard let itemPath = item.path else { return false }
      return RepositoryBookmarkPaths.pathsEqual(itemPath, target)
    }.first != nil
  }

  private static func validateRepositoryAppearance(path: String, plistData: Data) throws {
    let temp = FileManager.default.temporaryDirectory
      .appendingPathComponent("st-sidecar-plist-verify-\(UUID().uuidString).plist")
    defer { try? FileManager.default.removeItem(at: temp) }
    try plistData.write(to: temp, options: .atomic)
    let roots = try SourceTreeBookmarksReader.load(from: temp)
    let found = BookmarkTreeSupport.repositories(in: roots) { item in
      guard let itemPath = item.path else { return false }
      return RepositoryBookmarkPaths.pathsEqual(itemPath, path)
    }.first != nil
    guard found else { throw WriterError.invalidFormat }
  }
}

private extension String {
  var nonEmpty: String? { isEmpty ? nil : self }
}

private func browserHashValue(forStandardizedPath path: String) -> Int64 {
  var hash: UInt64 = 14_695_981_039_346_656_037
  for byte in path.utf8 {
    hash ^= UInt64(byte)
    hash = hash &* 1_099_511_628_211
  }
  return Int64(bitPattern: hash & 0x7FFF_FFFF_FFFF_FFFF)
}

private struct ChildrenPlacement {
  let childrenContainer: NSMutableDictionary
  let parentNodeIndex: Int
}

private final class KeyedPlistGraph {
  static let nullParentIndex = 0

  private let plist: NSMutableDictionary
  private let objects: NSMutableArray

  private enum Shared {
    static let null = 0
    static let isLeafFalse = 4
    static let isLeafTrue = 14
    static let repoType = 16
    static let folderType = 36
    static let browserNodeClass = 18
    static let mutableArrayClass = 35
  }

  init(plist: NSMutableDictionary, objects: NSMutableArray) {
    self.plist = plist
    self.objects = objects
  }

  func resolvePlacement(parent: SourceTreeBookmarksWriter.DropParent) throws -> ChildrenPlacement {
    switch parent {
    case .root:
      guard let container = rootChildrenContainer() else { throw SourceTreeBookmarksWriter.WriterError.missingRoot }
      return ChildrenPlacement(childrenContainer: container, parentNodeIndex: Shared.null)

    case let .folder(bookmarkID, name):
      let folderIndex = try nodeIndex(
        forBookmarkID: bookmarkID,
        folderName: name,
        expectRepository: false
      )
      guard let container = childrenContainer(folderNodeIndex: folderIndex) else {
        throw SourceTreeBookmarksWriter.WriterError.invalidFormat
      }
      return ChildrenPlacement(childrenContainer: container, parentNodeIndex: folderIndex)

    case let .siblingOfRepository(bookmarkID):
      let repoIndex = try nodeIndex(forBookmarkID: bookmarkID, expectRepository: true)
      guard let repoNode = objects[repoIndex] as? NSDictionary else {
        throw SourceTreeBookmarksWriter.WriterError.invalidFormat
      }
      let parentIndex = uidIndex(repoNode["parent"]) ?? Shared.null
      if parentIndex == Shared.null {
        guard let container = rootChildrenContainer() else {
          throw SourceTreeBookmarksWriter.WriterError.missingRoot
        }
        return ChildrenPlacement(childrenContainer: container, parentNodeIndex: Shared.null)
      }
      guard let container = childrenContainer(folderNodeIndex: parentIndex) else {
        throw SourceTreeBookmarksWriter.WriterError.invalidFormat
      }
      return ChildrenPlacement(childrenContainer: container, parentNodeIndex: parentIndex)
    }
  }

  func appendRepositoryNode(
    name: String,
    path: String,
    hashValue: Int64,
    parentObjectIndex: Int
  ) -> Int {
    let pathIndex = appendObject(path)
    let nameIndex = appendObject(name)
    let hashIndex = appendObject(NSNumber(value: hashValue))

    let node = NSMutableDictionary()
    node["isLeaf"] = makeUID(Shared.isLeafTrue)
    node["parent"] = makeUID(parentObjectIndex)
    node["$class"] = makeUID(Shared.browserNodeClass)
    node["children"] = makeUID(Shared.null)
    node["path"] = makeUID(pathIndex)
    node["repositoryType"] = makeUID(Shared.repoType)
    node["hashValue"] = makeUID(hashIndex)
    node["name"] = makeUID(nameIndex)

    return appendObject(node)
  }

  func appendChild(nodeIndex: Int, toChildrenContainer container: NSMutableDictionary) {
    let childList = container["NS.objects"] as! NSMutableArray
    childList.add(makeUID(nodeIndex))
  }

  func insertChild(nodeIndex: Int, at index: Int, in container: NSMutableDictionary) {
    let childList = container["NS.objects"] as! NSMutableArray
    let clamped = min(max(0, index), childList.count)
    childList.insert(makeUID(nodeIndex), at: clamped)
  }

  func resolveInsertion(_ insertion: BookmarkListInsertionTarget) throws -> (ChildrenPlacement, Int) {
    let anchorID = insertion.anchorBookmarkID
    let anchorIndex = try nodeIndexForAnyBookmark(anchorID)
    guard let anchorNode = objects[anchorIndex] as? NSDictionary else {
      throw SourceTreeBookmarksWriter.WriterError.invalidFormat
    }
    let parentIndex = uidIndex(anchorNode["parent"]) ?? Shared.null
    let placement = try childrenPlacement(parentNodeIndex: parentIndex)
    guard let childList = self.childList(parentNodeIndex: parentIndex) else {
      throw SourceTreeBookmarksWriter.WriterError.invalidFormat
    }
    guard let anchorChildIndex = (0..<childList.count).first(where: { uidIndex(childList[$0]) == anchorIndex }) else {
      throw SourceTreeBookmarksWriter.WriterError.targetNotFound
    }

    switch insertion {
    case .before:
      return (placement, anchorChildIndex)
    case .after:
      return (placement, anchorChildIndex + 1)
    }
  }

  func renameFolderNode(bookmarkID: String, title: String) throws {
    let index = try nodeIndex(forBookmarkID: bookmarkID, expectRepository: false)
    guard let node = objects[index] as? NSMutableDictionary else {
      throw SourceTreeBookmarksWriter.WriterError.invalidFormat
    }
    guard let nameRef = node["name"], let nameIndex = uidIndex(nameRef) else {
      throw SourceTreeBookmarksWriter.WriterError.invalidFormat
    }
    objects[nameIndex] = title
  }

  func moveNode(bookmarkID: String, insertion: BookmarkListInsertionTarget) throws {
    guard insertion.anchorBookmarkID != bookmarkID else { return }

    let nodeIndex = try nodeIndexForAnyBookmark(bookmarkID)
    guard let node = objects[nodeIndex] as? NSMutableDictionary else {
      throw SourceTreeBookmarksWriter.WriterError.invalidFormat
    }

    let oldParentIndex = uidIndex(node["parent"]) ?? Shared.null
    let (placement, rawIndex) = try resolveInsertion(insertion)

    var insertIndex = rawIndex
    if oldParentIndex == placement.parentNodeIndex, let oldChildIndex = childIndex(nodeIndex: nodeIndex, parentIndex: oldParentIndex) {
      if oldChildIndex < insertIndex {
        insertIndex -= 1
      }
      if oldChildIndex == insertIndex {
        return
      }
    }

    removeChild(nodeIndex: nodeIndex, fromParentAt: oldParentIndex)
    node["parent"] = makeUID(placement.parentNodeIndex)
    insertChild(nodeIndex: nodeIndex, at: insertIndex, in: placement.childrenContainer)
  }

  func reorderVisibleChildSlots(
    parentFolderID: String?,
    visibleSlotIndexes: [Int],
    from source: IndexSet,
    to destination: Int
  ) throws {
    guard let childList = try childrenObjectList(parentFolderID: parentFolderID) else {
      throw SourceTreeBookmarksWriter.WriterError.invalidFormat
    }
    guard !visibleSlotIndexes.isEmpty else { return }
    guard visibleSlotIndexes.allSatisfy({ (0..<childList.count).contains($0) }) else {
      throw SourceTreeBookmarksWriter.WriterError.targetNotFound
    }

    var movingUIDs: [NSDictionary] = []
    movingUIDs.reserveCapacity(visibleSlotIndexes.count)
    for index in visibleSlotIndexes {
      guard let uid = childList[index] as? NSDictionary else {
        throw SourceTreeBookmarksWriter.WriterError.invalidFormat
      }
      movingUIDs.append(uid)
    }
    movingUIDs.move(fromOffsets: source, toOffset: destination)

    let visibleSet = Set(visibleSlotIndexes)
    var movedQueue = movingUIDs[...]
    let rebuilt = NSMutableArray(capacity: childList.count)
    for index in 0..<childList.count {
      if visibleSet.contains(index) {
        rebuilt.add(movedQueue.removeFirst())
      } else if let uid = childList[index] as? NSDictionary {
        rebuilt.add(uid)
      }
    }

    childList.removeAllObjects()
    for case let uid as NSDictionary in rebuilt {
      childList.add(uid)
    }
  }

  private func childrenObjectList(parentFolderID: String?) throws -> NSMutableArray? {
    if let parentFolderID {
      let folderName = parentFolderID.hasPrefix("folder:") ? String(parentFolderID.dropFirst(7)) : nil
      let folderIndex = try nodeIndex(
        forBookmarkID: parentFolderID,
        folderName: folderName,
        expectRepository: false
      )
      guard let container = childrenContainer(folderNodeIndex: folderIndex) else { return nil }
      return container["NS.objects"] as? NSMutableArray
    }
    guard let container = rootChildrenContainer() else {
      throw SourceTreeBookmarksWriter.WriterError.missingRoot
    }
    return container["NS.objects"] as? NSMutableArray
  }

  func stableBookmarkID(nodeIndex: Int) -> String? {
    guard let node = objects[nodeIndex] as? NSDictionary else { return nil }
    let name = nodeName(node) ?? "Untitled"
    let hash: Any? = {
      guard let hashRef = node["hashValue"], let hashIndex = uidIndex(hashRef) else { return nil }
      return objects[hashIndex]
    }()
    let path: String? = {
      guard let pathRef = node["path"], let pathIndex = uidIndex(pathRef) else { return nil }
      return objects[pathIndex] as? String
    }()
    return BookmarkPlistStableID.make(hashValue: hash, name: name, path: path)
  }

  private func childIndex(nodeIndex: Int, parentIndex: Int) -> Int? {
    guard let list = childList(parentNodeIndex: parentIndex) else { return nil }
    return (0..<list.count).first { uidIndex(list[$0]) == nodeIndex }
  }

  private func childrenPlacement(parentNodeIndex: Int) throws -> ChildrenPlacement {
    if parentNodeIndex == Shared.null {
      guard let container = rootChildrenContainer() else {
        throw SourceTreeBookmarksWriter.WriterError.missingRoot
      }
      return ChildrenPlacement(childrenContainer: container, parentNodeIndex: Shared.null)
    }
    guard let container = childrenContainer(folderNodeIndex: parentNodeIndex) else {
      throw SourceTreeBookmarksWriter.WriterError.invalidFormat
    }
    return ChildrenPlacement(childrenContainer: container, parentNodeIndex: parentNodeIndex)
  }

  private func nodeIndexForAnyBookmark(_ bookmarkID: String) throws -> Int {
    if bookmarkID.hasPrefix("st:") {
      if let index = try? nodeIndex(forBookmarkID: bookmarkID, expectRepository: true) { return index }
      return try nodeIndex(forBookmarkID: bookmarkID, expectRepository: false)
    }
    if bookmarkID.hasPrefix("path:") {
      let path = String(bookmarkID.dropFirst(5))
      if let index = findNodeIndex(byPath: path) { return index }
      throw SourceTreeBookmarksWriter.WriterError.targetNotFound
    }
    let folderName = bookmarkID.hasPrefix("folder:") ? String(bookmarkID.dropFirst(7)) : nil
    return try nodeIndex(forBookmarkID: bookmarkID, folderName: folderName, expectRepository: false)
  }

  private func findNodeIndex(byPath path: String) -> Int? {
    let target = RepositoryBookmarkPaths.normalizedStoredPath(path)
    for index in 0..<objects.count {
      guard let node = objects[index] as? NSDictionary else { continue }
      guard let pathRef = node["path"], let pathIndex = uidIndex(pathRef),
            let stored = objects[pathIndex] as? String
      else { continue }
      if RepositoryBookmarkPaths.pathsEqual(stored, target) {
        return index
      }
    }
    return nil
  }

  func removeChild(nodeIndex: Int, fromParentAt parentNodeIndex: Int) {
    guard let list = childList(parentNodeIndex: parentNodeIndex) else { return }
    let removeIndex = (0..<list.count).first { uidIndex(list[$0]) == nodeIndex }
    if let removeIndex {
      list.removeObject(at: removeIndex)
    }
  }

  func childList(parentNodeIndex: Int) -> NSMutableArray? {
    if parentNodeIndex == Shared.null {
      return rootChildrenContainer()?["NS.objects"] as? NSMutableArray
    }
    return childrenContainer(folderNodeIndex: parentNodeIndex)?["NS.objects"] as? NSMutableArray
  }

  func makeUID(_ index: Int) -> NSDictionary {
    ["CF$UID": index]
  }

  func uidIndex(_ value: Any?) -> Int? {
    uidIndexPrivate(value)
  }

  func nodeIndex(
    forBookmarkID bookmarkID: String,
    folderName: String? = nil,
    expectRepository: Bool
  ) throws -> Int {
    if let index = findNodeIndex(forBookmarkID: bookmarkID, expectRepository: expectRepository) {
      return index
    }
    if !expectRepository,
       let name = folderName ?? (bookmarkID.hasPrefix("folder:") ? String(bookmarkID.dropFirst(7)) : nil),
       let index = findFolderIndex(named: name)
    {
      return index
    }
    throw SourceTreeBookmarksWriter.WriterError.targetNotFound
  }

  private func findNodeIndex(forBookmarkID bookmarkID: String, expectRepository: Bool) -> Int? {
    let matchesHash = hashMatcher(forBookmarkID: bookmarkID)

    for index in 0..<objects.count {
      guard let node = objects[index] as? NSDictionary else { continue }
      if let matchesHash,
         let hashRef = node["hashValue"],
         let hashIndex = uidIndex(hashRef),
         let number = objects[hashIndex] as? NSNumber,
         matchesHash(number)
      {
        let isRepo = isRepositoryNode(node)
        if expectRepository, !isRepo { continue }
        if !expectRepository, isRepo { continue }
        return index
      }
    }
    return nil
  }

  private func findFolderIndex(named name: String) -> Int? {
    for index in 0..<objects.count {
      guard let node = objects[index] as? NSDictionary else { continue }
      guard !isRepositoryNode(node) else { continue }
      guard let resolvedName = nodeName(node), resolvedName == name else { continue }
      return index
    }
    return nil
  }

  private func nodeName(_ node: NSDictionary) -> String? {
    guard let nameRef = node["name"], let nameIndex = uidIndex(nameRef) else { return nil }
    return objects[nameIndex] as? String
  }

  private func isRepositoryNode(_ node: NSDictionary) -> Bool {
    if let leafRef = node["isLeaf"], let leafIndex = uidIndex(leafRef), (objects[leafIndex] as? Bool) == true {
      return true
    }
    if let pathRef = node["path"], let pathIndex = uidIndex(pathRef), let path = objects[pathIndex] as? String,
       path.hasPrefix("/")
    {
      return true
    }
    return false
  }

  private func rootChildrenContainer() -> NSMutableDictionary? {
    guard
      let top = plist["$top"] as? NSDictionary,
      let rootIndex = uidIndex(top["root"]),
      let root = objects[rootIndex] as? NSMutableDictionary
    else { return nil }
    return root
  }

  private func childrenContainer(folderNodeIndex: Int) -> NSMutableDictionary? {
    guard let folder = objects[folderNodeIndex] as? NSMutableDictionary else { return nil }
    guard let childrenRef = folder["children"], let childrenIndex = uidIndex(childrenRef) else { return nil }

    if childrenIndex == Shared.null {
      let arrayNode = NSMutableDictionary()
      arrayNode["$class"] = makeUID(Shared.mutableArrayClass)
      arrayNode["NS.objects"] = NSMutableArray()
      let newIndex = appendObject(arrayNode)
      folder["children"] = makeUID(newIndex)
      return arrayNode
    }

    guard
      let children = objects[childrenIndex] as? NSMutableDictionary,
      children["NS.objects"] is NSMutableArray
    else { return nil }
    return children
  }

  @discardableResult
  private func appendObject(_ value: Any) -> Int {
    let index = objects.count
    objects.add(value)
    return index
  }

  private func uidIndexPrivate(_ value: Any?) -> Int? {
    guard let value else { return nil }
    if let dict = value as? NSDictionary, let index = dict["CF$UID"] as? Int { return index }
    let description = String(describing: value)
    guard description.contains("KeyedArchiverUID") else { return nil }
    guard let markerRange = description.range(of: "value = ") else { return nil }
    let digits = description[markerRange.upperBound...].prefix { $0.isNumber }
    return digits.isEmpty ? nil : Int(digits)
  }
}

private func hashMatcher(forBookmarkID bookmarkID: String) -> ((NSNumber) -> Bool)? {
  guard bookmarkID.hasPrefix("st:") else { return nil }
  let digits = String(bookmarkID.dropFirst(3))
  guard let parsed = UInt64(digits) else { return nil }
  return { $0.uint64Value == parsed }
}