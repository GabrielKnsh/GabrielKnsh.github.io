#!/bin/bash
# Roda NO MAC (do GitHub): monta.sh <pasta de saída> <Chave.swift> [CFBundleVersion]. Compila pros dois processadores, junta a tela e assina sem certificado (ad-hoc).
set -e; cd "$(dirname "$0")"; S="$1"; A="$S/Lab 404.app"; mkdir -p "$S" "$A/Contents/MacOS" "$A/Contents/Resources"
for a in arm64 x86_64; do swiftc -O -swift-version 5 -target $a-apple-macos12.0 fonte/Lab404.swift "$2" fonte/main.swift -o "$S/Lab404_$a" & P="$P $!"; done; for p in $P; do wait $p; done
lipo -create "$S/Lab404_arm64" "$S/Lab404_x86_64" -output "$A/Contents/MacOS/Lab404"; rm "$S/Lab404_arm64" "$S/Lab404_x86_64"; strip -x "$A/Contents/MacOS/Lab404"; cp fonte/Info.plist "$A/Contents/"; [ -n "$3" ] && plutil -replace CFBundleVersion -string "$3" "$A/Contents/Info.plist"
I="$S/i.iconset"; mkdir -p "$I"; for t in 16 32 128 256 512; do sips -z $t $t fonte/icone.png --out "$I/icon_${t}x$t.png" >/dev/null; sips -z $((t*2)) $((t*2)) fonte/icone.png --out "$I/icon_${t}x$t@2x.png" >/dev/null; done; iconutil -c icns "$I" -o "$A/Contents/Resources/icone.icns"; rm -r "$I"
cp -R tela "$A/Contents/Resources/tela"; xattr -cr "$A"; codesign --force --sign - --timestamp=none "$A"; codesign --verify --strict --all-architectures "$A"; echo "launcher de Mac montado: $(lipo -archs "$A/Contents/MacOS/Lab404"), $(du -sk "$A" | cut -f1) KB"
