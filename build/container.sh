#!/bin/sh
set -eu

repo=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
dist="$repo/dist"
host_os=$(uname -s)
host_arch=$(uname -m)

case "$host_arch" in
    x86_64|amd64)
        default_arch=amd64
        ;;
    arm64|aarch64)
        default_arch=arm64
        ;;
    *)
        echo "container-build: unsupported host architecture '$host_arch'" >&2
        exit 1
        ;;
esac

target_arch=${1:-${NEZHA_ARCH:-$default_arch}}

start_daemon() {
    if [ "$host_os" != "Darwin" ]; then
        return 1
    fi

    if command -v colima >/dev/null 2>&1; then
        if ! colima status >/dev/null 2>&1; then
            echo "==> starting colima" >&2
            colima start
        fi
        export DOCKER_HOST="unix://$HOME/.colima/default/docker.sock"
        if docker info >/dev/null 2>&1; then
            return 0
        fi
    fi

    if [ -d /Applications/Docker.app ]; then
        echo "==> starting Docker Desktop" >&2
        open -a Docker >/dev/null 2>&1 || true
    else
        return 1
    fi

    i=0
    while [ "$i" -lt 60 ]; do
        if docker info >/dev/null 2>&1; then
            return 0
        fi
        sleep 2
        i=$((i + 1))
    done
    return 1
}

runtime=""
if command -v docker >/dev/null 2>&1 && docker info >/dev/null 2>&1; then
    runtime=docker
elif command -v podman >/dev/null 2>&1 && podman info >/dev/null 2>&1; then
    runtime=podman
else
    start_daemon || true
    if command -v docker >/dev/null 2>&1 && docker info >/dev/null 2>&1; then
        runtime=docker
    elif command -v podman >/dev/null 2>&1 && podman info >/dev/null 2>&1; then
        runtime=podman
    fi
fi

if [ -z "$runtime" ]; then
    cat >&2 <<MESSAGE
container-build: no working Linux container runtime.

On macOS install one of:
  brew install colima docker
  colima start
or install Docker Desktop / Podman Desktop and start it.

On Linux install podman or docker and make sure your user can run it.
MESSAGE
    exit 1
fi

install -d "$dist"

echo "==> host: $host_os/$host_arch, target: $target_arch, runtime: $runtime" >&2
echo "==> running Debian 13 build container (privileged for chroot/live-build)" >&2

"$runtime" run --rm --privileged --platform "linux/$target_arch" \
    -e NEZHA_ARCH="$target_arch" \
    -e NEZHA_IN_CONTAINER=1 \
    -v "$repo:/src:ro" \
    -v "$dist:/out" \
    debian:trixie bash -lc '
set -eu
export DEBIAN_FRONTEND=noninteractive

apt-get update -qq
apt-get install -y -qq --no-install-recommends \
    ca-certificates live-build debootstrap squashfs-tools xorriso \
    grub-common mtools dosfstools

case "$NEZHA_ARCH" in
    amd64)
        apt-get install -y -qq --no-install-recommends grub-pc-bin grub-efi-amd64-bin
        ;;
    arm64)
        apt-get install -y -qq --no-install-recommends grub-efi-arm64-bin
        ;;
    *)
        echo "unsupported target architecture: $NEZHA_ARCH" >&2
        exit 1
        ;;
esac

install -d /build
cp -a /src/auto /src/config /src/build /build/
cd /build
./build/build.sh

cp -f /build/dist/nezha-cyber-os-"$NEZHA_ARCH".iso /out/
if [ -f /build/dist/nezha-cyber-os-"$NEZHA_ARCH".iso.sha256 ]; then
    cp -f /build/dist/nezha-cyber-os-"$NEZHA_ARCH".iso.sha256 /out/
fi
if [ -f /build/dist/build.log ]; then
    cp -f /build/dist/build.log /out/build.log
fi
'
