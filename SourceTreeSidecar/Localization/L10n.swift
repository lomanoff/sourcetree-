import Foundation

enum L10n {
  enum Key: Hashable {
  case settingsTitle
  case settingsLanguage
  case settingsLanguageHint
  case settingsRefresh
  case settingsRefreshHint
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
  case searchPlaceholder
  case searchClearAction
  case searchResultsHeader
  case searchMatchCount
  case searchNoResultsTitle
  case searchNoResultsSubtitle
  case stickTitle
  case stickSubtitleLaunchSourcetree
  case stickSubtitleFollowing
  case stickSubtitleDockBeside
  case stickHelpWhenAvailable
  case stickHelpLaunchFirst
  case stickAlignmentLabel
  case stickAlignmentHelp
  case stickAlignmentTop
  case stickAlignmentCenter
  case stickAlignmentBottom
  case permissionsMacAccessTitle
  case permissionsMacAccessBody
  case permissionsShowSystemPrompt
  case permissionsOpenSettings
  case permissionAccessibilityTitle
  case permissionAccessibilitySubtitle
  case permissionScreenRecordingTitle
  case permissionScreenRecordingSubtitle
  case permissionAutomationTitle
  case permissionAutomationSubtitle
  case statusShowPanel
  case statusSnapToSourcetree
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
  case loadingBookmarks
  case loadingGitStatus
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
    .helpRefreshBookmarks: "Refresh from browser.plist",
    .helpDockingSettings: "Settings",
    .settingsRefresh: "Refresh bookmarks",
    .settingsRefreshHint: "Reload from browser.plist",
    .helpNewMenu: "New…",
    .noBookmarks: "No bookmarks",
    .favoritesSection: "Favorites",
    .favoriteGroupDefault: "Group",
    .favoriteGroupMenuRename: "Rename Group",
    .favoriteGroupMenuDelete: "Remove Group",
    .favoriteGroupRenamePromptTitle: "Group name",
    .favoriteGroupRenameConfirm: "OK",
    .favoriteGroupRenameCancel: "Cancel",
    .bookmarksSection: "Bookmarks",
    .searchPlaceholder: "Search",
    .searchClearAction: "Clear search",
    .searchResultsHeader: "Search",
    .searchMatchCount: "%d found",
    .searchNoResultsTitle: "No matches",
    .searchNoResultsSubtitle: "Nothing matches “%@”. Try another name or path.",
    .stickTitle: "Dock to Sourcetree",
    .stickSubtitleLaunchSourcetree: "Launch Sourcetree on this Mac",
    .stickSubtitleFollowing: "Panel follows the window",
    .stickSubtitleDockBeside: "Keep the panel beside the window",
    .stickHelpWhenAvailable: "Keep the panel next to the Sourcetree window",
    .stickHelpLaunchFirst: "Open the Sourcetree app first",
    .stickAlignmentLabel: "Position",
    .stickAlignmentHelp: "Vertical alignment relative to the Sourcetree window",
    .stickAlignmentTop: "Top",
    .stickAlignmentCenter: "Center",
    .stickAlignmentBottom: "Bottom",
    .permissionsMacAccessTitle: "macOS access required",
    .permissionsMacAccessBody: "Enable the items below and add %@ to the list. We only open System Settings—no surprise system prompts.",
    .permissionsShowSystemPrompt: "Show accessibility permission prompt",
    .permissionsOpenSettings: "Open",
    .permissionAccessibilityTitle: "Accessibility",
    .permissionAccessibilitySubtitle: "So %@ can see the Sourcetree window",
    .permissionScreenRecordingTitle: "Screen Recording",
    .permissionScreenRecordingSubtitle: "If window position still cannot be determined",
    .permissionAutomationTitle: "Automation",
    .permissionAutomationSubtitle: "Allow System Events as a fallback",
    .statusShowPanel: "Show Panel",
    .statusSnapToSourcetree: "Snap to Sourcetree",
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
    .loadingBookmarks: "Loading bookmarks…",
    .loadingGitStatus: "Loading status…",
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
  ]

  private static let russian: [Key: String] = [
    .settingsTitle: "Настройки",
    .settingsLanguage: "Язык",
    .settingsLanguageHint: "Язык интерфейса",
    .repositoryCount: "%d репозиториев",
    .helpRefreshBookmarks: "Обновить из browser.plist",
    .helpDockingSettings: "Настройки",
    .settingsRefresh: "Обновить закладки",
    .settingsRefreshHint: "Перечитать browser.plist",
    .helpNewMenu: "Создать…",
    .noBookmarks: "Нет закладок",
    .favoritesSection: "Избранное",
    .favoriteGroupDefault: "Группа",
    .favoriteGroupMenuRename: "Переименовать группу",
    .favoriteGroupMenuDelete: "Удалить группу",
    .favoriteGroupRenamePromptTitle: "Название группы",
    .favoriteGroupRenameConfirm: "OK",
    .favoriteGroupRenameCancel: "Отмена",
    .bookmarksSection: "Закладки",
    .searchPlaceholder: "Поиск",
    .searchClearAction: "Сбросить поиск",
    .searchResultsHeader: "Поиск",
    .searchMatchCount: "Найдено: %d",
    .searchNoResultsTitle: "Ничего не найдено",
    .searchNoResultsSubtitle: "По запросу «%@» нет совпадений. Попробуйте другое имя или путь.",
    .stickTitle: "Привязка к Sourcetree",
    .stickSubtitleLaunchSourcetree: "Запустите Sourcetree на этом Mac",
    .stickSubtitleFollowing: "Панель следует за окном",
    .stickSubtitleDockBeside: "Закрепить панель рядом с окном",
    .stickHelpWhenAvailable: "Держать панель рядом с окном Sourcetree",
    .stickHelpLaunchFirst: "Сначала откройте приложение Sourcetree",
    .stickAlignmentLabel: "Положение",
    .stickAlignmentHelp: "Вертикальное выравнивание относительно окна Sourcetree",
    .stickAlignmentTop: "Сверху",
    .stickAlignmentCenter: "По центру",
    .stickAlignmentBottom: "Снизу",
    .permissionsMacAccessTitle: "Нужен доступ macOS",
    .permissionsMacAccessBody: "Включите пункты ниже и добавьте %@ в список. Системные диалоги не показываем — только переход в «Системные настройки».",
    .permissionsShowSystemPrompt: "Показать системный запрос доступа",
    .permissionsOpenSettings: "Открыть",
    .permissionAccessibilityTitle: "Универсальный доступ",
    .permissionAccessibilitySubtitle: "Чтобы %@ видел окно Sourcetree",
    .permissionScreenRecordingTitle: "Запись экрана",
    .permissionScreenRecordingSubtitle: "Если координаты окна всё ещё не определяются",
    .permissionAutomationTitle: "Автоматизация",
    .permissionAutomationSubtitle: "Разрешите System Events — запасной способ",
    .statusShowPanel: "Показать панель",
    .statusSnapToSourcetree: "Привязать к Sourcetree",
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
    .loadingBookmarks: "Загрузка закладок…",
    .loadingGitStatus: "Загрузка статуса…",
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
  ]
}