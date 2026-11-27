import Foundation

struct BookmarkItem: Identifiable, Hashable {
    let id: String
    let name: String
    let path: String?
    let children: [BookmarkItem]

    var isRepository: Bool { path != nil }

    static func leaf(name: String, path: String) -> BookmarkItem {
        BookmarkItem(id: path, name: name, path: path, children: [])
    }

    static func folder(name: String, children: [BookmarkItem]) -> BookmarkItem {
        BookmarkItem(id: "folder:\(name):\(children.count)", name: name, path: nil, children: children)
    }
}