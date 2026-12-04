#!/usr/bin/env bash
# Usage: install-netcoredbg.sh <target-dir>; installs the pinned netcoredbg release for linux-amd64 or osx-arm64.
set -euo pipefail
version=3.2.0-1092
dest="$1"; mkdir -p "$dest"
case "$(uname -s)-$(uname -m)" in
  Linux-x86_64) curl -fsSL "https://github.com/Samsung/netcoredbg/releases/download/$version/netcoredbg-linux-amd64.tar.gz" | tar -xz -C "$dest" --strip-components=1 ;;
  Darwin-arm64)
    tmp="$(mktemp -d)"
    curl -fsSL -o "$tmp/n.zip" "https://github.com/Samsung/netcoredbg/releases/download/$version/netcoredbg-osx-arm64.zip"
    unzip -q "$tmp/n.zip" -x '__MACOSX/*' -d "$tmp/x"
    cp -R "$tmp/x/netcoredbg/." "$dest/"
    rm -rf "$tmp" ;;
  *) echo "unsupported platform"; exit 1 ;;
esac
"$dest/netcoredbg" --version | head -3
