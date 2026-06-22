#!/bin/bash
# Builds CutePaste.app from the Swift sources. No Xcode project needed.
set -euo pipefail

cd "$(dirname "$0")"

APP="build/CutePaste.app"
MACOS_DIR="$APP/Contents/MacOS"
RES_DIR="$APP/Contents/Resources"

echo "==> Cleaning"
rm -rf "$APP"
mkdir -p "$MACOS_DIR" "$RES_DIR"

echo "==> Compiling"
swiftc -O \
    Sources/CutePaste/*.swift \
    -o "$MACOS_DIR/CutePaste" \
    -framework AppKit \
    -framework CoreGraphics \
    -framework ImageIO \
    -framework ApplicationServices

echo "==> Bundling"
cp Resources/Info.plist "$APP/Contents/Info.plist"

# Ship any default characters that live in the repo's Resources/Characters.
if [ -d "Resources/Characters" ]; then
    cp -R "Resources/Characters" "$RES_DIR/Characters"
fi

# Sign with a STABLE identity so the Accessibility grant survives rebuilds.
# Ad-hoc signatures change every build and silently drop the grant.
# Override by exporting SIGN_IDENTITY before running, or it falls back to ad-hoc.
SIGN_IDENTITY="${SIGN_IDENTITY:-7C234B023854718DDC58CE36DF2659B801FF702D}"
echo "==> Signing with identity: $SIGN_IDENTITY"
if ! codesign --force --sign "$SIGN_IDENTITY" "$APP" 2>/dev/null; then
    echo "    (stable identity unavailable — falling back to ad-hoc; grant may reset)"
    codesign --force --sign - "$APP" >/dev/null 2>&1 || true
fi

echo ""
echo "Built: $APP"
echo "Run it with:  open \"$APP\"     (or ./run.sh)"
