import Foundation

enum SourceTreeBookmarksReader {
    static let defaultPlistURL: URL = {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/SourceTree/browser.plist")
    }()

    static func load(from url: URL = defaultPlistURL) throws -> [BookmarkItem] {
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

        guard let rootContainer = resolver.resolve(rootRef) else {
            throw ReaderError.missingRoot
        }

        let childRefs: [Any]
        if let dict = rootContainer as? [String: Any] {
            childRefs = resolver.objectReferences(from: dict["NS.objects"])
        } else if let dict = rootContainer as? NSDictionary,
                  let key = dict["NS.objects"] {
            childRefs = resolver.objectReferences(from: key)
        } else {
            throw ReaderError.missingRoot
        }
        return childRefs.compactMap { parseBookmarkNode($0, resolver: resolver) }
    }

    private static func parseBookmarkNode(_ ref: Any, resolver: KeyedPlistObjectResolver) -> BookmarkItem? {
        guard let dict = dictionaryPayload(resolver.resolve(ref)) else { return nil }
        guard let rawName = resolver.resolve(dict["name"]) else { return nil }

        let name: String
        if let s = rawName as? String {
            name = s
        } else if (rawName as? String) == "$null" {
            name = "Untitled"
        } else {
            return nil
        }

        let isLeaf = (resolver.resolve(dict["isLeaf"]) as? Bool) ?? false
        let pathString = resolver.resolve(dict["path"]) as? String
        let path = (pathString?.hasPrefix("/") == true) ? pathString : nil

        let childRefs = resolver.objectReferences(from: dict["children"])
        let children = childRefs.compactMap { parseBookmarkNode($0, resolver: resolver) }

        let stableID = bookmarkStableID(dict: dict, resolver: resolver, name: name, path: path)

        if isLeaf || path != nil {
            guard let path else { return nil }
            return .leaf(id: stableID, name: name, path: path)
        }

        return .folder(id: stableID, name: name, children: children)
    }

    private static func bookmarkStableID(
        dict: [String: Any],
        resolver: KeyedPlistObjectResolver,
        name: String,
        path: String?
    ) -> String {
        if let resolved = resolver.resolve(dict["hashValue"]) {
            if let value = resolved as? Int { return "st:\(value)" }
            if let value = resolved as? NSNumber { return "st:\(value.intValue)" }
            if let value = resolved as? String, !value.isEmpty { return "st:\(value)" }
        }
        if let path { return "path:\(path)" }
        return "folder:\(name)"
    }

    private static func dictionaryPayload(_ value: Any?) -> [String: Any]? {
        if let dict = value as? [String: Any] { return dict }
        return (value as? NSDictionary) as? [String: Any]
    }

    enum ReaderError: LocalizedError {
        case invalidFormat
        case missingRoot
        case fileMissing

        var errorDescription: String? {
            localizedMessage(language: HelpersPersistence.Language.load())
        }

        func localizedMessage(language: AppLanguage) -> String {
            let key: L10n.Key
            switch self {
            case .invalidFormat: key = .errorInvalidPlistFormat
            case .missingRoot: key = .errorMissingBookmarkRoot
            case .fileMissing: key = .errorBrowserPlistMissing
            }
            return L10n.string(key, language: language)
        }
    }
}