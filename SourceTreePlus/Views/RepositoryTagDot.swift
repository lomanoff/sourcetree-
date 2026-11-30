import SwiftUI

struct RepositoryTagDot: View {
  let color: RepositoryTagColor

  var body: some View {
    Circle()
      .fill(color.swiftUIColor)
      .frame(width: 7, height: 7)
      .overlay {
        Circle().stroke(Color.primary.opacity(0.16), lineWidth: 0.35)
      }
  }
}