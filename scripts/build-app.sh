#!/usr/bin/env bash
set -euo pipefail

project_root="$(cd "$(dirname "$0")/.." && pwd)"
app_root="$project_root/build/三國志英傑傳啟動器.app"
legacy_app_root="$project_root/build/Sanguo Eiketsuden.app"
contents_root="$app_root/Contents"
iconset_root="$project_root/build/AppIcon.iconset"

cd "$project_root"

swift test
swift build -c release

rm -rf "$app_root" "$legacy_app_root" "$iconset_root"
mkdir -p "$contents_root/MacOS" "$contents_root/Resources"

cp ".build/release/SanguoEiketsudenLauncher" \
    "$contents_root/MacOS/SanguoEiketsudenLauncher"
cp "Resources/Info.plist" "$contents_root/Info.plist"
cp "Resources/CampaignGuide.md" "$contents_root/Resources/CampaignGuide.md"
if [[ -f "Resources/cover.jpg" ]]; then
    cp "Resources/cover.jpg" "$contents_root/Resources/cover.jpg"
fi
ditto "SGYJ" "$contents_root/Resources/SGYJ"

swift "Tools/GenerateIcon.swift" "$iconset_root"
iconutil -c icns "$iconset_root" -o "$contents_root/Resources/AppIcon.icns"
rm -rf "$iconset_root"

codesign --force --deep --sign - "$app_root"
codesign --verify --deep --strict "$app_root"

echo "$app_root"
