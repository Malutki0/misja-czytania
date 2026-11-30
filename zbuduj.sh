#!/bin/zsh
# Buduje Misja czytania.app (bez Xcode): swiftc, ikona, Info.plist, podpis ad-hoc.
set -e
cd "$(dirname "$0")"
APP="build/Misja czytania.app"
rm -rf build && mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" build/tmp
swiftc -O -parse-as-library -target arm64-apple-macos15.0 Zrodla/*.swift -o "$APP/Contents/MacOS/MisjaCzytania"
swiftc -O narzedzia/ikona.swift -o build/tmp/ikona && build/tmp/ikona build/tmp/ikona.png
mkdir -p build/tmp/AppIcon.iconset
for s in 16 32 128 256 512; do
  sips -z $s $s build/tmp/ikona.png --out build/tmp/AppIcon.iconset/icon_${s}x${s}.png >/dev/null
  sips -z $((s*2)) $((s*2)) build/tmp/ikona.png --out build/tmp/AppIcon.iconset/icon_${s}x${s}@2x.png >/dev/null
done
iconutil -c icns build/tmp/AppIcon.iconset -o "$APP/Contents/Resources/AppIcon.icns"
cat > "$APP/Contents/Info.plist" <<PL
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleName</key><string>Misja czytania</string>
<key>CFBundleDisplayName</key><string>Misja czytania</string>
<key>CFBundleIdentifier</key><string>pl.piotrbanach.misjaczytania</string>
<key>CFBundleExecutable</key><string>MisjaCzytania</string>
<key>CFBundleIconFile</key><string>AppIcon</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.0</string>
<key>CFBundleVersion</key><string>1</string>
<key>LSMinimumSystemVersion</key><string>15.0</string>
<key>LSApplicationCategoryType</key><string>public.app-category.productivity</string>
<key>NSHighResolutionCapable</key><true/>
<key>NSCameraUsageDescription</key><string>Kamera służy do skanowania kodu kreskowego ISBN z tyłu książki.</string>
<key>CFBundleDevelopmentRegion</key><string>pl</string>
</dict></plist>
PL
codesign --force --deep -s - "$APP"
rm -rf build/tmp
echo "Gotowe: $APP"
