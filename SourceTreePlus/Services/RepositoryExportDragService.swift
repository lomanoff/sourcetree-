import AppKit
import Foundation

/// Единый сервис: drag папки репозитория **наружу** (Xcode, Finder, …) для избранного, закладок и списка по тегов.
@MainActor
enum RepositoryExportDragService {
  enum Chrome {
    static let leadingStripWidth: CGFloat = 52
    static let distanceThreshold: CGFloat = 4
  }

  private static var localMouseUpMonitor: Any?
  private static var globalMouseUpMonitor: Any?

  // MARK: - Session (не путать с reorder / drop внутри списка)

  static func beginExportDragSession(notifying store: SidecarStore) {
    store.setRepositoryExportDragInProgress(true)
    installMouseUpMonitorsIfNeeded(store: store)
  }

  static func endExportDragSession(notifying store: SidecarStore) {
    guard store.isRepositoryExportDragInProgress else { return }
    store.setRepositoryExportDragInProgress(false)
    removeMouseUpMonitors()
    RepositoryDragAccess.endAccessForActiveDrag()
  }

  // MARK: - Access

  static func prepareExportIfNeeded(for repositoryPath: String) async {
    _ = await RepositoryDragAccess.prepareForDragIfNeeded(to: repositoryPath)
  }

  static func isReadyToExport(path: String) -> Bool {
    RepositoryDragAccess.isPreparedForDrag(to: path)
  }

  // MARK: - Drag session (AppKit)

  @discardableResult
  static func startDraggingFolder(
    at fileURL: URL,
    from view: NSView & NSDraggingSource,
    event: NSEvent,
    store: SidecarStore
  ) -> NSDraggingSession {
    RepositoryDragAccess.beginAccessForActiveDrag(repositoryPath: fileURL.path)
    beginExportDragSession(notifying: store)

    let item = NSDraggingItem(pasteboardWriter: fileURL as NSURL)
    let icon = NSWorkspace.shared.icon(forFile: fileURL.path)
    let imageSize = NSSize(width: 32, height: 32)
    item.setDraggingFrame(
      NSRect(
        x: view.bounds.midX - imageSize.width / 2,
        y: view.bounds.midY - imageSize.height / 2,
        width: imageSize.width,
        height: imageSize.height
      ),
      contents: nil
    )
    item.imageComponentsProvider = {
      let component = NSDraggingImageComponent(key: .icon)
      component.contents = icon
      component.frame = NSRect(origin: .zero, size: imageSize)
      return [component]
    }
    return view.beginDraggingSession(with: [item], event: event, source: view)
  }

  static func draggingSessionEnded(notifying store: SidecarStore) {
    endExportDragSession(notifying: store)
  }

  // MARK: - Monitors

  private static func installMouseUpMonitorsIfNeeded(store: SidecarStore) {
    if localMouseUpMonitor == nil {
      localMouseUpMonitor = NSEvent.addLocalMonitorForEvents(matching: .leftMouseUp) { [weak store] event in
        guard let store else { return event }
        endExportDragSession(notifying: store)
        return event
      }
    }
    if globalMouseUpMonitor == nil {
      globalMouseUpMonitor = NSEvent.addGlobalMonitorForEvents(matching: .leftMouseUp) { [weak store] _ in
        Task { @MainActor in
          guard let store else { return }
          endExportDragSession(notifying: store)
        }
      }
    }
  }

  private static func removeMouseUpMonitors() {
    if let localMouseUpMonitor {
      NSEvent.removeMonitor(localMouseUpMonitor)
      self.localMouseUpMonitor = nil
    }
    if let globalMouseUpMonitor {
      NSEvent.removeMonitor(globalMouseUpMonitor)
      self.globalMouseUpMonitor = nil
    }
  }
}