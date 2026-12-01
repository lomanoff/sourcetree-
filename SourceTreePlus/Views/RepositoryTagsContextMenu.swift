import AppKit

final class RepositoryTagToken: NSObject {
  let tag: RepositoryTagColor?
  init(_ tag: RepositoryTagColor?) { self.tag = tag }
}

@MainActor
final class BookmarkTagMenuActions: NSObject {
  private weak var store: SidecarStore?
  private let bookmarkID: String

  init(store: SidecarStore, bookmarkID: String) {
    self.store = store
    self.bookmarkID = bookmarkID
  }

  @objc func setRepositoryTag(_ sender: NSMenuItem) {
    guard let token = sender.representedObject as? RepositoryTagToken else { return }
    store?.setTag(token.tag, for: bookmarkID)
  }

  @objc func showDetails() {
    guard let store else { return }
    if let item = store.bookmark(bookmarkID: bookmarkID), item.isRepository {
      store.selectRepositoryDetail(bookmarkID: bookmarkID)
    } else {
      store.selectBookmarkFolderDetail(bookmarkID: bookmarkID)
    }
  }

  @objc func renameFolder() {
    guard let store else { return }
    guard let folder = store.bookmark(bookmarkID: bookmarkID), !folder.isRepository else { return }
    let language = AppLanguageStore.shared.language
    guard
      let title = MacTextInputAlert.prompt(
        title: L10n.string(.bookmarkFolderRenamePromptTitle, language: language),
        message: "",
        defaultText: folder.name,
        okTitle: L10n.string(.favoriteGroupRenameConfirm, language: language),
        cancelTitle: L10n.string(.favoriteGroupRenameCancel, language: language)
      )
    else { return }
    store.renameBookmarkFolder(bookmarkID: bookmarkID, title: title)
  }
}

enum RepositoryTagsContextMenu {
  @MainActor
  static func appendTagSubmenu(
    to menu: NSMenu,
    handler: NSObject,
    store: SidecarStore,
    bookmarkID: String,
    language: AppLanguage
  ) {
    let submenu = NSMenu()
    let selected = store.tag(for: bookmarkID)
    for color in RepositoryTagColor.allCases {
      submenu.addItem(
        tagItem(
          title: color.localizedName(language: language),
          icon: TagCircleImage.filled(color),
          showsCheckmark: selected == color,
          tag: color,
          handler: handler
        )
      )
    }
    submenu.addItem(.separator())
    let clearTitle = L10n.string(.tagClear, language: language)
    let clear = tagItem(
      title: clearTitle,
      icon: TagCircleImage.empty(),
      showsCheckmark: false,
      tag: nil,
      handler: handler
    )
    clear.isEnabled = store.tag(for: bookmarkID) != nil
    submenu.addItem(clear)

    let parent = NSMenuItem(title: L10n.string(.tagMenu, language: language), action: nil, keyEquivalent: "")
    parent.submenu = submenu
    menu.addItem(parent)
  }

  private static func tagItem(
    title: String,
    icon: NSImage,
    showsCheckmark: Bool,
    tag: RepositoryTagColor?,
    handler: NSObject
  ) -> NSMenuItem {
    let item = NSMenuItem()
    item.title = title
    item.target = handler
    item.action = #selector(BookmarkTagMenuActions.setRepositoryTag(_:))
    item.representedObject = RepositoryTagToken(tag)
    item.view = TagMenuRowView(title: title, icon: icon, showsCheckmark: showsCheckmark)
    return item
  }
}

// MARK: - AppKit tag circles (контекстные подменю не рисуют NSMenuItem.image)

private enum TagCircleImage {
  private static let pointSize: CGFloat = 16

  static func filled(_ color: RepositoryTagColor) -> NSImage {
    rasterize { rect in
      let circle = rect.insetBy(dx: 3, dy: 3)
      color.nsColor.setFill()
      NSBezierPath(ovalIn: circle).fill()
      stroke(circle)
    }
  }

  static func empty() -> NSImage {
    rasterize { rect in
      stroke(rect.insetBy(dx: 3, dy: 3))
    }
  }

  private static func stroke(_ circle: NSRect) {
    NSBezierPath(ovalIn: circle).lineWidth = 0.75
    NSColor(white: 0, alpha: 0.18).setStroke()
    NSBezierPath(ovalIn: circle).stroke()
  }

  private static func rasterize(draw: (NSRect) -> Void) -> NSImage {
    let scale: CGFloat = 2
    let pixels = Int(pointSize * scale)
    guard
      let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: pixels,
        pixelsHigh: pixels,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
      )
    else { return NSImage() }
    rep.size = NSSize(width: pointSize, height: pointSize)

    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    draw(NSRect(x: 0, y: 0, width: pointSize, height: pointSize))
    NSGraphicsContext.restoreGraphicsState()

    let image = NSImage(size: NSSize(width: pointSize, height: pointSize))
    image.addRepresentation(rep)
    image.isTemplate = false
    return image
  }
}

private final class TagMenuRowView: NSView {
  private static let rowHeight: CGFloat = 22
  private static let menuWidth: CGFloat = 172
  private static let iconColumnSize: CGFloat = 16

  private let titleField: NSTextField
  private let checkField: NSTextField?

  init(title: String, icon: NSImage, showsCheckmark: Bool) {
    let font = NSFont.menuFont(ofSize: NSFont.systemFontSize)
    let checkWidth: CGFloat = showsCheckmark ? 18 : 0
    let titleX: CGFloat = 32
    let trailingPad: CGFloat = 10
    let titleWidth = Self.menuWidth - titleX - trailingPad - checkWidth

    titleField = NSTextField(labelWithString: title)
    titleField.font = font
    titleField.lineBreakMode = .byTruncatingTail
    titleField.maximumNumberOfLines = 1
    titleField.frame = Self.centeredTextFrame(x: titleX, width: titleWidth, font: font)
    titleField.refusesFirstResponder = true
    titleField.isEnabled = false
    Self.configureLabelField(titleField)

    if showsCheckmark {
      let check = NSTextField(labelWithString: "✓")
      check.font = font
      check.textColor = .secondaryLabelColor
      check.alignment = .right
      check.frame = Self.centeredTextFrame(
        x: Self.menuWidth - trailingPad - checkWidth,
        width: checkWidth,
        font: font
      )
      check.refusesFirstResponder = true
      check.isEnabled = false
      Self.configureLabelField(check)
      checkField = check
    } else {
      checkField = nil
    }

    super.init(frame: NSRect(x: 0, y: 0, width: Self.menuWidth, height: Self.rowHeight))

    let iconY = (Self.rowHeight - Self.iconColumnSize) / 2
    let imageView = NSImageView(frame: NSRect(x: 10, y: iconY, width: Self.iconColumnSize, height: Self.iconColumnSize))
    imageView.image = icon
    imageView.imageScaling = .scaleProportionallyDown
    addSubview(imageView)
    addSubview(titleField)
    checkField.map { addSubview($0) }

    updateHighlightAppearance()
  }

  override func draw(_ dirtyRect: NSRect) {
    let highlighted = enclosingMenuItem?.isHighlighted == true
    let fill = highlighted ? NSColor.selectedContentBackgroundColor : .clear
    fill.setFill()
    NSBezierPath(roundedRect: bounds.insetBy(dx: 6, dy: 1), xRadius: 4, yRadius: 4).fill()
    updateHighlightAppearance()
  }

  private func updateHighlightAppearance() {
    let highlighted = enclosingMenuItem?.isHighlighted == true
    let enabled = enclosingMenuItem?.isEnabled ?? true
    if highlighted {
      titleField.textColor = .alternateSelectedControlTextColor
      checkField?.textColor = .alternateSelectedControlTextColor
    } else {
      titleField.textColor = enabled ? .labelColor : .secondaryLabelColor
      checkField?.textColor = .secondaryLabelColor
    }
  }

  override func hitTest(_ point: NSPoint) -> NSView? {
    bounds.contains(point) ? self : nil
  }

  override func mouseDown(with event: NSEvent) {
    guard let item = enclosingMenuItem, item.isEnabled, let action = item.action else { return }
    NSApp.sendAction(action, to: item.target, from: item)
    item.menu?.cancelTracking()
  }

  override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
    true
  }

  private static func centeredTextFrame(x: CGFloat, width: CGFloat, font: NSFont) -> NSRect {
    let textHeight = ceil(font.ascender - font.descender + font.leading)
    let y = (rowHeight - textHeight) / 2
    return NSRect(x: x, y: y, width: width, height: textHeight)
  }

  private static func configureLabelField(_ field: NSTextField) {
    field.isBezeled = false
    field.isBordered = false
    field.drawsBackground = false
    field.cell?.wraps = false
    field.cell?.isScrollable = false
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { nil }
}