#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
: "${THEOS:?THEOS must point to the cloned roothide/theos checkout}"
[[ -x "$THEOS/bin/make" || -d "$THEOS/makefiles" ]] || { echo "ERROR: invalid THEOS directory: $THEOS" >&2; exit 1; }
command -v make >/dev/null
command -v dpkg-deb >/dev/null

cd "$ROOT"
rm -rf packages dist
mkdir -p dist

build_one() {
  local scheme="$1" arch="$2" deb_arch="$3"
  local -a debs
  rm -rf packages
  make clean THEOS_PACKAGE_SCHEME="$scheme" ARCHS="$arch" SDKVERSION=16.5
  make package THEOS_PACKAGE_SCHEME="$scheme" ARCHS="$arch" SDKVERSION=16.5 FINALPACKAGE=1
  shopt -s nullglob
  debs=(packages/*.deb)
  shopt -u nullglob
  if (( ${#debs[@]} != 1 )); then
    echo "ERROR: $scheme/$arch must produce exactly one .deb; found ${#debs[@]}" >&2
    printf '  %s\n' "${debs[@]}" >&2
    exit 1
  fi
  local actual_arch
  actual_arch="$(dpkg-deb -f "${debs[0]}" Architecture)"
  if [[ "$actual_arch" != "$deb_arch" ]]; then
    echo "ERROR: $scheme package Architecture=$actual_arch; expected $deb_arch" >&2
    exit 1
  fi
  cp "${debs[0]}" dist/
  echo "Built separate $scheme package: $(basename "${debs[0]}")"
}

# Build each scheme from a clean tree: scheme-specific object files, install
# prefixes, package architecture, and dylib install_names must never mix.
build_one rootless arm64 iphoneos-arm64
build_one roothide arm64e iphoneos-arm64e
[[ "$(find dist -maxdepth 1 -type f -name '*.deb' | wc -l | tr -d ' ')" == 2 ]]
python3 Tools/verify-packages.py --packages dist
