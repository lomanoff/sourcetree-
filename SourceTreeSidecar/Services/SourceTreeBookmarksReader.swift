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

        let resolver = ObjectResolver(objects: objects)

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

    private static func parseBookmarkNode(_ ref: Any, resolver: ObjectResolver) -> BookmarkItem? {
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
        resolver: ObjectResolver,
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
            switch self {
            case .invalidFormat: return "browser.plist имеет неожиданный формат."
            case .missingRoot: return "Не удалось найти корень дерева закладок."
            case .fileMissing: return "Файл browser.plist не найден."
            }
        }
    }

    private struct ObjectResolver {
        let objects: [Any]

        func resolve(_ value: Any?) -> Any? {
            guard let value else { return nil }
            if let index = uidIndex(value) {
                guard objects.indices.contains(index) else { return nil }
                return objects[index]
            }
            return value
        }

        func uidIndex(_ value: Any) -> Int? {
            if value is String || value is Bool || value is NSNull {
                return nil
            }
            if value is [Any] || value is NSArray || value is [String: Any] || value is NSDictionary {
                return nil
            }

            let description = String(describing: value)
            guard description.contains("KeyedArchiverUID") else { return nil }
            guard let markerRange = description.range(of: "value = ") else { return nil }
            let digits = description[markerRange.upperBound...].prefix { $0.isNumber }
            return digits.isEmpty ? nil : Int(digits)
        }

        func objectReferences(from value: Any?) -> [Any] {
            guard let value else { return [] }
            if let refs = value as? [Any] { return refs }
            if let refs = value as? NSArray as? [Any] { return refs }

            guard let resolved = resolve(value) else { return [] }
            if let refs = resolved as? [Any] { return refs }
            if let refs = resolved as? NSArray as? [Any] { return refs }
            if let container = resolved as? [String: Any], let refs = container["NS.objects"] {
                return objectReferences(from: refs)
            }
            return []
        }

    }
}