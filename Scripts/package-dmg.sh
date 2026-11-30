#!/bin/bash
# Release .app (Developer ID) + DMG; optional Apple notarization for distribution to friends.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SCHEME="SourceTreePlus"
DERIVED="$ROOT/build/DerivedData"
APP="$DERIVED/Build/Products/Release/Sourcetree+.app"
STAGING="$ROOT/build/dmg-staging"
VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$ROOT/SourceTreePlus.xcodeproj/project.pbxproj" 2>/dev/null || echo "0.1.0")"
if [[ "$VERSION" == *"Print"* ]] || [[ -z "$VERSION" ]]; then
  VERSION="0.1.0"
fi
OUT="$ROOT/build/Sourcetree+-${VERSION}.dmg"
TEAM_ID="${DEVELOPMENT_TEAM:-S7U77ASGBL}"
NOTARY_PROFILE="${NOTARY_PROFILE:-SourceTreePlus}"

echo "→ Building Release (Developer ID, hardened runtime)…"
xcodebuild \
  -scheme "$SCHEME" \
  -configuration Release \
  -derivedDataPath "$DERIVED" \
  CODE_SIGN_IDENTITY="Developer ID Application" \
  DEVELOPMENT_TEAM="$TEAM_ID" \
  build

echo "→ Verifying signature…"
codesign --verify --deep --strict --verbose=2 "$APP"
spctl -a -vv "$APP" 2>&1 || true

NOTARIZE="${NOTARIZE:-1}"
if [[ "$NOTARIZE" == "1" ]] && ! xcrun notarytool history --keychain-profile "$NOTARY_PROFILE" &>/dev/null; then
  echo "Keychain profile '${NOTARY_PROFILE}' not found — skipping notarization."
  echo "  One-time setup:"
  echo "  xcrun notarytool store-credentials \"$NOTARY_PROFILE\" \\"
  echo "    --apple-id YOU@EMAIL --team-id $TEAM_ID --password xxxx-xxxx-xxxx-xxxx"
  echo "  App-specific password: https://appleid.apple.com → Sign-In and Security"
  NOTARIZE=0
fi

if [[ "$NOTARIZE" == "1" ]]; then
  echo "Notarizing app (keychain profile: ${NOTARY_PROFILE})…"
  ZIP="$ROOT/build/notarize-app.zip"
  rm -f "$ZIP"
  ditto -c -k --keepParent "$APP" "$ZIP"
  if xcrun notarytool submit "$ZIP" --keychain-profile "$NOTARY_PROFILE" --wait \
    && xcrun stapler staple "$APP"; then
    echo "Notarization stapled to app."
  else
    echo "⚠ Notarization failed or no credentials. Friends may need Right-click → Open."
    echo "  Setup: xcrun notarytool store-credentials \"$NOTARY_PROFILE\" \\"
    echo "    --apple-id YOUR_APPLE_ID --team-id $TEAM_ID --password APP_SPECIFIC_PASSWORD"
    echo "  Then rerun: NOTARIZE=1 $0"
  fi
  rm -f "$ZIP"
fi

echo "→ Creating DMG…"
rm -rf "$STAGING" "$OUT"
mkdir -p "$STAGING"
ditto "$APP" "$STAGING/$(basename "$APP")"
ln -s /Applications "$STAGING/Applications"
hdiutil create -volname "Sourcetree+" -srcfolder "$STAGING" -ov -format UDZO "$OUT"

if [[ "$NOTARIZE" == "1" ]] && xcrun stapler validate "$APP" 2>/dev/null; then
  echo "→ Submitting DMG for notarization…"
  if xcrun notarytool submit "$OUT" --keychain-profile "$NOTARY_PROFILE" --wait; then
    xcrun stapler staple "$OUT" || true
  fi
fi

if [[ -x "$ROOT/Scripts/sync-release-manifest.sh" ]] && [[ -f "$OUT" ]]; then
  "$ROOT/Scripts/sync-release-manifest.sh" || true
fi

echo ""
echo "Done: $OUT"
ls -lh "$OUT"