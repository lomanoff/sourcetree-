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

        guard let rootContainer = resolver.resolve(rootRef) as? [String: Any] else {
            throw ReaderError.missingRoot
        }

        let childRefs = resolver.objectReferences(from: rootContainer["NS.objects"])
        return childRefs.compactMap { parseBookmarkNode($0, resolver: resolver) }
    }

    private static func parseBookmarkNode(_ ref: Any, resolver: ObjectResolver) -> BookmarkItem? {
        guard let dict = resolver.resolve(ref) as? [String: Any] else { return nil }
        guard let rawName = resolver.resolve(dict["name"]) else { return nil }

        let name: String
        if let s = rawName as? String {
            name = s
        } else if String(describing: rawName) == "$null" {
            name = "Untitled"
        } else {
            return nil
        }

        let isLeaf = (resolver.resolve(dict["isLeaf"]) as? Bool) ?? false
        let pathString = resolver.resolve(dict["path"]) as? String
        let path = (pathString?.hasPrefix("/") == true) ? pathString : nil

        let childRefs = resolver.objectReferences(from: dict["children"])
        let children = childRefs.compactMap { parseBookmarkNode($0, resolver: resolver) }

        if isLeaf || path != nil {
            guard let path else { return nil }
            return .leaf(name: name, path: path)
        }

        return .folder(name: name, children: children)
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
            if let number = value as? NSNumber {
                return number.intValue
            }
            let description = String(describing: value)
            guard let markerRange = description.range(of: "value = ") else { return nil }
            let digits = description[markerRange.upperBound...].prefix { $0.isNumber }
            return digits.isEmpty ? nil : Int(digits)
        }

        func objectReferences(from value: Any?) -> [Any] {
            guard let resolved = resolve(value) else { return [] }
            if let array = resolved as? [Any] {
                return array
            }
            if let container = resolved as? [String: Any], let refs = container["NS.objects"] as? [Any] {
                return refs
            }
            return []
        }
    }
}