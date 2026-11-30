#!/bin/bash
# Создаёт GitHub Release и загружает нотаризованный DMG (+ manifest в коммите).
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

if ! command -v gh >/dev/null; then
  echo "Install GitHub CLI: brew install gh && gh auth login" >&2
  exit 1
fi

"$ROOT/Scripts/sync-release-manifest.sh"

VERSION="$(python3 -c "import json; print(json.load(open('docs/release.json'))['version'])")"
DMG="$ROOT/build/Sourcetree+-${VERSION}.dmg"
TAG="v${VERSION}"

if [[ ! -f "$DMG" ]]; then
  echo "Missing $DMG — run ./Scripts/package-dmg.sh first" >&2
  exit 1
fi

NOTES="$ROOT/docs/RELEASE_NOTES.md"
if [[ ! -f "$NOTES" ]]; then
  NOTES="$(mktemp)"
  cat >"$NOTES" <<EOF
## Sourcetree+ ${VERSION}

- Подпись Developer ID, нотаризация Apple
- Универсальный бинарник (Apple Silicon + Intel)
- macOS ${MIN_MAC:-14.0}+

См. [инструкцию по установке](https://lomanoff.github.io/sourcetree-/#install).
EOF
fi

if gh release view "$TAG" >/dev/null 2>&1; then
  echo "Release $TAG exists — uploading assets…"
  gh release upload "$TAG" "$DMG" "docs/release.json" --clobber
else
  gh release create "$TAG" "$DMG" "docs/release.json" \
    --title "Sourcetree+ ${VERSION}" \
    --notes-file "$NOTES"
fi

echo "Release: https://github.com/$(gh repo view --json nameWithOwner -q .nameWithOwner)/releases/tag/$TAG"