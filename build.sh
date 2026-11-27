#!/bin/zsh
set -e
cd "${0:A:h}"

app=Owly.app
swift build -c release
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp Info.plist "$app/Contents/"
cp Resources/* "$app/Contents/Resources/"
cp .build/release/Owly "$app/Contents/MacOS/Owly"
codesign --force --sign - "$app"
echo "Built ${0:A:h}/$app"

# Upload the debug symbols, so that Sentry shows function names and lines in crash reports.
SENTRY_ORG=sentry-sdks SENTRY_PROJECT=ab-nosleep "$HOME/.local/bin/sentry" \
    debug-files upload --include-sources .build/release/Owly.dSYM
