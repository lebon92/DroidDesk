#!/bin/bash
set -euo pipefail

# Resolve repository root dynamically (no hardcoded developer home paths)
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Termux packages URL base (Cloudflare CDN)
URL_BASE="https://packages-cf.termux.dev/apt/termux-main/pool/main"

# Packages we need to download
PACKAGES=(
    "w/wlroots/wlroots_0.17.4-1_aarch64.deb"
    "w/wayland/wayland_1.22.0-1_aarch64.deb"
    "l/libxkbcommon/libxkbcommon_1.7.0-1_aarch64.deb"
    "p/pixman/pixman_0.43.4-1_aarch64.deb"
    "l/libdrm/libdrm_2.4.120-1_aarch64.deb"
    "l/libffi/libffi_3.4.6_aarch64.deb"
)

# Output directories
JNILIBS_DIR="${SCRIPT_DIR}/app/android/app/src/main/jniLibs/arm64-v8a"
INCLUDE_DIR="${SCRIPT_DIR}/app/android/app/src/main/cpp/include"

mkdir -p "$JNILIBS_DIR" "$INCLUDE_DIR"

WORK_DIR="$(mktemp -d)"
trap 'rm -rf "$WORK_DIR"' EXIT
cd "$WORK_DIR"

# Pick available extractor (bsdtar on macOS/Linux, ar+tar fallback)
extract_deb() {
    local deb="$1"
    if command -v bsdtar >/dev/null 2>&1; then
        bsdtar -xf "$deb"
        bsdtar -xf data.tar.xz
    else
        ar x "$deb"
        tar -xf data.tar.xz
    fi
}

for pkg in "${PACKAGES[@]}"; do
    filename="$(basename "$pkg")"
    echo "Downloading $filename..."
    curl -4 -fsSL --max-time 30 "$URL_BASE/$pkg" -o "$filename"

    extract_deb "$filename"

    # Copy shared libraries & symlinks
    if [ -d "./data/data/com.termux/files/usr/lib" ]; then
        find ./data/data/com.termux/files/usr/lib -name "*.so*" -type f -exec cp {} "$JNILIBS_DIR/" \;
        find ./data/data/com.termux/files/usr/lib -name "*.so*" -type l -exec cp -a {} "$JNILIBS_DIR/" \;
    fi

    # Copy headers
    if [ -d "./data/data/com.termux/files/usr/include" ]; then
        cp -r ./data/data/com.termux/files/usr/include/* "$INCLUDE_DIR/"
    fi

    # Clean up extracted files before next package
    rm -rf data control.tar.* data.tar.* debian-binary "$filename"
done

echo "Done fetching wlroots dependencies!"
