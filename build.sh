#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
rm -rf Payload MovieBox.ipa
APP=Payload/MovieBox.app
mkdir -p "$APP"
SDK=$(xcrun --sdk iphoneos --show-sdk-path)
xcrun --sdk iphoneos swiftc -sdk "$SDK" -target arm64-apple-ios15.0 -parse-as-library -O App/MovieBox.swift -o "$APP/MovieBox" -framework UIKit -framework WebKit
cp App/Info.plist "$APP/Info.plist"
for entry in '120 AppIcon60@2x' '180 AppIcon60@3x' '152 AppIcon76@2x'; do
  read -r size name <<< "$entry"
  sips -z "$size" "$size" App/Icon.png --out "$APP/$name.png" >/dev/null
done
plutil -lint "$APP/Info.plist"
codesign --force --sign - "$APP"
zip -qry MovieBox.ipa Payload
unzip -t MovieBox.ipa
