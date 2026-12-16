#!/usr/bin/env bash
# Build an unsigned IPA locally on macOS.
# Requires: Xcode, XcodeGen (brew install xcodegen).
set -euo pipefail

cd "$(dirname "$0")/.."

if ! command -v xcodegen >/dev/null 2>&1; then
  echo "XcodeGen is required: brew install xcodegen" >&2
  exit 1
fi

xcodegen generate

xcodebuild \
  -project TailRemoteIOS.xcodeproj \
  -scheme TailRemote \
  -configuration Release \
  -sdk iphoneos \
  -destination 'generic/platform=iOS' \
  -derivedDataPath build \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  CODE_SIGN_ENTITLEMENTS="" \
  DEVELOPMENT_TEAM="" \
  build

APP="build/Build/Products/Release-iphoneos/TailRemote.app"
test -d "$APP"

rm -rf out
mkdir -p out/Payload
cp -R "$APP" out/Payload/
(cd out && zip -qry ../TailRemote-unsigned.ipa Payload)

shasum -a 256 TailRemote-unsigned.ipa > TailRemote-unsigned.ipa.sha256
ls -lh TailRemote-unsigned.ipa
cat TailRemote-unsigned.ipa.sha256
