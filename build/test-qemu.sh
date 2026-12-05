#!/bin/sh
set -eu

repo=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
iso=""
window=0
timeout=420
mnt=""
qemu_pid=""

usage() {
    printf '%s\n' \
        "usage: $0 [--window] [--timeout SECONDS] [ISO]" \
        "" \
        "Boots the ISO with the guest smoke test enabled and exits non-zero" \
        "when any guest check fails. --window shows the QEMU display." >&2
}

while [ "$#" -gt 0 ]; do
    case "$1" in
        --window)
            window=1
            ;;
        --timeout)
            shift
            [ "$#" -gt 0 ] || { usage; exit 2; }
            timeout="$1"
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        -*)
            echo "test-qemu: unknown option $1" >&2
            usage
            exit 2
            ;;
        *)
            if [ -n "$iso" ]; then
                echo "test-qemu: only one ISO may be given" >&2
                exit 2
            fi
            iso="$1"
            ;;
    esac
    shift
done

[ -n "$iso" ] || iso="$repo/dist/nezha-cyber-os-amd64.iso"
[ -f "$iso" ] || { echo "test-qemu: ISO not found: $iso" >&2; exit 1; }
case "$iso" in
    *arm64*)
        echo "test-qemu: the QEMU smoke harness currently supports amd64 only." >&2
        echo "test-qemu: on Apple Silicon use UTM/QEMU or an Intel host for arm64." >&2
        exit 2
        ;;
esac

qemu=$(command -v qemu-system-x86_64 2>/dev/null || true)
if [ -z "$qemu" ]; then
    echo "test-qemu: qemu-system-x86_64 is required" >&2
    exit 1
fi

tmp=$(mktemp -d "${TMPDIR:-/tmp}/nezha-qemu.XXXXXX")
log="$tmp/serial.log"

cleanup() {
    if [ -n "$qemu_pid" ] && kill -0 "$qemu_pid" 2>/dev/null; then
        kill "$qemu_pid" 2>/dev/null || true
        wait "$qemu_pid" 2>/dev/null || true
    fi
    if [ -n "$mnt" ]; then
        hdiutil detach "$mnt" >/dev/null 2>&1 || true
    fi
    rm -rf -- "$tmp"
}
trap cleanup EXIT INT TERM

extract_live() {
    mkdir -p "$tmp/live"
    case "$(uname -s)" in
        Darwin)
            mnt="$tmp/iso"
            mkdir -p "$mnt"
            hdiutil attach -readonly -nobrowse -mountpoint "$mnt" "$iso" >/dev/null
            cp -L "$mnt/live/vmlinuz" "$tmp/live/vmlinuz" 2>/dev/null ||
                cp -L "$(ls "$mnt"/live/vmlinuz-* 2>/dev/null | head -n 1)" "$tmp/live/vmlinuz"
            cp -L "$mnt/live/initrd.img" "$tmp/live/initrd.img" 2>/dev/null ||
                cp -L "$(ls "$mnt"/live/initrd.img-* 2>/dev/null | head -n 1)" "$tmp/live/initrd.img"
            hdiutil detach "$mnt" >/dev/null 2>&1 || true
            mnt=""
            ;;
        Linux)
            if command -v xorriso >/dev/null 2>&1; then
                xorriso -osirrox on -indev "$iso" -extract /live "$tmp/live" >/dev/null 2>&1 ||
                    xorriso -osirrox on -indev "$iso" -extract /live "$tmp" >/dev/null 2>&1
            elif command -v 7z >/dev/null 2>&1; then
                7z x -y -o"$tmp" "$iso" live >/dev/null
            else
                echo "test-qemu: install xorriso or 7z to extract the kernel" >&2
                exit 1
            fi
            ;;
        *)
            echo "test-qemu: unsupported platform $(uname -s)" >&2
            exit 1
            ;;
    esac

    kernel=$(find "$tmp" -name 'vmlinuz*' -type f -print | head -n 1)
    initrd=$(find "$tmp" -name 'initrd*' -type f -print | head -n 1)
    [ -n "$kernel" ] || { echo "test-qemu: kernel not found in ISO" >&2; exit 1; }
    [ -n "$initrd" ] || { echo "test-qemu: initrd not found in ISO" >&2; exit 1; }
}

extract_live

cmdline=$(cat "$repo/config/boot/live.cmdline")
cmdline="$cmdline nezha.smoke=1 live-media=/dev/sr0 console=ttyS0,115200 console=tty0"

accel=""
cpu="max"
case "$(uname -s)" in
    Linux)
        if [ -w /dev/kvm ]; then
            accel="-enable-kvm"
            cpu="host"
        else
            accel="-accel tcg,thread=multi"
        fi
        ;;
    Darwin)
        if [ "$(uname -m)" = "x86_64" ]; then
            accel="-accel hvf"
            cpu="host"
        else
            accel="-accel tcg,thread=multi"
        fi
        ;;
esac

set -- "$qemu" \
    -name nezha-smoke \
    -machine q35 \
    -m 4096 \
    -smp 2 \
    -cpu "$cpu" \
    -kernel "$kernel" \
    -initrd "$initrd" \
    -append "$cmdline" \
    -drive "file=$iso,media=cdrom,readonly=on" \
    -device virtio-rng-pci \
    -netdev user,id=n0 \
    -device virtio-net-pci,netdev=n0,mac=52:54:00:6e:7a:01 \
    -no-reboot \
    -monitor none \
    -serial "file:$log" \
    -pidfile "$tmp/qemu.pid"

if [ -n "$accel" ]; then
    set -- "$@" "$accel"
fi

if [ "$window" -eq 1 ]; then
    set -- "$@" -device virtio-vga
else
    set -- "$@" -display none -device virtio-gpu-pci
fi

printf '==> booting %s (timeout %ss)\n' "$iso" "$timeout"
"$@" >"$tmp/qemu.out" 2>&1 &
qemu_pid=$!

start=$(date +%s)
while kill -0 "$qemu_pid" 2>/dev/null; do
    now=$(date +%s)
    if [ $((now - start)) -ge "$timeout" ]; then
        echo "test-qemu: timed out after ${timeout}s" >&2
        break
    fi
    if grep -q 'NEZHA-SMOKE: RESULT' "$log" 2>/dev/null; then
        sleep 4
        break
    fi
    sleep 2
done

if kill -0 "$qemu_pid" 2>/dev/null; then
    kill "$qemu_pid" 2>/dev/null || true
fi
wait "$qemu_pid" 2>/dev/null || true
qemu_pid=""

if [ ! -s "$log" ]; then
    echo "test-qemu: guest produced no serial output" >&2
    tail -n 40 "$tmp/qemu.out" 2>/dev/null || true
    exit 1
fi

install -d "$repo/dist"
cp -f "$log" "$repo/dist/qemu-serial.log"

passes=$(grep -c '^NEZHA-SMOKE: PASS' "$log" 2>/dev/null || true)
fails=$(grep -c '^NEZHA-SMOKE: FAIL' "$log" 2>/dev/null || true)
passes=${passes:-0}
fails=${fails:-0}

grep '^NEZHA-SMOKE: FAIL' "$log" 2>/dev/null || true
printf '\n==> smoke summary: %s passed, %s failed\n' "$passes" "$fails"

if grep -q '^NEZHA-SMOKE: RESULT PASS' "$log" 2>/dev/null; then
    printf 'log: %s\n' "$log"
    exit 0
fi

printf '==> last serial output\n' >&2
tail -n 80 "$log" >&2 || true
exit 1
