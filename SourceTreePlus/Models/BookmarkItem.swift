import Foundation

struct BookmarkItem: Identifiable, Hashable, Codable {
    /// Уникальный id строки для `List` / `onMove` (не совпадает с `id` закладки).
    let rowInstanceID: String
    let id: String
    let name: String
    let path: String?
    let children: [BookmarkItem]

    var isRepository: Bool { path != nil }

    /// Для `OutlineGroup`: у репозиториев детей нет.
    var outlineChildren: [BookmarkItem]? {
        children.isEmpty ? nil : children
    }

    enum CodingKeys: String, CodingKey {
        case rowInstanceID
        case id
        case name
        case path
        case children
    }

    init(rowInstanceID: String = UUID().uuidString, id: String, name: String, path: String?, children: [BookmarkItem]) {
        self.rowInstanceID = rowInstanceID
        self.id = id
        self.name = name
        self.path = path
        self.children = children
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        rowInstanceID = try container.decodeIfPresent(String.self, forKey: .rowInstanceID) ?? UUID().uuidString
        id = try container.decode(String.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        path = try container.decodeIfPresent(String.self, forKey: .path)
        children = try container.decodeIfPresent([BookmarkItem].self, forKey: .children) ?? []
    }

    static func leaf(id: String, name: String, path: String) -> BookmarkItem {
        BookmarkItem(id: id, name: name, path: path, children: [])
    }

    static func folder(id: String, name: String, children: [BookmarkItem]) -> BookmarkItem {
        BookmarkItem(id: id, name: name, path: nil, children: children)
    }

    /// Копия папки с новыми детьми; `rowInstanceID` не меняется (нужно для стабильного `List` / `ForEach`).
    func withChildren(_ children: [BookmarkItem]) -> BookmarkItem {
        guard !isRepository else { return self }
        return BookmarkItem(rowInstanceID: rowInstanceID, id: id, name: name, path: nil, children: children)
    }

    /// Папка с новым именем и обновлённым `folder:…` id (для локальной иерархии).
    func renamedFolder(to name: String) -> BookmarkItem {
        guard !isRepository else { return self }
        let newID = BookmarkPlistStableID.make(hashValue: nil, name: name, path: nil)
        return BookmarkItem(rowInstanceID: rowInstanceID, id: newID, name: name, path: nil, children: children)
    }

    static func withStableRowInstanceIDs(_ items: [BookmarkItem]) -> [BookmarkItem] {
        items.map { item in
            if item.isRepository {
                return BookmarkItem(
                    rowInstanceID: item.rowInstanceID,
                    id: item.id,
                    name: item.name,
                    path: item.path,
                    children: []
                )
            }
            return BookmarkItem(
                rowInstanceID: item.rowInstanceID,
                id: item.id,
                name: item.name,
                path: nil,
                children: withStableRowInstanceIDs(item.children)
            )
        }
    }
}