import AppKit
import SwiftUI

/// Кнопка действий в строке списка — AppKit, чтобы цвет не сбрасывался `NSTableView`.
struct BookmarkActionsMenuButton: NSViewRepresentable {
  let path: String
  let onShowInFinder: (String) -> Void
  let onCopyPath: (String) -> Void

  func makeNSView(context: Context) -> ActionsMenuButtonHost {
    let host = ActionsMenuButtonHost()
    host.setContentHuggingPriority(.defaultLow, for: .horizontal)
    host.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
    host.configure(path: path, onShowInFinder: onShowInFinder, onCopyPath: onCopyPath)
    return host
  }

  func updateNSView(_ nsView: ActionsMenuButtonHost, context: Context) {
    nsView.configure(path: path, onShowInFinder: onShowInFinder, onCopyPath: onCopyPath)
  }
}

@MainActor
final class ActionsMenuButtonHost: NSView {
  private let button = NSButton()
  private var path = ""
  private var onShowInFinder: ((String) -> Void)?
  private var onCopyPath: ((String) -> Void)?

  override var intrinsicContentSize: NSSize { NSSize(width: NSView.noIntrinsicMetric, height: 22) }

  override init(frame frameRect: NSRect) {
    super.init(frame: frameRect)
    wantsLayer = true

    button.isBordered = false
    button.bezelStyle = .inline
    button.imagePosition = .imageOnly
    button.target = self
    button.action = #selector(openMenu)
    button.setButtonType(.momentaryChange)
    button.showsBorderOnlyWhileMouseInside = false
    button.translatesAutoresizingMaskIntoConstraints = false
    applyIconAppearance()

    addSubview(button)
    NSLayoutConstraint.activate([
      button.trailingAnchor.constraint(equalTo: trailingAnchor),
      button.centerYAnchor.constraint(equalTo: centerYAnchor),
      button.widthAnchor.constraint(equalToConstant: 22),
      button.heightAnchor.constraint(equalToConstant: 22),
    ])
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    nil
  }

  func configure(
    path: String,
    onShowInFinder: @escaping (String) -> Void,
    onCopyPath: @escaping (String) -> Void
  ) {
    self.path = path
    self.onShowInFinder = onShowInFinder
    self.onCopyPath = onCopyPath
    rebuildMenu()
    applyIconAppearance()
  }

  private func applyIconAppearance() {
    let config = NSImage.SymbolConfiguration(pointSize: 14, weight: .medium)
    let image = NSImage(systemSymbolName: "ellipsis.circle.fill", accessibilityDescription: "Действия")?
      .withSymbolConfiguration(config)
    button.image = image
    button.imageScaling = .scaleProportionallyDown
    button.contentTintColor = NSColor(white: 0.93, alpha: 0.92)
  }

  private func rebuildMenu() {
    let menu = NSMenu()

    let finder = NSMenuItem(title: "Показать в Finder", action: #selector(showFinder), keyEquivalent: "")
    finder.target = self
    menu.addItem(finder)

    let copy = NSMenuItem(title: "Скопировать путь", action: #selector(copyPath), keyEquivalent: "")
    copy.target = self
    menu.addItem(copy)

    button.menu = menu
  }

  @objc private func openMenu() {
    guard let menu = button.menu else { return }
    let anchor = NSPoint(x: bounds.midX, y: bounds.minY - 2)
    menu.popUp(positioning: nil, at: anchor, in: self)
  }

  @objc private func showFinder() {
    onShowInFinder?(path)
  }

  @objc private func copyPath() {
    onCopyPath?(path)
  }
}