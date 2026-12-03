#!/usr/bin/env bash
# Builds a release and packs it into build/dist/AWS-Desktop-<version>-linux-x64.tar.gz.
# Run on Linux with the Flutter Linux build dependencies installed.
#
# Usage: ./scripts/package_linux.sh
set -euo pipefail
cd "$(dirname "$0")/.."

if command -v fvm >/dev/null 2>&1; then FLUTTER=(fvm flutter); else FLUTTER=(flutter); fi
version=$(sed -n 's/^version:[[:space:]]*\([^+[:space:]]*\).*/\1/p' pubspec.yaml)

"${FLUTTER[@]}" build linux --release

dist="build/dist"
mkdir -p "$dist"
archive="$dist/AWS-Desktop-$version-linux-x64.tar.gz"
rm -f "$archive"
# One AWS-Desktop folder inside, holding the aws_desktop binary, lib/ and data/.
tar -czf "$archive" -C build/linux/x64/release --transform 's,^bundle,AWS-Desktop,' bundle
echo "Created $archive"
