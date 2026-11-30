import SwiftUI

enum SidecarGlass {
  static let cornerRadius: CGFloat = 22
}

extension View {
  /// Оболочка панели: Liquid Glass на macOS 26+, material на более старых системах.
  @ViewBuilder
  func sidecarGlassShell() -> some View {
    let shape = RoundedRectangle(cornerRadius: SidecarGlass.cornerRadius, style: .continuous)

    if #available(macOS 26.0, *) {
      self
        .background {
          shape.fill(.regularMaterial.opacity(0.92))
        }
        .glassEffect(.regular, in: shape)
        .overlay {
          shape.stroke(
            LinearGradient(
              colors: [
                Color.white.opacity(0.55),
                Color.white.opacity(0.12),
                Color.white.opacity(0.25),
              ],
              startPoint: .topLeading,
              endPoint: .bottomTrailing
            ),
            lineWidth: 0.75
          )
        }
        .shadow(color: .black.opacity(0.22), radius: 28, y: 14)
    } else {
      self
        .background(shape.fill(.ultraThinMaterial))
        .overlay(shape.stroke(Color.white.opacity(0.22), lineWidth: 0.5))
        .shadow(color: .black.opacity(0.16), radius: 22, y: 10)
    }
  }

  /// Внутренние «стеклянные» капсулы (поиск, баннеры).
  func sidecarGlassCapsule() -> some View {
    modifier(GlassCapsuleModifier())
  }
}

private struct GlassCapsuleModifier: ViewModifier {
  func body(content: Content) -> some View {
    let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
    if #available(macOS 26.0, *) {
      content
        .glassEffect(.regular, in: shape)
        .overlay(shape.stroke(Color.white.opacity(0.2), lineWidth: 0.5))
    } else {
      content
        .background(shape.fill(.thinMaterial))
        .overlay(shape.stroke(Color.white.opacity(0.15), lineWidth: 0.5))
    }
  }
}

struct SidecarRootView: View {
  @ObservedObject var store: SidecarStore
  @ObservedObject private var languageStore = AppLanguageStore.shared

  var body: some View {
    ContentView(store: store)
      .environmentObject(languageStore)
      .padding(3)
      .sidecarGlassShell()
      .clipShape(RoundedRectangle(cornerRadius: SidecarGlass.cornerRadius, style: .continuous))
  }
}