import AppKit
import SwiftUI

struct ContentView: View {
  @ObservedObject var store: SidecarStore
  @State private var showsDockingSettings = false

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      header
      glassDivider
      if let error = store.errorMessage {
        errorBanner(error)
      }
      treeList
      glassDivider
      footer
    }
    .frame(minWidth: 260, minHeight: 360)
    .onAppear {
      store.reload()
      store.refreshSourcetreeAvailability()
    }
  }

  private var glassDivider: some View {
    Rectangle()
      .fill(
        LinearGradient(
          colors: [Color.white.opacity(0.35), Color.white.opacity(0.05)],
          startPoint: .leading,
          endPoint: .trailing
        )
      )
      .frame(height: 0.5)
      .padding(.horizontal, 12)
  }

  private var header: some View {
    HStack(spacing: 10) {
      Image(systemName: "arrow.triangle.branch")
        .font(.system(size: 15, weight: .semibold))
        .symbolRenderingMode(.hierarchical)
        .foregroundStyle(Color.accentColor)

      VStack(alignment: .leading, spacing: 2) {
        Text("SourceTree Sidecar")
          .font(.system(size: 14, weight: .semibold))
        Text("\(store.repositoryCount) репозиториев")
          .font(.caption2)
          .foregroundStyle(.secondary)
      }

      Spacer(minLength: 4)

      HStack(spacing: 6) {
        Button { store.reload() } label: {
          Image(systemName: "arrow.clockwise")
            .font(.system(size: 13, weight: .medium))
            .frame(width: 28, height: 28)
        }
        .buttonStyle(GlassIconButtonStyle())
        .help("Обновить из browser.plist")

        Button { showsDockingSettings.toggle() } label: {
          Image(systemName: "gearshape")
            .font(.system(size: 13, weight: .medium))
            .frame(width: 28, height: 28)
            .overlay(alignment: .topTrailing) {
              if store.stickToSourcetree || !store.stickPermissionMissing.isEmpty {
                Circle()
                  .fill(Color.accentColor)
                  .frame(width: 7, height: 7)
                  .offset(x: 2, y: -2)
              }
            }
        }
        .buttonStyle(GlassIconButtonStyle())
        .help("Настройки привязки к Sourcetree")
        .popover(isPresented: $showsDockingSettings, arrowEdge: .top) {
          DockingSettingsPopover(store: store)
        }
      }
    }
    .padding(.horizontal, 14)
    .padding(.top, 12)
    .padding(.bottom, 10)
  }

  private func errorBanner(_ message: String) -> some View {
    HStack(alignment: .top, spacing: 8) {
      Image(systemName: "exclamationmark.triangle.fill")
        .foregroundStyle(.orange)
      Text(message)
        .font(.caption)
        .foregroundStyle(.secondary)
    }
    .padding(.horizontal, 12)
    .padding(.vertical, 10)
    .frame(maxWidth: .infinity, alignment: .leading)
    .sidecarGlassCapsule()
    .padding(.horizontal, 12)
    .padding(.vertical, 6)
  }

  private var treeList: some View {
    Group {
      if store.isLoading {
        ProgressView().controlSize(.small).frame(maxWidth: .infinity, maxHeight: .infinity)
      } else if store.filteredRoots.isEmpty {
        ContentUnavailableView("Нет закладок", systemImage: "tray")
          .symbolRenderingMode(.hierarchical)
      } else {
        List {
          ForEach(store.filteredRoots) { root in
            BookmarkOutlineRow(item: root, store: store)
              .listRowBackground(Color.clear)
              .listRowSeparator(.hidden)
          }
        }
        .listStyle(.sidebar)
        .scrollContentBackground(.hidden)
      }
    }
    .padding(.horizontal, 6)
  }

  private var footer: some View {
    VStack(alignment: .leading, spacing: 10) {
      HStack(spacing: 8) {
        Image(systemName: "magnifyingglass")
          .foregroundStyle(.secondary)
          .font(.caption)
        TextField("Поиск", text: $store.searchText)
          .textFieldStyle(.plain)
          .font(.system(size: 13))
      }
      .padding(.horizontal, 10)
      .padding(.vertical, 8)
      .sidecarGlassCapsule()
    }
    .padding(.horizontal, 14)
    .padding(.vertical, 12)
  }
}

private struct DockingSettingsPopover: View {
  @ObservedObject var store: SidecarStore

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      Text("Настройки")
        .font(.system(size: 13, weight: .semibold))

      StickDockingSection(store: store)
    }
    .padding(14)
    .frame(width: 308)
    .onAppear { store.refreshStickPermissions() }
  }
}

private struct GlassIconButtonStyle: ButtonStyle {
  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .foregroundStyle(.primary)
      .background {
        Circle()
          .fill(Color.white.opacity(configuration.isPressed ? 0.08 : 0.14))
      }
      .overlay {
        Circle().stroke(Color.white.opacity(0.22), lineWidth: 0.5)
      }
      .scaleEffect(configuration.isPressed ? 0.94 : 1)
  }
}

private struct BookmarkOutlineRow: View {
  let item: BookmarkItem
  @ObservedObject var store: SidecarStore

  var body: some View {
    if item.isRepository, let path = item.path {
      HStack(spacing: 6) {
        Label(item.name, systemImage: "externaldrive.fill")
          .font(.system(size: 12))
          .lineLimit(1)
        Spacer(minLength: 0)
        Menu {
          Button("Finder") { store.openInFinder(path) }
          Button("Скопировать путь") {
            NSPasteboard.general.setString(path, forType: .string)
          }
        } label: {
          Image(systemName: "ellipsis.circle")
            .foregroundStyle(.secondary)
        }
        .menuStyle(.borderlessButton)
        .frame(width: 18)
      }
      .padding(.vertical, 2)
    } else {
      DisclosureGroup {
        ForEach(item.children) { child in
          BookmarkOutlineRow(item: child, store: store)
        }
      } label: {
        Label(item.name, systemImage: "folder.fill")
          .font(.system(size: 12, weight: .medium))
          .symbolRenderingMode(.hierarchical)
          .foregroundStyle(Color.accentColor.opacity(0.9))
      }
    }
  }
}