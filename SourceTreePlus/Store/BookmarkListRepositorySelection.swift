import Foundation

extension SidecarStore {
  @MainActor
  func orderedVisibleRepositoryBookmarkIDs() -> [String] {
    if isSearchActive {
      return BookmarkTreeSupport.depthFirst(searchResults)
        .filter(\.isRepository)
        .map(\.id)
    }

    if favoritesLayout == .byTag {
      return tagGroupedSections.flatMap(\.bookmarkIDs)
    }

    var ordered = FavoriteListEditor.repositoryIDsInOrder(favoriteList)
    let treeIDs = BookmarkTreeSupport.depthFirst(browseRoots)
      .filter(\.isRepository)
      .map(\.id)
    ordered.append(contentsOf: treeIDs)
    return ordered
  }

  func isRepositoryListSelected(bookmarkID: String) -> Bool {
    selectedRepositoryBookmarkIDs.contains(bookmarkID)
  }

  /// Репозитории для контекстного меню: все выделенные, если строка в множественном выделении.
  func repositoryContextMenuTargetIDs(primaryBookmarkID: String) -> [String] {
    if selectedRepositoryBookmarkIDs.count > 1,
       selectedRepositoryBookmarkIDs.contains(primaryBookmarkID)
    {
      let ordered = orderedVisibleRepositoryBookmarkIDs()
      return ordered.filter { selectedRepositoryBookmarkIDs.contains($0) }
    }
    return [primaryBookmarkID]
  }

  /// Избранные репозитории для контекстного меню (подмножество `repositoryContextMenuTargetIDs`).
  func favoriteRepositoryContextMenuTargetIDs(primaryBookmarkID: String) -> [String] {
    repositoryContextMenuTargetIDs(primaryBookmarkID: primaryBookmarkID)
      .filter { isFavorite(bookmarkID: $0) }
  }

  func prepareRepositoryContextMenu(for bookmarkID: String) {
    if selectedRepositoryBookmarkIDs.contains(bookmarkID), selectedRepositoryBookmarkIDs.count > 1 {
      listKeyboardFocusRepositoryID = bookmarkID
      return
    }
    listRepositorySelectionAnchorID = bookmarkID
    selectedRepositoryBookmarkIDs = [bookmarkID]
    listKeyboardFocusRepositoryID = bookmarkID
  }

  func handleRepositoryListArrowKey(isDown: Bool, shiftHeld: Bool) {
    let ordered = orderedVisibleRepositoryBookmarkIDs()
    guard !ordered.isEmpty else { return }

    if let currentID = resolveRepositoryListKeyboardFocus(in: ordered),
       let currentIndex = ordered.firstIndex(of: currentID) {
      let nextIndex = isDown
        ? min(currentIndex + 1, ordered.count - 1)
        : max(currentIndex - 1, 0)
      guard nextIndex != currentIndex || shiftHeld else { return }

      if shiftHeld, listRepositorySelectionAnchorID == nil {
        listRepositorySelectionAnchorID = currentID
      }

      applyRepositoryListFocus(ordered[nextIndex], shiftHeld: shiftHeld, ordered: ordered)
      return
    }

    let bootstrapIndex = isDown ? 0 : ordered.count - 1
    applyRepositoryListFocus(ordered[bootstrapIndex], shiftHeld: shiftHeld, ordered: ordered)
  }

  func selectRepositoryFromListClick(
    bookmarkID: String,
    shiftHeld: Bool,
    commandHeld: Bool
  ) {
    let ordered = orderedVisibleRepositoryBookmarkIDs()
    guard ordered.contains(bookmarkID) else { return }

    if commandHeld {
      toggleRepositoryInListSelection(bookmarkID)
      listRepositorySelectionAnchorID = bookmarkID
      listKeyboardFocusRepositoryID = bookmarkID
      return
    }

    if shiftHeld, listRepositorySelectionAnchorID == nil {
      listRepositorySelectionAnchorID =
        resolveRepositoryListKeyboardFocus(in: ordered) ?? bookmarkID
    }

    applyRepositoryListFocus(bookmarkID, shiftHeld: shiftHeld, ordered: ordered)
  }

  func clearRepositoryListSelection() {
    selectedRepositoryBookmarkIDs = []
    listRepositorySelectionAnchorID = nil
  }

  /// Двойной клик (открытие в Sourcetree): без подсветки выделения и фокуса строки.
  func clearRepositoryListHighlightAfterOpen() {
    clearRepositoryListSelection()
    listKeyboardFocusRepositoryID = nil
  }

  /// После сброса выделения кликом остаёмся на этой строке для ↑/↓.
  func clearRepositoryListSelection(keepingListFocusOn bookmarkID: String) {
    clearRepositoryListSelection()
    let ordered = orderedVisibleRepositoryBookmarkIDs()
    if ordered.contains(bookmarkID) {
      listKeyboardFocusRepositoryID = bookmarkID
    }
  }

  private func resolveRepositoryListKeyboardFocus(in ordered: [String]) -> String? {
    if let focus = listKeyboardFocusRepositoryID, ordered.contains(focus) {
      return focus
    }
    if let hover = hoveredListRowID, ordered.contains(hover) {
      return hover
    }
    if case let .repository(bookmarkID) = detailSelection, ordered.contains(bookmarkID) {
      return bookmarkID
    }
    if let firstSelected = ordered.first(where: { selectedRepositoryBookmarkIDs.contains($0) }) {
      return firstSelected
    }
    return nil
  }

  private func applyRepositoryListFocus(
    _ bookmarkID: String,
    shiftHeld: Bool,
    ordered: [String]
  ) {
    listKeyboardFocusRepositoryID = bookmarkID

    if shiftHeld {
      let anchor = listRepositorySelectionAnchorID ?? bookmarkID
      selectedRepositoryBookmarkIDs = repositoryIDsBetween(
        ordered: ordered,
        from: anchor,
        to: bookmarkID
      )
    } else {
      listRepositorySelectionAnchorID = bookmarkID
      selectedRepositoryBookmarkIDs = [bookmarkID]
    }
  }

  private func toggleRepositoryInListSelection(_ bookmarkID: String) {
    if selectedRepositoryBookmarkIDs.contains(bookmarkID) {
      selectedRepositoryBookmarkIDs.remove(bookmarkID)
    } else {
      selectedRepositoryBookmarkIDs.insert(bookmarkID)
    }
    listKeyboardFocusRepositoryID = bookmarkID
  }

  private func repositoryIDsBetween(
    ordered: [String],
    from anchor: String,
    to focus: String
  ) -> Set<String> {
    guard
      let anchorIndex = ordered.firstIndex(of: anchor),
      let focusIndex = ordered.firstIndex(of: focus)
    else {
      return [focus]
    }
    let lower = min(anchorIndex, focusIndex)
    let upper = max(anchorIndex, focusIndex)
    return Set(ordered[lower...upper])
  }
}