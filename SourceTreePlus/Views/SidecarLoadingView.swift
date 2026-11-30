import SwiftUI

struct SidecarLoadingView: View {
  var title: String
  var expands: Bool = true

  var body: some View {
    VStack(spacing: 10) {
      ProgressView()
        .controlSize(.regular)
      Text(title)
        .font(.caption)
        .foregroundStyle(.secondary)
        .multilineTextAlignment(.center)
    }
    .padding(.horizontal, 16)
    .padding(.vertical, expands ? 28 : 16)
    .frame(maxWidth: .infinity, maxHeight: expands ? .infinity : nil)
    .sidecarGlassCapsule()
    .padding(.horizontal, expands ? 20 : 0)
    .accessibilityElement(children: .combine)
    .accessibilityLabel(title)
  }
}