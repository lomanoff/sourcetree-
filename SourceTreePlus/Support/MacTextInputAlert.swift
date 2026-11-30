import AppKit

enum MacTextInputAlert {
  @MainActor
  static func prompt(
    title: String,
    message: String,
    defaultText: String,
    okTitle: String = "OK",
    cancelTitle: String = "Cancel"
  ) -> String? {
    let alert = NSAlert()
    alert.messageText = title
    alert.informativeText = message
    alert.addButton(withTitle: okTitle)
    alert.addButton(withTitle: cancelTitle)

    let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 240, height: 24))
    field.stringValue = defaultText
    field.placeholderString = defaultText
    alert.accessoryView = field

    guard alert.runModal() == .alertFirstButtonReturn else { return nil }
    let text = field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
    return text.isEmpty ? nil : text
  }
}