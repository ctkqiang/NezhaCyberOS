#!/bin/sh
set -eu

repo=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
host_os=$(uname -s)
host_arch_raw=$(uname -m)

case "$host_arch_raw" in
    x86_64|amd64)
        host_arch=amd64
        ;;
    arm64|aarch64)
        host_arch=arm64
        ;;
    *)
        host_arch="$host_arch_raw"
        ;;
esac

target_arch=${NEZHA_ARCH:-$host_arch}
case "$target_arch" in
    amd64|x86_64)
        target_arch=amd64
        ;;
    arm64|aarch64)
        target_arch=arm64
        ;;
    *)
        echo "build: unsupported target architecture '$target_arch'" >&2
        exit 1
        ;;
esac

native=no
if [ "$host_os" = "Linux" ] && [ -f /etc/debian_version ] && [ "$host_arch" = "$target_arch" ]; then
    native=yes
fi

if [ "${NEZHA_IN_CONTAINER:-0}" != "1" ] && [ "$native" = "no" ]; then
    exec "$repo/build/container.sh" "$target_arch"
fi

if [ "$host_os" != "Linux" ] || [ ! -f /etc/debian_version ]; then
    echo "build: inside a container but not a Debian environment" >&2
    exit 1
fi

if [ "$host_arch" != "$target_arch" ]; then
    echo "build: cross-architecture native build is not supported ($host_arch -> $target_arch)" >&2
    exit 1
fi

if [ "$(id -u)" -ne 0 ]; then
    if [ "${NEZHA_IN_CONTAINER:-0}" = "1" ]; then
        echo "build: container build must run as root" >&2
        exit 1
    fi
    if command -v sudo >/dev/null 2>&1; then
        exec sudo -E "$0" "$@"
    fi
    echo "build: root is required for debootstrap and live-build" >&2
    exit 1
fi

missing=""
for tool in lb debootstrap mksquashfs xorriso grub-mkimage mcopy mkfs.vfat; do
    command -v "$tool" >/dev/null 2>&1 || missing="$missing $tool"
done
if [ -n "$missing" ]; then
    echo "build: missing tools:$missing" >&2
    case "$target_arch" in
        amd64)
            echo "build: apt-get install live-build debootstrap squashfs-tools xorriso grub-pc-bin grub-efi-amd64-bin mtools dosfstools" >&2
            ;;
        arm64)
            echo "build: apt-get install live-build debootstrap squashfs-tools xorriso grub-efi-arm64-bin mtools dosfstools" >&2
            ;;
    esac
    exit 1
fi

work="$repo/.work"
dist="$repo/dist"
image="nezha-cyber-os-$target_arch"

echo "==> host: $host_os/$host_arch, target: $target_arch, strategy: native" >&2

echo "==> preparing $work"
rm -rf -- "$work"
install -d "$work"
cp -a "$repo/auto" "$repo/config" "$work/"

echo "==> configuring live-build"
(
    cd "$work"
    NEZHA_ARCH="$target_arch" ./auto/config
)

echo "==> building image"
(
    cd "$work"
    lb build 2>&1 | tee build.log
)

shipped=$(find "$work" -maxdepth 1 \( -name '*.hybrid.iso' -o -name '*.iso' \) -print | head -n 1)
if [ -z "$shipped" ] || [ ! -s "$shipped" ]; then
    echo "build: no ISO was produced; see $work/build.log" >&2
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
