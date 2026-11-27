import AppKit
import SwiftUI

enum BookmarkRepositoryMenuCopy {
  static func favoriteTitle(isFavorite: Bool) -> String {
    isFavorite ? "Убрать из избранного" : "В избранное"
  }

  static let showInFinder = "Показать в Finder"
  static let copyPath = "Скопировать путь"
}

@MainActor
final class BookmarkRepositoryMenuActions: NSObject {
  private let path: String
  private let onToggleFavorite: () -> Void
  private let onShowInFinder: (String) -> Void
  private let onCopyPath: (String) -> Void

  init(
    path: String,
    onToggleFavorite: @escaping () -> Void,
    onShowInFinder: @escaping (String) -> Void,
    onCopyPath: @escaping (String) -> Void
  ) {
    self.path = path
    self.onToggleFavorite = onToggleFavorite
    self.onShowInFinder = onShowInFinder
    self.onCopyPath = onCopyPath
  }

  @objc func toggleFavorite() {
    onToggleFavorite()
  }

  @objc func showInFinder() {
    onShowInFinder(path)
  }

  @objc func copyPath() {
    onCopyPath(path)
  }
}

enum BookmarkRepositoryContextMenu {
  static func makeMenu(isFavorite: Bool, actions: BookmarkRepositoryMenuActions) -> NSMenu {
    let menu = NSMenu()

    let favoriteItem = NSMenuItem(
      title: BookmarkRepositoryMenuCopy.favoriteTitle(isFavorite: isFavorite),
      action: #selector(BookmarkRepositoryMenuActions.toggleFavorite),
      keyEquivalent: ""
    )
    favoriteItem.target = actions
    favoriteItem.image = menuSymbol(named: "star")
    menu.addItem(favoriteItem)
    menu.addItem(.separator())

    let finder = NSMenuItem(
      title: BookmarkRepositoryMenuCopy.showInFinder,
      action: #selector(BookmarkRepositoryMenuActions.showInFinder),
      keyEquivalent: ""
    )
    finder.target = actions
    menu.addItem(finder)

    let copy = NSMenuItem(
      title: BookmarkRepositoryMenuCopy.copyPath,
      action: #selector(BookmarkRepositoryMenuActions.copyPath),
      keyEquivalent: ""
    )
    copy.target = actions
    menu.addItem(copy)

    return menu
  }

  private static func menuSymbol(named name: String) -> NSImage? {
    let config = NSImage.SymbolConfiguration(pointSize: 13, weight: .medium)
    return NSImage(systemSymbolName: name, accessibilityDescription: nil)?
      .withSymbolConfiguration(config)
  }
}

extension View {
  func bookmarkRepositoryContextMenu(
    isFavorite: Bool,
    path: String,
    onToggleFavorite: @escaping () -> Void,
    onShowInFinder: @escaping (String) -> Void,
    onCopyPath: @escaping (String) -> Void
  ) -> some View {
    contextMenu {
      Button(BookmarkRepositoryMenuCopy.favoriteTitle(isFavorite: isFavorite), systemImage: "star") {
        onToggleFavorite()
      }
      Divider()
      Button(BookmarkRepositoryMenuCopy.showInFinder) {
        onShowInFinder(path)
      }
      Button(BookmarkRepositoryMenuCopy.copyPath) {
        onCopyPath(path)
      }
    }
  }
}