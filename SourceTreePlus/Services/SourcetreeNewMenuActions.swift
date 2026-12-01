import AppKit
import Foundation

enum SourceTreeNewMenuCopy {
  static func cloneFromURL(_ language: AppLanguage) -> String { L10n.string(.newMenuCloneFromURL, language: language) }
  static func createRemoteRepository(_ language: AppLanguage) -> String { L10n.string(.newMenuCreateRemoteRepository, language: language) }
  static func addExistingLocalRepository(_ language: AppLanguage) -> String { L10n.string(.newMenuAddExistingLocal, language: language) }
  static func createLocalRepository(_ language: AppLanguage) -> String { L10n.string(.newMenuCreateLocal, language: language) }
  static func scanDirectory(_ language: AppLanguage) -> String { L10n.string(.newMenuScanDirectory, language: language) }
  static func newRepositoryGroup(_ language: AppLanguage) -> String { L10n.string(.newMenuNewRepositoryGroup, language: language) }
}

@MainActor
enum SourcetreeNewMenuActions {
  private static var lang: AppLanguage { AppLanguageStore.shared.language }

  static func cloneFromURL() {
    Task {
      guard let urlString = await promptTextField(
        title: SourceTreeNewMenuCopy.cloneFromURL(lang),
        message: L10n.string(.promptCloneURLMessage, language: lang),
        placeholder: "https://github.com/org/repo.git"
      ) else { return }

      let trimmed = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
      guard !trimmed.isEmpty else { return }

      if let deepLink = cloneDeepLink(for: trimmed) {
        NSWorkspace.shared.open(deepLink)
      } else {
        SourcetreeLauncher.launchApplication()
      }
    }
  }

  static func createRemoteRepository() {
    SourcetreeLauncher.launchApplication()
  }

  static func addExistingLocalRepository(store: SidecarStore) {
    Task {
      guard let directory = await pickDirectory(
        prompt: L10n.string(.openPanelAdd, language: lang),
        message: L10n.string(.promptPickLocalRepo, language: lang)
      ) else { return }
      SourcetreeLauncher.openRepository(at: directory.path)
      store.refreshFromSourceTree()
      store.reload()
    }
  }

  static func createLocalRepository(store: SidecarStore) {
    Task {
      guard
        let parent = await pickDirectory(
          prompt: L10n.string(.openPanelChoose, language: lang),
          message: L10n.string(.promptPickCreateRepoParent, language: lang)
        ),
        let name = await promptTextField(
          title: SourceTreeNewMenuCopy.createLocalRepository(lang),
          message: L10n.string(.promptNewRepoFolderName, language: lang),
          placeholder: "my-repo"
        )
      else { return }

      let folderName = name.trimmingCharacters(in: .whitespacesAndNewlines)
      guard !folderName.isEmpty else { return }

      let repoURL = parent.appendingPathComponent(folderName, isDirectory: true)
      guard !FileManager.default.fileExists(atPath: repoURL.path) else { return }

      do {
        try FileManager.default.createDirectory(at: repoURL, withIntermediateDirectories: false)
        runGit(arguments: ["init"], in: repoURL.path)
        SourcetreeLauncher.openRepository(at: repoURL.path)
        store.refreshFromSourceTree()
        store.reload()
      } catch {
        presentError(L10n.format(.promptCreateFolderFailed, language: lang, error.localizedDescription))
      }
    }
  }

  static func scanDirectory() {
    Task {
      guard let directory = await pickDirectory(
        prompt: L10n.string(.openPanelScan, language: lang),
        message: L10n.string(.promptScanDirectory, language: lang)
      ) else { return }
      _ = directory
      SourcetreeLauncher.launchApplication()
    }
  }

  static func newRepositoryGroup(store: SidecarStore) {
    _ = store
    SourcetreeLauncher.launchApplication()
  }

  private static func cloneDeepLink(for urlString: String) -> URL? {
    let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-._~:/?#[]@!$&'()*+,;=%"))
    guard let encoded = urlString.addingPercentEncoding(withAllowedCharacters: allowed) else { return nil }
    return URL(string: "sourcetree://cloneRepo/\(encoded)")
  }

  private static func pickDirectory(prompt: String, message: String) async -> URL? {
    let panel = NSOpenPanel()
    panel.title = AppBranding.name
    panel.message = message
    panel.prompt = prompt
    panel.canChooseFiles = false
    panel.canChooseDirectories = true
    panel.allowsMultipleSelection = false
    panel.canCreateDirectories = false
    guard await panel.begin() == .OK, let url = panel.url else { return nil }
    return url
  }

  private static func promptTextField(title: String, message: String, placeholder: String) async -> String? {
    let language = lang
    return await withCheckedContinuation { continuation in
      let alert = NSAlert()
      alert.messageText = title
      alert.informativeText = message
      alert.alertStyle = .informational
      let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 300, height: 24))
      field.placeholderString = placeholder
      alert.accessoryView = field
      alert.addButton(withTitle: L10n.string(.alertOK, language: language))
      alert.addButton(withTitle: L10n.string(.alertCancel, language: language))
      guard alert.runModal() == .alertFirstButtonReturn else {
        continuation.resume(returning: nil)
        return
      }
      let value = field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
      continuation.resume(returning: value.isEmpty ? nil : value)
    }
  }

  private static func runGit(arguments: [String], in repoPath: String) {
    let task = Process()
    task.executableURL = URL(fileURLWithPath: "/usr/bin/git")
    task.arguments = ["-C", repoPath] + arguments
    try? task.run()
    task.waitUntilExit()
  }

  private static func presentError(_ message: String) {
    let alert = NSAlert()
    alert.messageText = AppBranding.name
    alert.informativeText = message
    alert.alertStyle = .warning
    alert.runModal()
  }
}