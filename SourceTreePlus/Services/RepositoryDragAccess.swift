import AppKit
import Foundation

/// Доступ к папкам репозиториев для drag-and-drop (один раз — выбор папки в NSOpenPanel).
enum RepositoryDragAccess {
  private static let promptCompletedKey = "Helpers.repositoryDragAccessPromptCompleted"
  private static let folderBookmarkKey = "Helpers.repositoryDragFolderBookmark"

  private static var scopedURL: URL?
  private static var isAccessingScopedResource = false

  static var hasCompletedAccessPrompt: Bool {
    UserDefaults.standard.bool(forKey: promptCompletedKey)
  }

  static func canAccessRepository(at path: String) -> Bool {
    let expanded = standardized(path)
    var isDirectory: ObjCBool = false
    guard FileManager.default.fileExists(atPath: expanded, isDirectory: &isDirectory), isDirectory.boolValue else {
      return false
    }
    if FileManager.default.isReadableFile(atPath: expanded) { return true }
    return (try? FileManager.default.contentsOfDirectory(atPath: expanded)) != nil
  }

  /// Вызывать при нажатии на строку — не во время drag, чтобы не ломать NSDraggingSession.
  @MainActor
  static func prepareForDragIfNeeded(to repositoryPath: String) async -> Bool {
    if canAccessRepository(at: repositoryPath), !hasCompletedAccessPrompt {
      // Уже читаем без панели — помечаем, чтобы не спрашивать зря.
      UserDefaults.standard.set(true, forKey: promptCompletedKey)
      return true
    }
    if hasCompletedAccessPrompt {
      return beginScopedAccessIfNeeded(for: repositoryPath) || canAccessRepository(at: repositoryPath)
    }
    return await requestFolderAccess(for: repositoryPath)
  }

  static func isPreparedForDrag(to repositoryPath: String) -> Bool {
    if canAccessRepository(at: repositoryPath) { return true }
    return hasCompletedAccessPrompt && hasBookmarkCovering(repositoryPath)
  }

  private static func hasBookmarkCovering(_ repositoryPath: String) -> Bool {
    let expanded = standardized(repositoryPath)
    guard let data = UserDefaults.standard.data(forKey: folderBookmarkKey) else { return false }
    var isStale = false
    guard
      let url = try? URL(
        resolvingBookmarkData: data,
        options: .withSecurityScope,
        relativeTo: nil,
        bookmarkDataIsStale: &isStale
      )
    else { return false }
    return path(url.path, encompasses: expanded)
  }

  @MainActor
  static func beginAccessForActiveDrag(repositoryPath: String) {
    if hasCompletedAccessPrompt {
      _ = beginScopedAccessIfNeeded(for: repositoryPath)
    }
  }

  /// URL папки для SwiftUI `onDrag` / pasteboard file URL.
  @MainActor
  static func exportFolderURL(for repositoryPath: String) -> URL? {
    let expanded = standardized(repositoryPath)
    var isDirectory: ObjCBool = false
    guard FileManager.default.fileExists(atPath: expanded, isDirectory: &isDirectory), isDirectory.boolValue else {
      return nil
    }
    if hasCompletedAccessPrompt {
      _ = beginScopedAccessIfNeeded(for: expanded)
    }
    beginAccessForActiveDrag(repositoryPath: expanded)
    return URL(fileURLWithPath: expanded, isDirectory: true)
  }

  static func endAccessForActiveDrag() {
    guard isAccessingScopedResource, let scopedURL else { return }
    scopedURL.stopAccessingSecurityScopedResource()
    isAccessingScopedResource = false
    self.scopedURL = nil
  }

  // MARK: - Private

  @MainActor
  private static func requestFolderAccess(for repositoryPath: String) async -> Bool {
    let language = AppLanguageStore.shared.language
    let panel = NSOpenPanel()
    panel.title = L10n.string(.dragAccessPanelTitle, language: language)
    panel.message = L10n.string(.dragAccessPanelMessage, language: language)
    panel.prompt = L10n.string(.dragAccessPanelPrompt, language: language)
    panel.canChooseFiles = false
    panel.canChooseDirectories = true
    panel.allowsMultipleSelection = false
    panel.canCreateDirectories = false
    panel.treatsFilePackagesAsDirectories = true

    let expanded = standardized(repositoryPath)
    let directory = URL(fileURLWithPath: expanded, isDirectory: true)
    panel.directoryURL = directory.deletingLastPathComponent()
    panel.nameFieldStringValue = directory.lastPathComponent

    let response = await panel.begin()
    guard response == .OK, let selected = panel.url else { return false }
    let selectedPath = selected.resolvingSymlinksInPath().path
    guard path(selectedPath, encompasses: expanded) else { return false }

    saveFolderBookmark(selected.resolvingSymlinksInPath())
    UserDefaults.standard.set(true, forKey: promptCompletedKey)
    return beginScopedAccessIfNeeded(for: repositoryPath) || canAccessRepository(at: repositoryPath)
  }

  private static func beginScopedAccessIfNeeded(for repositoryPath: String) -> Bool {
    let expanded = standardized(repositoryPath)
    guard let data = UserDefaults.standard.data(forKey: folderBookmarkKey) else {
      return canAccessRepository(at: expanded)
    }

    var isStale = false
    guard
      let url = try? URL(
        resolvingBookmarkData: data,
        options: .withSecurityScope,
        relativeTo: nil,
        bookmarkDataIsStale: &isStale
      )
    else {
      return canAccessRepository(at: expanded)
    }

    if isStale, let refreshed = try? url.bookmarkData(
      options: .withSecurityScope,
      includingResourceValuesForKeys: nil,
      relativeTo: nil
    ) {
      UserDefaults.standard.set(refreshed, forKey: folderBookmarkKey)
    }

    guard path(url.path, encompasses: expanded) else {
      return canAccessRepository(at: expanded)
    }

    if isAccessingScopedResource {
      return true
    }

    guard url.startAccessingSecurityScopedResource() else {
      return canAccessRepository(at: expanded)
    }

    scopedURL = url
    isAccessingScopedResource = true
    return true
  }

  private static func saveFolderBookmark(_ url: URL) {
    guard
      let data = try? url.bookmarkData(
        options: .withSecurityScope,
        includingResourceValuesForKeys: nil,
        relativeTo: nil
      )
    else { return }
    UserDefaults.standard.set(data, forKey: folderBookmarkKey)
  }

  private static func standardized(_ path: String) -> String {
    NSString(string: path).expandingTildeInPath
  }

  /// `container` совпадает с `path` или является его родителем.
  private static func path(_ container: String, encompasses path: String) -> Bool {
    let root = NSString(string: container).standardizingPath
    let target = NSString(string: path).standardizingPath
    if root == target { return true }
    return target.hasPrefix(root + "/")
  }
}