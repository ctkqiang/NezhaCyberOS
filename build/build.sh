#!/bin/sh
set -eu

repo=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
work="$repo/.work"
dist="$repo/dist"
image="nezha-cyber-os-amd64"

if [ "$(id -u)" -ne 0 ]; then
    if command -v sudo >/dev/null 2>&1; then
        exec sudo -E "$0" "$@"
    fi
    echo "build: root is required for debootstrap and live-build" >&2
    exit 1
fi

if [ ! -f /etc/debian_version ]; then
    echo "build: run this on Debian 13 (trixie) or a matching container" >&2
    exit 1
fi

missing=""
for tool in lb debootstrap mksquashfs xorriso grub-mkimage mcopy; do
    command -v "$tool" >/dev/null 2>&1 || missing="$missing $tool"
done
if [ -n "$missing" ]; then
    echo "build: missing tools:$missing" >&2
    echo "build: apt-get install live-build debootstrap squashfs-tools xorriso grub-pc-bin grub-efi-amd64-bin mtools dosfstools" >&2
    exit 1
fi

case "$(uname -m)" in
    x86_64|amd64)
        ;;
    *)
        echo "build: this configuration targets amd64; host is $(uname -m)" >&2
        exit 1
        ;;
esac

echo "==> preparing $work"
rm -rf -- "$work"
install -d "$work"
cp -a "$repo/auto" "$repo/config" "$work/"

echo "==> configuring live-build"
(
    cd "$work"
    ./auto/config
)

echo "==> building image"
(
    cd "$work"
    lb build 2>&1 | tee build.log
)

shipped=$(find "$work" -maxdepth 1 -name '*.hybrid.iso' -print -quit)
if [ -z "$shipped" ] || [ ! -s "$shipped" ]; then
    echo "build: no hybrid ISO was produced; see $work/build.log" >&2
    exit 1
fi

install -d "$dist"
cp -f "$shipped" "$dist/$image.iso"
cp -f "$work/build.log" "$dist/build.log" 2>/dev/null || true

(
    cd "$dist"
    sha256sum "$image.iso" > "$image.iso.sha256"
)

printf '\nISO: %s\nSHA: %s\n' "$dist/$image.iso" "$dist/$image.iso.sha256"
