import SwiftUI

/// Подсветка цели drop — группировка в избранном (drop на строку).
struct BookmarkListDropTargetOverlay: View {
  var isTargeted: Bool

  var body: some View {
    Group {
      if isTargeted {
        RoundedRectangle(cornerRadius: 6, style: .continuous)
          .strokeBorder(Color.accentColor.opacity(0.85), lineWidth: 1.5)
          .padding(.horizontal, -4)
          .padding(.vertical, -2)
          .allowsHitTesting(false)
      }
    }
  }
}

/// Линия вставки между строками (как reorder в `List`).
enum BookmarkListInsertionEdge {
  case beforeRow
  case afterRow
}

struct BookmarkListInsertionLineOverlay: View {
  let edge: BookmarkListInsertionEdge

  var body: some View {
    VStack(spacing: 0) {
      if edge == .beforeRow {
        insertionLine
        Spacer(minLength: 0)
      } else {
        Spacer(minLength: 0)
        insertionLine
      }
    }
    .allowsHitTesting(false)
  }

  private var insertionLine: some View {
    RoundedRectangle(cornerRadius: 1, style: .continuous)
      .fill(Color.accentColor)
      .frame(height: 2)
      .shadow(color: Color.accentColor.opacity(0.45), radius: 2, y: 0)
      .padding(.horizontal, 2)
  }
}

enum BookmarkListDropSpring {
  static let reorder = Animation.spring(response: 0.32, dampingFraction: 0.86)
}