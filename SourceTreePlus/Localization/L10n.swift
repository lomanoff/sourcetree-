import Foundation

enum L10n {
  enum Key: Hashable {
  case settingsTitle
  case settingsLanguage
  case settingsLanguageHint
  case settingsRefresh
  case settingsRefreshHint
  case settingsRefreshGitStatus
  case settingsRefreshGitStatusHint
  case settingsGitStatusOnLaunch
  case settingsGitStatusOnLaunchHint
  case repositoryCount
  case helpRefreshBookmarks
  case helpDockingSettings
  case helpNewMenu
  case noBookmarks
  case favoritesSection
  case favoriteGroupDefault
  case favoriteGroupMenuRename
  case favoriteGroupMenuDelete
  case favoriteGroupRenamePromptTitle
  case favoriteGroupRenameConfirm
  case favoriteGroupRenameCancel
  case favoriteGroupCreatePromptTitle
  case bookmarkFolderMenuRename
  case bookmarkFolderRenamePromptTitle
  case bookmarkFolderMenuDelete
  case bookmarkFolderCreatePromptTitle
  case bookmarkRepoMenuPlaceInFolder
  case bookmarkRepoMenuNewFolderItem
  case favoriteRepoMenuPlaceInGroup
  case favoriteRepoMenuNewGroupItem
  case searchPlaceholder
  case searchClearAction
  case searchResultsHeader
  case searchMatchCount
  case searchNoResultsTitle
  case searchNoResultsSubtitle
  case statusShowPanel
  case statusReloadBookmarks
  case statusQuit
  case dragAccessPanelTitle
  case dragAccessPanelMessage
  case dragAccessPanelPrompt
  case alertOK
  case alertCancel
  case errorInvalidPlistFormat
  case errorMissingBookmarkRoot
  case errorBrowserPlistMissing
  case viewRemoteNoOrigin
  case newMenuCloneFromURL
  case newMenuCreateRemoteRepository
  case newMenuAddExistingLocal
  case newMenuCreateLocal
  case newMenuScanDirectory
  case newMenuNewRepositoryGroup
  case promptCloneURLMessage
  case promptPickLocalRepo
  case promptPickCreateRepoParent
  case promptNewRepoFolderName
  case promptScanDirectory
  case promptCreateFolderFailed
  case openPanelAdd
  case openPanelChoose
  case openPanelScan
  case repoMenuNew
  case repoMenuOpen
  case repoMenuQuickLook
  case repoMenuShowInFinder
  case repoMenuOpenInTerminal
  case repoMenuRename
  case repoMenuDelete
  case repoMenuConvertSSH
  case repoMenuPublishRemote
  case repoMenuViewRemote
  case repoMenuRefreshAvatar
  case repoMenuCopyPath
  case repoMenuCustomActions
  case repoMenuCustomActionsEmpty
  case repoMenuRemoveFavorite
  case repoMenuAddFavorite
  case contextMenuShowDetails
  case contextMenuRefreshGitStatus
  case loadingBookmarks
  case loadingGitStatus
  case loadingGitSnapshots
  case loadingGitSnapshotsProgress
  case listGitStatusUpToDate
  case listGitStatusDirty
  case listGitStatusAhead
  case listGitStatusBehind
  case listGitStatusStash
  case listGitStatusTooltipBranch
  case detailStash
  case tagMenu
  case tagClear
  case tagSectionUntagged
  case bookmarksSection
  case favoritesLayoutManual
  case favoritesLayoutByTag
  case tagColorGray
  case tagColorRed
  case tagColorOrange
  case tagColorYellow
  case tagColorGreen
  case tagColorBlue
  case tagColorPurple
  case detailPanelTitle
  case detailClose
  case detailGitSection
  case detailGitActionsSection
  case detailActionsSection
  case detailCustomActions
  case detailNotGitRepo
  case detailBranch
  case detailRemote
  case detailRemoteAvailable
  case detailRemoteUnavailable
  case detailRemoteNone
  case detailChanges
  case detailChangesClean
  case detailChangesCount
  case detailAheadBehind
  case detailSyncState
  case detailActionPull
  case detailActionFetch
  case detailActionPush
  case detailActionCommit
  case detailGitFailed
  case detailGroupRepoCount
  case detailGroupNestedCount
  case detailGroupTaggedCount
  case detailGroupUntaggedCount
  case detailGroupRepositories
  case detailGroupEmpty
  case detailGroupFavoritesCount
  case dropImportNotGitTitle
  case dropImportNotGitMessage
  case dropImportCreateRepo
  case dropImportAlreadyInTree
  case dropImportTargetMissing
  case errorBookmarksWriteFailed
  case errorBrowserPlistSourceTreeRunning
  case dropImportNotVisibleAfterWrite
  case repositoryAbsentFromSourceTree
  case bookmarksSyncAddedCount
  }

  static func string(_ key: Key, language: AppLanguage) -> String {
    table[language]?[key] ?? table[.english]![key]!
  }

  static func format(_ key: Key, language: AppLanguage, _ arguments: CVarArg...) -> String {
    String(format: string(key, language: language), locale: locale(for: language), arguments: arguments)
  }

  private static func locale(for language: AppLanguage) -> Locale {
    switch language {
    case .english: return Locale(identifier: "en")
    case .russian: return Locale(identifier: "ru")
    }
  }

  private static let table: [AppLanguage: [Key: String]] = [
    .english: english,
    .russian: russian,
  ]

  private static let english: [Key: String] = [
    .settingsTitle: "Settings",
    .settingsLanguage: "Language",
    .settingsLanguageHint: "Interface language",
    .repositoryCount: "%d repositories",
    .helpRefreshBookmarks: "Sync new repositories from SourceTree",
    .helpDockingSettings: "Settings",
    .settingsRefresh: "Sync from SourceTree",
    .settingsRefreshHint: "Add repositories that exist in SourceTree but not in your tree",
    .settingsRefreshGitStatus: "Refresh git status",
    .settingsRefreshGitStatusHint: "Update branch and sync state for all repositories",
    .settingsGitStatusOnLaunch: "Refresh git status on launch",
    .settingsGitStatusOnLaunchHint: "After bookmarks load when the app starts",
    .helpNewMenu: "New…",
    .noBookmarks: "No bookmarks",
    .favoritesSection: "Favorites",
    .favoriteGroupDefault: "Group",
    .favoriteGroupMenuRename: "Rename Group",
    .favoriteGroupMenuDelete: "Remove Group",
    .favoriteGroupRenamePromptTitle: "Group name",
    .favoriteGroupRenameConfirm: "OK",
    .favoriteGroupRenameCancel: "Cancel",
    .favoriteGroupCreatePromptTitle: "New favorites folder",
    .bookmarkFolderMenuRename: "Rename Folder",
    .bookmarkFolderRenamePromptTitle: "Folder name",
    .bookmarkFolderMenuDelete: "Remove Folder",
    .bookmarkFolderCreatePromptTitle: "New folder name",
    .bookmarkRepoMenuPlaceInFolder: "Move to Folder",
    .bookmarkRepoMenuNewFolderItem: "New Folder…",
    .favoriteRepoMenuPlaceInGroup: "Place in Group",
    .favoriteRepoMenuNewGroupItem: "New Group…",
    .bookmarksSection: "Bookmarks",
    .searchPlaceholder: "Search",
    .searchClearAction: "Clear search",
    .searchResultsHeader: "Search",
    .searchMatchCount: "%d found",
    .searchNoResultsTitle: "No matches",
    .searchNoResultsSubtitle: "Nothing matches “%@”. Try another name or path.",
    .statusShowPanel: "Show Panel",
    .statusReloadBookmarks: "Reload Bookmarks",
    .statusQuit: "Quit",
    .dragAccessPanelTitle: "File access",
    .dragAccessPanelMessage: "Choose the repository folder (or a parent) to drag it into other apps.",
    .dragAccessPanelPrompt: "Allow",
    .alertOK: "OK",
    .alertCancel: "Cancel",
    .errorInvalidPlistFormat: "browser.plist has an unexpected format.",
    .errorMissingBookmarkRoot: "Could not find the bookmark tree root.",
    .errorBrowserPlistMissing: "browser.plist was not found.",
    .viewRemoteNoOrigin: "This repository has no remote named origin.",
    .newMenuCloneFromURL: "Clone from URL",
    .newMenuCreateRemoteRepository: "Create Remote Repository",
    .newMenuAddExistingLocal: "Add Existing Local Repository",
    .newMenuCreateLocal: "Create Local Repository",
    .newMenuScanDirectory: "Scan Directory",
    .newMenuNewRepositoryGroup: "New Repository Group",
    .promptCloneURLMessage: "Enter the remote repository URL.",
    .promptPickLocalRepo: "Choose a local folder that contains a git repository.",
    .promptPickCreateRepoParent: "Choose where to create the repository.",
    .promptNewRepoFolderName: "Name for the new repository folder.",
    .promptScanDirectory: "Choose a directory to scan for git repositories.",
    .promptCreateFolderFailed: "Could not create folder: %@",
    .openPanelAdd: "Add",
    .openPanelChoose: "Choose",
    .openPanelScan: "Scan",
    .repoMenuNew: "New...",
    .repoMenuOpen: "Open",
    .repoMenuQuickLook: "Quick Look",
    .repoMenuShowInFinder: "Show in Finder",
    .repoMenuOpenInTerminal: "Open in Terminal",
    .repoMenuRename: "Rename",
    .repoMenuDelete: "Delete",
    .repoMenuConvertSSH: "Convert to SSH",
    .repoMenuPublishRemote: "Publish to Remote...",
    .repoMenuViewRemote: "View Remote",
    .repoMenuRefreshAvatar: "Refresh Avatar",
    .repoMenuCopyPath: "Copy Path",
    .repoMenuCustomActions: "Custom Actions",
    .repoMenuCustomActionsEmpty: "No custom actions",
    .repoMenuRemoveFavorite: "Remove from Favorites",
    .repoMenuAddFavorite: "Add to Favorites",
    .contextMenuShowDetails: "Show Details",
    .contextMenuRefreshGitStatus: "Refresh git status",
    .loadingBookmarks: "Loading bookmarks…",
    .loadingGitStatus: "Loading status…",
    .loadingGitSnapshots: "Refreshing git status…",
    .loadingGitSnapshotsProgress: "%d of %d",
    .listGitStatusUpToDate: "Up to date",
    .listGitStatusDirty: "%d uncommitted changes",
    .listGitStatusAhead: "%d commits not pushed",
    .listGitStatusBehind: "%d commits not pulled",
    .listGitStatusStash: "%d stash entries",
    .listGitStatusTooltipBranch: "Branch: %@",
    .detailStash: "Stash",
    .tagMenu: "Tags",
    .tagClear: "Clear Tag",
    .tagSectionUntagged: "No Tag",
    .favoritesLayoutManual: "Manual order",
    .favoritesLayoutByTag: "Group by tag",
    .tagColorGray: "Gray",
    .tagColorRed: "Red",
    .tagColorOrange: "Orange",
    .tagColorYellow: "Yellow",
    .tagColorGreen: "Green",
    .tagColorBlue: "Blue",
    .tagColorPurple: "Purple",
    .detailPanelTitle: "Details",
    .detailClose: "Close",
    .detailGitSection: "Git status",
    .detailGitActionsSection: "Git",
    .detailActionsSection: "Actions",
    .detailCustomActions: "Custom actions",
    .detailNotGitRepo: "Not a git repository",
    .detailBranch: "Branch",
    .detailRemote: "Remote",
    .detailRemoteAvailable: "Available",
    .detailRemoteUnavailable: "Unavailable",
    .detailRemoteNone: "No remote",
    .detailChanges: "Changes",
    .detailChangesClean: "Clean",
    .detailChangesCount: "%d changed",
    .detailAheadBehind: "↑%d ↓%d",
    .detailSyncState: "Sync",
    .detailActionPull: "Pull",
    .detailActionFetch: "Fetch",
    .detailActionPush: "Push",
    .detailActionCommit: "Commit…",
    .detailGitFailed: "Git command failed",
    .detailGroupRepoCount: "Repositories",
    .detailGroupNestedCount: "Nested groups",
    .detailGroupTaggedCount: "Tagged",
    .detailGroupUntaggedCount: "Untagged",
    .detailGroupRepositories: "In this group",
    .detailGroupEmpty: "No repositories in this group",
    .detailGroupFavoritesCount: "In favorites",
    .dropImportNotGitTitle: "Not a Git repository",
    .dropImportNotGitMessage: "“%@” is not a git repository. Create one and add it to SourceTree bookmarks?",
    .dropImportCreateRepo: "Create Repository",
    .dropImportAlreadyInTree: "This folder is already in the bookmark tree.",
    .dropImportTargetMissing: "Could not find the destination folder in browser.plist.",
    .errorBookmarksWriteFailed: "Could not save browser.plist.",
    .errorBrowserPlistSourceTreeRunning: "SourceTree is open and may have overwritten browser.plist. The repository was sent to SourceTree — reload bookmarks or quit SourceTree and try again.",
    .dropImportNotVisibleAfterWrite: "browser.plist was updated but the new bookmark did not appear. Use Refresh in settings.",
    .repositoryAbsentFromSourceTree: "Not in Sourcetree",
    .bookmarksSyncAddedCount: "Added %lld new repositories from SourceTree.",
  ]

  private static let russian: [Key: String] = [
    .settingsTitle: "Настройки",
    .settingsLanguage: "Язык",
    .settingsLanguageHint: "Язык интерфейса",
    .repositoryCount: "%d репозиториев",
    .helpRefreshBookmarks: "Подтянуть новые репозитории из SourceTree",
    .helpDockingSettings: "Настройки",
    .settingsRefresh: "Синхронизация с SourceTree",
    .settingsRefreshHint: "Добавить репозитории, которые есть в SourceTree, но отсутствуют в вашем дереве",
    .settingsRefreshGitStatus: "Обновить git-состояние",
    .settingsRefreshGitStatusHint: "Обновить ветку и статусы для всех репозиториев",
    .settingsGitStatusOnLaunch: "Обновлять git-состояние при запуске",
    .settingsGitStatusOnLaunchHint: "После загрузки закладок при старте приложения",
    .helpNewMenu: "Создать…",
    .noBookmarks: "Нет закладок",
    .favoritesSection: "Избранное",
    .favoriteGroupDefault: "Группа",
    .favoriteGroupMenuRename: "Переименовать группу",
    .favoriteGroupMenuDelete: "Удалить группу",
    .favoriteGroupRenamePromptTitle: "Название группы",
    .favoriteGroupRenameConfirm: "OK",
    .favoriteGroupRenameCancel: "Отмена",
    .favoriteGroupCreatePromptTitle: "Новая папка в избранном",
    .bookmarkFolderMenuRename: "Переименовать папку",
    .bookmarkFolderRenamePromptTitle: "Название папки",
    .bookmarkFolderMenuDelete: "Убрать папку",
    .bookmarkFolderCreatePromptTitle: "Название новой папки",
    .bookmarkRepoMenuPlaceInFolder: "Переместить в папку",
    .bookmarkRepoMenuNewFolderItem: "Новая папка…",
    .favoriteRepoMenuPlaceInGroup: "Поместить в группу",
    .favoriteRepoMenuNewGroupItem: "Новая группа…",
    .bookmarksSection: "Закладки",
    .searchPlaceholder: "Поиск",
    .searchClearAction: "Сбросить поиск",
    .searchResultsHeader: "Поиск",
    .searchMatchCount: "Найдено: %d",
    .searchNoResultsTitle: "Ничего не найдено",
    .searchNoResultsSubtitle: "По запросу «%@» нет совпадений. Попробуйте другое имя или путь.",
    .statusShowPanel: "Показать панель",
    .statusReloadBookmarks: "Обновить закладки",
    .statusQuit: "Выход",
    .dragAccessPanelTitle: "Доступ к файлам",
    .dragAccessPanelMessage: "Выберите папку репозитория (или родительскую), чтобы перетаскивать её в другие приложения.",
    .dragAccessPanelPrompt: "Разрешить",
    .alertOK: "OK",
    .alertCancel: "Отмена",
    .errorInvalidPlistFormat: "browser.plist имеет неожиданный формат.",
    .errorMissingBookmarkRoot: "Не удалось найти корень дерева закладок.",
    .errorBrowserPlistMissing: "Файл browser.plist не найден.",
    .viewRemoteNoOrigin: "У репозитория нет remote origin.",
    .newMenuCloneFromURL: "Клонировать по URL",
    .newMenuCreateRemoteRepository: "Создать удалённый репозиторий",
    .newMenuAddExistingLocal: "Добавить локальный репозиторий",
    .newMenuCreateLocal: "Создать локальный репозиторий",
    .newMenuScanDirectory: "Сканировать каталог",
    .newMenuNewRepositoryGroup: "Новая группа репозиториев",
    .promptCloneURLMessage: "Введите URL удалённого репозитория.",
    .promptPickLocalRepo: "Выберите локальную папку с git-репозиторием.",
    .promptPickCreateRepoParent: "Выберите папку, где создать репозиторий.",
    .promptNewRepoFolderName: "Имя новой папки репозитория.",
    .promptScanDirectory: "Выберите каталог для поиска git-репозиториев.",
    .promptCreateFolderFailed: "Не удалось создать папку: %@",
    .openPanelAdd: "Добавить",
    .openPanelChoose: "Выбрать",
    .openPanelScan: "Сканировать",
    .repoMenuNew: "Создать…",
    .repoMenuOpen: "Открыть",
    .repoMenuQuickLook: "Быстрый просмотр",
    .repoMenuShowInFinder: "Показать в Finder",
    .repoMenuOpenInTerminal: "Открыть в Terminal",
    .repoMenuRename: "Переименовать",
    .repoMenuDelete: "Удалить",
    .repoMenuConvertSSH: "Переключить на SSH",
    .repoMenuPublishRemote: "Опубликовать на удалённый…",
    .repoMenuViewRemote: "Показать удалённый",
    .repoMenuRefreshAvatar: "Обновить аватар",
    .repoMenuCopyPath: "Копировать путь",
    .repoMenuCustomActions: "Пользовательские действия",
    .repoMenuCustomActionsEmpty: "Нет пользовательских действий",
    .repoMenuRemoveFavorite: "Убрать из избранного",
    .repoMenuAddFavorite: "В избранное",
    .contextMenuShowDetails: "Показать детали",
    .contextMenuRefreshGitStatus: "Обновить git-состояние",
    .loadingBookmarks: "Загрузка закладок…",
    .loadingGitStatus: "Загрузка статуса…",
    .loadingGitSnapshots: "Обновление git-состояния…",
    .loadingGitSnapshotsProgress: "%d из %d",
    .listGitStatusUpToDate: "Актуально",
    .listGitStatusDirty: "Незакоммичено: %d",
    .listGitStatusAhead: "Не запушено: %d",
    .listGitStatusBehind: "Не подтянуто: %d",
    .listGitStatusStash: "Stash: %d",
    .listGitStatusTooltipBranch: "Ветка: %@",
    .detailStash: "Stash",
    .tagMenu: "Теги",
    .tagClear: "Убрать тег",
    .tagSectionUntagged: "Без тега",
    .favoritesLayoutManual: "Свой порядок",
    .favoritesLayoutByTag: "По тегам",
    .tagColorGray: "Серый",
    .tagColorRed: "Красный",
    .tagColorOrange: "Оранжевый",
    .tagColorYellow: "Жёлтый",
    .tagColorGreen: "Зелёный",
    .tagColorBlue: "Синий",
    .tagColorPurple: "Фиолетовый",
    .detailPanelTitle: "Детали",
    .detailClose: "Закрыть",
    .detailGitSection: "Состояние Git",
    .detailGitActionsSection: "Git",
    .detailActionsSection: "Действия",
    .detailCustomActions: "Пользовательские действия",
    .detailNotGitRepo: "Не git-репозиторий",
    .detailBranch: "Ветка",
    .detailRemote: "Remote",
    .detailRemoteAvailable: "Доступен",
    .detailRemoteUnavailable: "Недоступен",
    .detailRemoteNone: "Нет remote",
    .detailChanges: "Изменения",
    .detailChangesClean: "Чисто",
    .detailChangesCount: "Изменено: %d",
    .detailAheadBehind: "↑%d ↓%d",
    .detailSyncState: "Синхронизация",
    .detailActionPull: "Pull",
    .detailActionFetch: "Fetch",
    .detailActionPush: "Push",
    .detailActionCommit: "Commit…",
    .detailGitFailed: "Команда git завершилась с ошибкой",
    .detailGroupRepoCount: "Репозиториев",
    .detailGroupNestedCount: "Вложенных групп",
    .detailGroupTaggedCount: "С тегом",
    .detailGroupUntaggedCount: "Без тега",
    .detailGroupRepositories: "В группе",
    .detailGroupEmpty: "В группе нет репозиториев",
    .detailGroupFavoritesCount: "В избранном",
    .dropImportNotGitTitle: "Не Git-репозиторий",
    .dropImportNotGitMessage: "«%@» — не git-репозиторий. Создать репозиторий и добавить в закладки SourceTree?",
    .dropImportCreateRepo: "Создать репозиторий",
    .dropImportAlreadyInTree: "Эта папка уже есть в дереве закладок.",
    .dropImportTargetMissing: "Не удалось найти папку назначения в browser.plist.",
    .errorBookmarksWriteFailed: "Не удалось сохранить browser.plist.",
    .errorBrowserPlistSourceTreeRunning: "SourceTree запущен и мог перезаписать browser.plist. Репозиторий отправлен в SourceTree — обновите закладки или закройте SourceTree и повторите.",
    .dropImportNotVisibleAfterWrite: "browser.plist обновлён, но закладка не появилась. Нажмите «Обновить» в настройках.",
    .repositoryAbsentFromSourceTree: "Нет в Sourcetree",
    .bookmarksSyncAddedCount: "Добавлено репозиториев из SourceTree: %lld.",
  ]
}