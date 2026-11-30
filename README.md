# Sourcetree+

[![macOS 14+](https://img.shields.io/badge/macOS-14%2B-0e1219?style=flat-square&logo=apple&logoColor=white)](https://lomanov.github.io/sourcetree-/)
[![Developer ID](https://img.shields.io/badge/signed-Developer%20ID-3d9bfd?style=flat-square)](https://lomanov.github.io/sourcetree-/)
[![Notarized](https://img.shields.io/badge/notarized-Apple-3dd68c?style=flat-square)](https://lomanov.github.io/sourcetree-/)

**Sourcetree+** — нативная панель для macOS поверх закладок Atlassian Sourcetree: git-статус, избранное, теги и быстрые действия в одном окне.

## Скачать

| | |
|---|---|
| **Сайт проекта** | [lomanov.github.io/sourcetree-](https://lomanov.github.io/sourcetree-/) |
| **Релизы** | [GitHub Releases](https://github.com/lomanoff/sourcetree-/releases/latest) |
| **Требования** | macOS 14+, Sourcetree, git |

Актуальная версия и SHA-256 — в [`docs/release.json`](docs/release.json).

## Скриншот

Страница в репозитории (`docs/`) — официальная **посадочная** для скачивания. После push в `main` публикуется через GitHub Pages.

## Сборка и релиз (maintainer)

```bash
# Release + DMG + нотаризация (Keychain profile: SourceTreePlus)
./Scripts/package-dmg.sh

# Обновить манифест для сайта
./Scripts/sync-release-manifest.sh

# GitHub Release + загрузка DMG
./Scripts/gh-release.sh

# или
fastlane mac release
```

Включите **GitHub Pages** в настройках репозитория: *Settings → Pages → Source: GitHub Actions*.

## Разработка

```bash
open SourceTreePlus.xcodeproj
# схема SourceTreePlus, Debug
```

## Лицензия и марки

Неофициальное дополнение. **Sourcetree** — торговая марка Atlassian.