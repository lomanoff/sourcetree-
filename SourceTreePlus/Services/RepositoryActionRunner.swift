import AppKit
import Foundation
import Quartz

@MainActor
enum RepositoryActionRunner {
  static func quickLook(path: String) {
    let expanded = NSString(string: path).expandingTildeInPath
    guard FileManager.default.fileExists(atPath: expanded) else { return }
    QuickLookPreview.present(path: expanded)
  }

  static func openInTerminal(path: String) {
    let expanded = NSString(string: path).expandingTildeInPath
    guard FileManager.default.fileExists(atPath: expanded) else { return }
    let escaped = expanded.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
    let script = """
    tell application "Terminal"
      activate
      if (count of windows) is 0 then
        do script "cd \\"\(escaped)\\" && clear"
      else
        do script "cd \\"\(escaped)\\" && clear" in front window
      end if
    end tell
    """
    guard let appleScript = NSAppleScript(source: script) else { return }
    var error: NSDictionary?
    appleScript.executeAndReturnError(&error)
  }

  static func viewRemote(path: String) {
    let expanded = NSString(string: path).expandingTildeInPath
    guard let remote = gitOutput(repoPath: expanded, arguments: ["remote", "get-url", "origin"]),
          !remote.isEmpty
    else {
      let language = AppLanguageStore.shared.language
      presentAlert(
        title: L10n.string(.repoMenuViewRemote, language: language),
        message: L10n.string(.viewRemoteNoOrigin, language: language)
      )
      return
    }
    NSPasteboard.general.clearContents()
    NSPasteboard.general.setString(remote, forType: .string)
    if let url = URL(string: remote), remote.hasPrefix("http") {
      NSWorkspace.shared.open(url)
    } else {
      presentAlert(title: "View Remote", message: remote)
    }
  }

  static func refreshAvatar(path: String) {
    _ = path
    let cacheRoot = FileManager.default.homeDirectoryForCurrentUser
      .appendingPathComponent("Library/Application Support/SourceTree/ImageCache", isDirectory: true)
    try? FileManager.default.removeItem(at: cacheRoot.appendingPathComponent("RepoAvatarURLCache", isDirectory: true))
    try? FileManager.default.createDirectory(at: cacheRoot.appendingPathComponent("RepoAvatarURLCache"), withIntermediateDirectories: true)
    SourcetreeLauncher.openRepository(at: path)
  }

  static func runCustomAction(_ action: SourceTreeCustomAction, repositoryPath: String) {
    let repo = NSString(string: repositoryPath).expandingTildeInPath
    let target = NSString(string: action.targetPath).expandingTildeInPath
    guard FileManager.default.fileExists(atPath: target) else { return }

    let task = Process()
    let scriptArgument = paramsArgument(action.parameters, repo: repo)
    var env = ProcessInfo.processInfo.environment
    env["REPO"] = repo
    env["FILE"] = repo
    env["PATH"] = env["PATH"] ?? "/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
    task.environment = env
    task.currentDirectoryURL = URL(fileURLWithPath: repo, isDirectory: true)

    if target.hasSuffix(".sh") || target.hasSuffix(".py") || FileManager.default.isExecutableFile(atPath: target) {
      if target.hasSuffix(".sh") || !FileManager.default.isExecutableFile(atPath: target) {
        task.executableURL = URL(fileURLWithPath: "/bin/bash")
        task.arguments = [target, scriptArgument]
      } else {
        task.executableURL = URL(fileURLWithPath: target)
        task.arguments = [scriptArgument]
      }
    } else {
      task.executableURL = URL(fileURLWithPath: "/bin/bash")
      task.arguments = ["-lc", action.parameters.isEmpty ? target : "\(target) \(shellEscape(scriptArgument))"]
    }

    let out = Pipe()
    task.standardOutput = out
    task.standardError = out
    do {
      try task.run()
    } catch {
      return
    }
    task.waitUntilExit()

    let data = out.fileHandleForReading.readDataToEndOfFile()
    let log = String(data: data, encoding: .utf8) ?? ""
    if !log.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
      presentAlert(title: action.name, message: log)
    }
  }

  private static func paramsArgument(_ param: String, repo: String) -> String {
    if param == "$REPO" || param.isEmpty { return repo }
    return param.replacingOccurrences(of: "$REPO", with: repo)
  }

  private static func shellEscape(_ value: String) -> String {
    "'" + value.replacingOccurrences(of: "'", with: "'\\''") + "'"
  }

  static func runGitCommand(path: String, command: RepositoryGitCommand, title: String) {
    let expanded = NSString(string: path).expandingTildeInPath
    guard command != .commit else {
      SourcetreeLauncher.openRepository(at: path)
      return
    }
    guard let arguments = command.gitArguments else { return }
    runGitShowingOutput(repoPath: expanded, arguments: arguments, title: title)
  }

  static func runGitShowingOutput(repoPath: String, arguments: [String], title: String) {
    let task = Process()
    task.executableURL = URL(fileURLWithPath: "/usr/bin/git")
    task.arguments = ["-C", repoPath] + arguments
    task.currentDirectoryURL = URL(fileURLWithPath: repoPath, isDirectory: true)
    let pipe = Pipe()
    task.standardOutput = pipe
    task.standardError = pipe
    do {
      try task.run()
    } catch {
      presentAlert(title: title, message: error.localizedDescription)
      return
    }
    task.waitUntilExit()
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    let log = String(data: data, encoding: .utf8) ?? ""
    if task.terminationStatus != 0 {
      presentAlert(
        title: title,
        message: log.isEmpty
          ? L10n.string(.detailGitFailed, language: AppLanguageStore.shared.language)
          : log
      )
    } else if !log.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
      presentAlert(title: title, message: log)
    }
  }

  private static func gitOutput(repoPath: String, arguments: [String]) -> String? {
    let task = Process()
    task.executableURL = URL(fileURLWithPath: "/usr/bin/git")
    task.arguments = ["-C", repoPath] + arguments
    task.currentDirectoryURL = URL(fileURLWithPath: repoPath, isDirectory: true)
    let pipe = Pipe()
    task.standardOutput = pipe
    task.standardError = Pipe()
    do {
      try task.run()
    } catch {
      return nil
    }
    task.waitUntilExit()
    guard task.terminationStatus == 0 else { return nil }
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    return String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines)
  }

  private static func presentAlert(title: String, message: String) {
    let alert = NSAlert()
    alert.messageText = title
    alert.informativeText = message
    alert.alertStyle = .informational
    alert.runModal()
  }
}

@MainActor
private final class QuickLookPreview: NSObject, QLPreviewPanelDataSource {
  static let shared = QuickLookPreview()

  private var url: URL?

  static func present(path: String) {
    shared.url = URL(fileURLWithPath: path, isDirectory: true)
    guard let panel = QLPreviewPanel.shared() else { return }
    panel.dataSource = shared
    panel.makeKeyAndOrderFront(nil)
  }

  nonisolated func numberOfPreviewItems(in panel: QLPreviewPanel!) -> Int {
    MainActor.assumeIsolated {
      url == nil ? 0 : 1
    }
  }

  nonisolated func previewPanel(_ panel: QLPreviewPanel!, previewItemAt index: Int) -> QLPreviewItem! {
    MainActor.assumeIsolated {
      url as QLPreviewItem?
    }
  }
}