## Sourcetree+ 0.3.2

Сборка **Developer ID**, нотаризация Apple, универсальный бинарник (Apple Silicon + Intel).

### Новое

- Единая строка репозитория (`RepositoryListRow`) в избранном, закладках и списке по тегам
- Общий **drag наружу**: перетаскивание папки репозитория в Finder, Xcode и другие приложения без конфликта с reorder внутри списка
- Улучшены drop/highlight в иерархии закладок и контекстные меню папок

### Как в 0.3.1

- Локальные папки в закладках, избранное, множественный перенос в группу/папку

### Установка

Скачайте DMG с [страницы проекта](https://lomanoff.github.io/sourcetree-/) или [GitHub Releases](https://github.com/lomanoff/sourcetree-/releases/latest). SHA-256 — на [странице скачивания](https://lomanoff.github.io/sourcetree-/#download).

---

## Sourcetree+ 0.3.1

Сборка **Developer ID**, нотаризация Apple, универсальный бинарник (Apple Silicon + Intel).

### Новое

- **Закладки:** локальные папки как в избранном — переименование, распуск, DnD репозиториев, «Переместить в папку» и новая папка для выделения
- **Избранное:** исправлены порядок строк, обводка при отмене DnD, восстановление списка после миграции prefs
- Множественное «Переместить в группу» / в папку закладок из контекстного меню

### Как в 0.3.0

- Контекстное меню избранного, теги, детальная панель закладок
- Синхронизация с Sourcetree при первом старте и по запросу

### Установка

Скачайте DMG с [страницы проекта](https://lomanoff.github.io/sourcetree-/) или [GitHub Releases](https://github.com/lomanoff/sourcetree-/releases/latest). SHA-256 — на [странице скачивания](https://lomanoff.github.io/sourcetree-/#download).

---

## Sourcetree+ 0.3.0

Сборка **Developer ID**, нотаризация Apple, универсальный бинарник (Apple Silicon + Intel).

### Новое

- Улучшенный раздел **Избранное**: контекстное меню, теги репозиториев, быстрые действия
- Детальная панель закладки: редактирование иерархии sidecar, синхронизация с Sourcetree
- Контекстные меню для тегов репозиториев и оверлеи в дереве закладок
- Локализация новых строк (RU / EN)

### Как в 0.2.0

- Редактирование иерархии закладок, двусторонняя синхронизация с plist Sourcetree
- Git-статус в строке списка, группы, теги, custom actions

### Системные требования

- macOS 14.0+
- Установленный Sourcetree с закладками

### Установка

Скачайте DMG с [страницы проекта](https://lomanoff.github.io/sourcetree-/) или [GitHub Releases](https://github.com/lomanoff/sourcetree-/releases/latest). Проверка целостности — SHA-256 на [странице скачивания](https://lomanoff.github.io/sourcetree-/#download).

---

## Sourcetree+ 0.2.0

Сборка **Developer ID**, нотаризация Apple, универсальный бинарник (Apple Silicon + Intel).

### Новое

- Редактирование иерархии закладок в панели: перетаскивание, вложенность, раздел **Bookmarks**
- Двусторонняя синхронизация с закладками Sourcetree (чтение и запись в plist)
- Миграция и стабильные идентификаторы закладок при переносе иерархии sidecar
- Улучшения дерева и списка закладок, обновления локализации

### Как в 0.1.0

- Git-статус в строке списка, избранное, группы, теги
- Открытие в Sourcetree, Finder, Terminal; custom actions
- Русский и English

### Системные требования

- macOS 14.0+
- Установленный Sourcetree с закладками

### Установка

Скачайте DMG с [страницы проекта](https://lomanoff.github.io/sourcetree-/) или [GitHub Releases](https://github.com/lomanoff/sourcetree-/releases/latest). Проверка целостности — SHA-256 на [странице скачивания](https://lomanoff.github.io/sourcetree-/#download).

### Для разработчиков

- Исправлено определение версии DMG в `Scripts/package-dmg.sh` (берётся `MARKETING_VERSION` из проекта).