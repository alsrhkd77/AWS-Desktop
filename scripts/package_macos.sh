#!/usr/bin/env bash
# Builds a release and packs it into build/dist/AWS-Desktop-<version>-macos.zip.
#
# Unsigned by default; Gatekeeper then asks users to open it with
# right-click > Open the first time. To sign and notarize, set:
#   MACOS_SIGN_IDENTITY    e.g. "Developer ID Application: Name (TEAMID)"
#   MACOS_NOTARY_PROFILE   optional; a keychain profile made with
#                          `xcrun notarytool store-credentials`. Needs signing.
#
# Usage: ./scripts/package_macos.sh
set -euo pipefail
cd "$(dirname "$0")/.."

if command -v fvm >/dev/null 2>&1; then FLUTTER=(fvm flutter); else FLUTTER=(flutter); fi
version=$(sed -n 's/^version:[[:space:]]*\([^+[:space:]]*\).*/\1/p' pubspec.yaml)

"${FLUTTER[@]}" build macos --release

app="build/macos/Build/Products/Release/aws_desktop.app"
dist="build/dist"
mkdir -p "$dist"
zip="$dist/AWS-Desktop-$version-macos.zip"
rm -f "$zip"

if [[ -n "${MACOS_SIGN_IDENTITY:-}" ]]; then
  codesign --force --deep --options runtime --timestamp \
    --entitlements macos/Runner/Release.entitlements \
    --sign "$MACOS_SIGN_IDENTITY" "$app"
  codesign --verify --deep --strict "$app"
  echo "Signed with $MACOS_SIGN_IDENTITY"
  if [[ -n "${MACOS_NOTARY_PROFILE:-}" ]]; then
    ditto -c -k --keepParent "$app" "$zip"
    xcrun notarytool submit "$zip" --keychain-profile "$MACOS_NOTARY_PROFILE" --wait
    xcrun stapler staple "$app"
    rm -f "$zip"
    echo "Notarized and stapled"
  fi
else
  echo "Not signed: MACOS_SIGN_IDENTITY is not set."
fi

ditto -c -k --keepParent "$app" "$zip"
echo "Created $zip"
