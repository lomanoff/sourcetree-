import Foundation

enum SourceTreeCustomActionsReader {
  static let defaultPlistURL: URL = {
    FileManager.default.homeDirectoryForCurrentUser
      .appendingPathComponent("Library/Application Support/SourceTree/actions.plist")
  }()

  static func load(from url: URL = defaultPlistURL) throws -> [SourceTreeCustomAction] {
    let data = try Data(contentsOf: url)
    guard
      let plist = try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
      let objects = plist["$objects"] as? [Any],
      let top = plist["$top"] as? [String: Any],
      let rootRef = top["root"]
    else {
      throw ReaderError.invalidFormat
    }

    let resolver = KeyedPlistObjectResolver(objects: objects)
    let refs = resolver.objectReferences(from: rootRef)
    return refs.compactMap { parseAction($0, resolver: resolver) }
  }

  private static func parseAction(_ ref: Any, resolver: KeyedPlistObjectResolver) -> SourceTreeCustomAction? {
    guard let dict = resolver.dictionaryPayload(ref) else { return nil }
    guard let name = resolver.resolve(dict["name"]) as? String, !name.isEmpty else { return nil }
    guard let target = resolver.resolve(dict["target"]) as? String, !target.isEmpty else { return nil }

    let params = (resolver.resolve(dict["params"]) as? String) ?? "$REPO"
    let isRepo = (resolver.resolve(dict["repoAction"]) as? Bool) ?? false
    guard isRepo else { return nil }

    let id = "\(name)|\(target)"
    return SourceTreeCustomAction(
      id: id,
      name: name,
      targetPath: target,
      parameters: params,
      isRepositoryAction: true
    )
  }

  enum ReaderError: Error {
    case invalidFormat
  }
}