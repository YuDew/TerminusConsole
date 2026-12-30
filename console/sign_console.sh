#!/bin/bash
# Sign TerminusConsole.app with a provisioning profile that includes the
# required App Group.  Usage:
#   ./sign_console.sh <TerminusConsole.app> <profile.mobileprovision> "<identity>" [entitlements]
# By default the profile's own Entitlements dictionary is used (which must
# contain group.com.cheng.terminus.console).  Passing a fourth argument uses
# that entitlements plist instead.

set -euo pipefail

if [ "$#" -lt 3 ]; then
    cat >&2 <<'USAGE'
usage: sign_console.sh <app> <profile.mobileprovision> "<codesign identity>" [entitlements]
example:
  ./sign_console.sh TerminusConsole.app ~/Downloads/Console.mobileprovision \
    "Apple Development: you@example.com (TEAMID)"
USAGE
    exit 2
fi

APP="$1"
PROFILE="$2"
IDENTITY="$3"
ENTITLEMENTS="${4:-}"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

if [ ! -d "$APP" ]; then
    echo "error: app bundle not found: $APP" >&2
    exit 1
fi
if [ ! -f "$PROFILE" ]; then
    echo "error: provisioning profile not found: $PROFILE" >&2
    exit 1
fi

PROFILE_PLIST="$(mktemp -t console-profile)"
EXTRACTED_ENTITLEMENTS="$(mktemp -t console-entitlements)"
cleanup() {
    rm -f "$PROFILE_PLIST" "$EXTRACTED_ENTITLEMENTS"
}
trap cleanup EXIT

security cms -D -i "$PROFILE" > "$PROFILE_PLIST"

if ! grep -q "group.com.cheng.terminus.console" "$PROFILE_PLIST"; then
    echo "error: provisioning profile does not contain group.com.cheng.terminus.console" >&2
    echo "       worse_query will not work without this App Group." >&2
    exit 1
fi

if [ -z "$ENTITLEMENTS" ]; then
    if ! /usr/bin/plutil -extract Entitlements xml1 -o "$EXTRACTED_ENTITLEMENTS" "$PROFILE_PLIST"; then
        echo "error: could not extract Entitlements from the profile" >&2
        exit 1
    fi
    ENTITLEMENTS="$EXTRACTED_ENTITLEMENTS"
fi

if [ ! -f "$ENTITLEMENTS" ]; then
    echo "error: entitlements file not found: $ENTITLEMENTS" >&2
    exit 1
fi

PROFILE_APP_ID="$(/usr/bin/plutil -extract Entitlements.application-identifier raw -o - "$PROFILE_PLIST" 2>/dev/null || true)"
APP_BUNDLE_ID="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Info.plist" 2>/dev/null || true)"
if [ -n "$PROFILE_APP_ID" ] && [ -n "$APP_BUNDLE_ID" ] && [[ "$PROFILE_APP_ID" != *".$APP_BUNDLE_ID" ]]; then
    echo "warning: profile App ID ($PROFILE_APP_ID) does not match bundle ID ($APP_BUNDLE_ID)" >&2
    echo "         the app may install with a different bundle identifier." >&2
fi

echo "app:          $APP"
echo "profile:      $PROFILE"
echo "identity:     $IDENTITY"
echo "entitlements: $ENTITLEMENTS"

cp "$PROFILE" "$APP/embedded.mobileprovision"

if [ -d "$APP/Frameworks" ]; then
    for item in "$APP"/Frameworks/*; do
        [ -e "$item" ] || continue
        echo "signing nested item: $item"
        codesign --force --sign "$IDENTITY" --timestamp=none "$item"
    done
fi

codesign --force --sign "$IDENTITY" --entitlements "$ENTITLEMENTS" \
    --timestamp=none "$APP"

echo "=== verify ==="
codesign --verify --deep --strict --verbose=2 "$APP"

echo "=== entitlements ==="
codesign -d --entitlements :- "$APP" 2>/dev/null || true

echo "signed: $APP"
