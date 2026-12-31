#!/bin/zsh
# Builds build/DialBridge.app (universal: Apple Silicon + Intel) and build/DialBridge-<version>.zip.
#   ./build.sh                 ad-hoc signed
#   SIGN_IDENTITY="Developer ID Application: …" ./build.sh
set -euo pipefail
cd "${0:A:h}"
VERSION=${VERSION:-0.3.1}
out=build; app=$out/DialBridge.app
rm -rf "$app"; mkdir -p "$app/Contents/MacOS" "$out/obj"
for arch in arm64 x86_64; do
  swiftc -O -swift-version 5 -target $arch-apple-macos13 Sources/*.swift -o "$out/obj/DialBridge-$arch"
done
lipo -create "$out"/obj/DialBridge-{arm64,x86_64} -output "$app/Contents/MacOS/DialBridge"
sed "s/VERSION/$VERSION/g" Resources/Info.plist > "$app/Contents/Info.plist"
mkdir -p "$app/Contents/Resources" && cp -R Resources/Fonts "$app/Contents/Resources/"
"$app/Contents/MacOS/DialBridge" --selftest
xattr -cr "$app"
codesign --force --options runtime --timestamp=none -s "${SIGN_IDENTITY:--}" "$app"
codesign --verify --strict "$app"
(cd $out && rm -f DialBridge-$VERSION.zip && ditto -c -k --keepParent DialBridge.app DialBridge-$VERSION.zip)
echo "built $app ($VERSION)"
