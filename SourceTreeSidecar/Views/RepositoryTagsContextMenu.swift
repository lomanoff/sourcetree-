import AppKit

final class RepositoryTagToken: NSObject {
  let tag: RepositoryTagColor?
  init(_ tag: RepositoryTagColor?) { self.tag = tag }
}

enum RepositoryTagsContextMenu {
  @MainActor
  static func appendTagSubmenu(
    to menu: NSMenu,
    handler: BookmarkRepositoryMenuActions,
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
    handler: BookmarkRepositoryMenuActions
  ) -> NSMenuItem {
    let item = NSMenuItem()
    item.title = title
    item.target = handler
    item.action = #selector(BookmarkRepositoryMenuActions.setRepositoryTag(_:))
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

  init(title: String, icon: NSImage, showsCheckmark: Bool) {
    super.init(frame: NSRect(x: 0, y: 0, width: Self.menuWidth, height: Self.rowHeight))

    let imageView = NSImageView(frame: NSRect(x: 10, y: (Self.rowHeight - 16) / 2, width: 16, height: 16))
    imageView.image = icon
    imageView.imageScaling = .scaleProportionallyDown
    addSubview(imageView)

    let checkWidth: CGFloat = showsCheckmark ? 18 : 0
    let titleX: CGFloat = 32
    let trailingPad: CGFloat = 10

    let titleField = NSTextField(labelWithString: title)
    titleField.font = NSFont.menuFont(ofSize: NSFont.systemFontSize)
    titleField.lineBreakMode = .byTruncatingTail
    titleField.maximumNumberOfLines = 1
    titleField.frame = NSRect(
      x: titleX,
      y: 0,
      width: Self.menuWidth - titleX - trailingPad - checkWidth,
      height: Self.rowHeight
    )
    addSubview(titleField)

    if showsCheckmark {
      let check = NSTextField(labelWithString: "✓")
      check.font = NSFont.menuFont(ofSize: NSFont.systemFontSize)
      check.textColor = .secondaryLabelColor
      check.alignment = .right
      check.frame = NSRect(
        x: Self.menuWidth - trailingPad - checkWidth,
        y: 0,
        width: checkWidth,
        height: Self.rowHeight
      )
      addSubview(check)
    }
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { nil }
}