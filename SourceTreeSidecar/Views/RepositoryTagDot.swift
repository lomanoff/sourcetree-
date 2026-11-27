import SwiftUI

struct RepositoryTagDot: View {
  let color: RepositoryTagColor

  var body: some View {
    Circle()
      .fill(color.swiftUIColor)
      .frame(width: 9, height: 9)
      .overlay {
        Circle().stroke(Color.primary.opacity(0.18), lineWidth: 0.5)
      }
      .shadow(color: .black.opacity(0.12), radius: 0.5, y: 0.5)
  }
}