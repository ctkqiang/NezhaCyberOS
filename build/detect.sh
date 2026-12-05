#!/bin/sh
set -eu

repo=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
host_os=$(uname -s)
host_arch=$(uname -m)

case "$host_arch" in
    x86_64|amd64)
        target_arch=amd64
        ;;
    arm64|aarch64)
        target_arch=arm64
        ;;
    *)
        target_arch="$host_arch"
        ;;
esac

target_arch=${NEZHA_ARCH:-$target_arch}

if [ -f /etc/debian_version ]; then
    debian=yes
else
    debian=no
fi

runtime=none
if command -v docker >/dev/null 2>&1 && docker info >/dev/null 2>&1; then
    runtime=docker
elif command -v podman >/dev/null 2>&1 && podman info >/dev/null 2>&1; then
    runtime=podman
elif command -v colima >/dev/null 2>&1; then
    if DOCKER_HOST="unix://$HOME/.colima/default/docker.sock" docker info >/dev/null 2>&1; then
        runtime="docker (colima)"
    elif colima status >/dev/null 2>&1; then
        runtime="colima (running, no docker socket)"
    else
        runtime="colima (stopped)"
    fi
fi

if [ "$host_os" = "Linux" ] && [ "$debian" = "yes" ] && [ "$host_arch" = "$target_arch" ]; then
    strategy=native
elif [ "$runtime" = "none" ]; then
    strategy=unsupported
else
    strategy=container
fi

cat <<DETECT
repo=$repo
host_os=$host_os
host_arch=$host_arch
target_arch=$target_arch
debian_host=$debian
container_runtime=$runtime
strategy=$strategy
iso=dist/nezha-cyber-os-$target_arch.iso
DETECT
