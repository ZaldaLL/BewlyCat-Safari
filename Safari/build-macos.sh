#!/bin/bash
# Build only the Safari Web Extension and its minimal settings host.
# Input: the output of pnpm run build-safari. No Apple account is needed.
set -euo pipefail
cd "$(dirname "$0")/.."
root="$PWD"
web="$root/extension-safari"
out="${1:-$root/build-macos}"
if [[ ! -f "$web/manifest.json" || ! -s "$web/dist/background/index.js" ]]; then
  echo "Run pnpm run build-safari in the project root first." >&2
  exit 1
fi
mkdir -p "$out"
out="$(cd "$out" && pwd)"
# Sign on a local volume. File Provider adds Finder metadata in cloud-synced folders.
build="$(mktemp -d -t BewlyCatSigning)"
trap 'rm -rf "$build"' EXIT
version="$(plutil -extract version raw -o - "$web/manifest.json")"
appName="BewlyCat Safari"
app="$build/$appName.app"
ext="$app/Contents/PlugIns/BewlyCat.appex"
appId="local.bewlycat.Safari"
zipName="BewlyCat-$version-Safari.zip"
if [[ -e "$out/$appName.app" || -e "$out/$zipName" || -e "$out/BewlyCat-macOS-$version.zip" ]]; then
  echo "Choose an empty destination directory to avoid replacing an existing build." >&2
  exit 1
fi
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" "$ext/Contents/MacOS"
ditto --norsrc --noextattr "$web" "$ext/Contents/Resources"
cp "$root/LICENSE" "$ext/Contents/Resources/LICENSE.txt"
( cd "$ext/Contents/Resources" && /usr/bin/zip -X -q -r "$build/$zipName" manifest.json dist assets LICENSE.txt )
/usr/bin/unzip -tq "$build/$zipName"

# Standard macOS Info.plist and app-extension metadata.
python3 - "$app" "$ext" "$version" "$appId" "$build" <<'PY'
from pathlib import Path
import plistlib,sys
app,ext,version,app_id,build=sys.argv[1:]
common = dict(CFBundleInfoDictionaryVersion="6.0", CFBundleDevelopmentRegion="zh_CN",
              CFBundleSupportedPlatforms=["MacOSX"], LSMinimumSystemVersion="15.0",
              CFBundleShortVersionString=version, CFBundleVersion=version)
for folder, values in [
    (app, dict(CFBundleIdentifier=app_id, CFBundleExecutable="BewlyCatSafari",
               CFBundleDisplayName="BewlyCat Safari", CFBundleName="BewlyCat Safari",
               CFBundlePackageType="APPL", CFBundleIconFile="AppIcon.icns",
               NSPrincipalClass="NSApplication", NSHighResolutionCapable=True,
               LSApplicationCategoryType="public.app-category.utilities")),
    (ext, dict(CFBundleIdentifier=app_id+".Extension", CFBundleName="BewlyCat",
               CFBundleDisplayName="BewlyCat", CFBundleExecutable="BewlyCatExtension",
               CFBundlePackageType="XPC!",
               NSExtension=dict(NSExtensionPointIdentifier="com.apple.Safari.web-extension",
                                NSExtensionPrincipalClass="SafariWebExtensionHandler")))
]:
    (Path(folder)/'Contents'/'Info.plist').write_bytes(plistlib.dumps({**common, **values}))
(Path(build)/'sandbox.entitlements').write_bytes(plistlib.dumps({'com.apple.security.app-sandbox':True}))
PY
plutil -lint "$app/Contents/Info.plist" "$ext/Contents/Info.plist"
# Convert the upstream icon to an Apple icon set.
mkdir -p "$build/AppIcon.iconset"
for size in 16 32 128 256 512; do
  for scale in 1 2; do
    suffix=""
    if [[ "$scale" == 2 ]]; then suffix="@2x"; fi
    px=$((size*scale))
    sips -z "$px" "$px" "$web/assets/icon-512.png" --out "$build/AppIcon.iconset/icon_${size}x${size}${suffix}.png" >/dev/null
  done
done
iconutil -c icns "$build/AppIcon.iconset" -o "$app/Contents/Resources/AppIcon.icns"
xcrun swiftc -swift-version 5 -parse-as-library -O -warnings-as-errors -target "$(uname -m)-apple-macosx15.0" \
   "$root/Safari/Host.swift" -o "$app/Contents/MacOS/BewlyCatSafari"
xcrun clang -mmacosx-version-min=15.0 -Wall -Werror -Os -fobjc-arc -fapplication-extension \
   -framework Foundation -framework SafariServices -Wl,-e,_NSExtensionMain \
   "$root/Safari/SafariWebExtensionHandler.m" -o "$ext/Contents/MacOS/BewlyCatExtension"
for item in "$ext" "$app"; do
  codesign --force --sign - --timestamp=none --entitlements "$build/sandbox.entitlements" "$item"
done
codesign --verify --deep --strict --verbose=2 "$app"
ditto -c -k --keepParent --norsrc --noextattr "$app" "$build/BewlyCat-macOS-$version.zip"
mv "$app" "$build/$zipName" "$build/BewlyCat-macOS-$version.zip" "$out/"
printf 'Built %s and %s in %s\n' "$appName.app" "$zipName" "$out"
