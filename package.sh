#!/bin/bash
# ./package.sh builds the local app; CI and release both exercise --universal.
set -euo pipefail
cd "$(dirname "$0")"

case ${1:-} in
  '') universal=0 ;;
  --universal) universal=1 ;;
  *) echo 'Usage: ./package.sh [--universal]' >&2; exit 2 ;;
esac

mkdir -p build
scratch="$(mktemp -d "$PWD/build/pack.XXXXXXXX")"
cleanup() {
  if [[ -e "$scratch/previous.app" && ! -e build/HyperNotch.app ]]; then
    if ! mv "$scratch/previous.app" build/HyperNotch.app; then
      printf 'Could not restore the previous build. Kept in %s/previous.app\n' "$scratch" >&2
      return
    fi
  fi
  rm -rf "$scratch"
}
trap cleanup EXIT
app="$scratch/HyperNotch.app"
exe="$app/Contents/MacOS/HyperNotch"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp Resources/Info.plist "$app/Contents/"
cp Resources/AppIcon.icns "$app/Contents/Resources/"
plutil -lint "$app/Contents/Info.plist"
[[ "$(plutil -extract CFBundleIdentifier raw "$app/Contents/Info.plist")" == dev.hypernotch.app ]]

if (( universal )); then
  # Use separate SwiftPM output directories, then sign once after joining.
  binaries=()
  for arch in arm64 x86_64; do
    args=(-c release --triple "$arch-apple-macosx14.0")
    swift build "${args[@]}"
    binaries+=("$(swift build "${args[@]}" --show-bin-path)/HyperNotch")
  done
  lipo -create "${binaries[@]}" -output "$exe"
else
  swift build -c release
  cp "$(swift build -c release --show-bin-path)/HyperNotch" "$exe"
fi

identity=-
if [[ ${CI:-} != true ]]; then
  # Preserve local developer signing when available; CI never needs a key.
  developer="$(security find-identity -v -p codesigning | awk -F '"' '/Apple Development/ && !chosen {print $2; chosen=1}')"
  identity=${developer:--}
fi
codesign --force --sign "$identity" "$app"
codesign --verify --deep --strict "$app"

if (( universal )); then
  # Exactly one top-level .app and one ZIP under the name expected by Update.
  archive=HyperNotch-macOS.zip
  (cd "$scratch" && zip -qry "$archive" HyperNotch.app)
  unzip -q "$scratch/$archive" -d "$scratch/check"
  restored="$scratch/check/HyperNotch.app"
  codesign --verify --deep --strict "$restored"
  cmp "$app/Contents/Info.plist" "$restored/Contents/Info.plist"
  cmp "$exe" "$restored/Contents/MacOS/HyperNotch"
  lipo "$restored/Contents/MacOS/HyperNotch" -verify_arch arm64 x86_64
  lipo -info "$restored/Contents/MacOS/HyperNotch"
fi

# Only replace our own local build output after all checks succeeded.
if [[ -e build/HyperNotch.app ]]; then
  mv build/HyperNotch.app "$scratch/previous.app"
fi
mv "$app" build/
if (( universal )); then mv -f "$scratch/$archive" build/; fi
printf 'Built %s/build/HyperNotch.app\n' "$PWD"
