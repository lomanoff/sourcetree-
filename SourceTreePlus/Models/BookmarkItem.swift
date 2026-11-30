import Foundation

struct BookmarkItem: Identifiable, Hashable {
    let id: String
    let name: String
    let path: String?
    let children: [BookmarkItem]

    var isRepository: Bool { path != nil }

    /// Для `OutlineGroup`: у репозиториев детей нет.
    var outlineChildren: [BookmarkItem]? {
        children.isEmpty ? nil : children
    }

    static func leaf(id: String, name: String, path: String) -> BookmarkItem {
        BookmarkItem(id: id, name: name, path: path, children: [])
    }

    static func folder(id: String, name: String, children: [BookmarkItem]) -> BookmarkItem {
        BookmarkItem(id: id, name: name, path: nil, children: children)
    }
}