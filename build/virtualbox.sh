#!/bin/sh
set -eu

repo=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
iso=${1:-}
host_os=$(uname -s)
host_arch=$(uname -m)

[ -n "$iso" ] || { echo "virtualbox: pass an ISO path, or run: make vm" >&2; exit 2; }
[ -f "$iso" ] || { echo "virtualbox: ISO not found: $iso" >&2; exit 1; }
iso=$(CDPATH= cd -- "$(dirname -- "$iso")" && pwd)/$(basename -- "$iso")

if ! command -v VBoxManage >/dev/null 2>&1; then
    echo "virtualbox: VBoxManage not found. Install VirtualBox first." >&2
    exit 1
fi

case "$host_arch" in
    arm64|aarch64)
        if printf '%s' "$iso" | grep -q 'arm64'; then
            ostype=Debian_arm64
            firmware=efi
        else
            echo "virtualbox: this Apple Silicon Mac can only boot arm64 guests." >&2
            echo "virtualbox: rebuild with: make build NEZHA_ARCH=arm64" >&2
            exit 1
        fi
        ;;
    x86_64|amd64)
        if printf '%s' "$iso" | grep -q 'arm64'; then
            echo "virtualbox: an arm64 ISO cannot be booted by an x86_64 VirtualBox host." >&2
            exit 1
        fi
        ostype=Debian_64
        firmware=bios
        ;;
    *)
        ostype=Debian_64
        firmware=bios
        ;;
esac

vm_name=${NEZHA_VM_NAME:-"NezhaCyberOS-$host_arch"}
vm_memory=${NEZHA_VM_MEMORY:-4096}
vm_cpus=${NEZHA_VM_CPUS:-4}

if VBoxManage list vms | grep -q "\"$vm_name\""; then
    cat >&2 <<MESSAGE
virtualbox: VM '$vm_name' already exists.

Either start it:
  VBoxManage startvm '$vm_name' --type gui

or delete it and recreate:
  VBoxManage unregistervm '$vm_name' --delete
  make vm

You can also pick another name:
  NEZHA_VM_NAME=NezhaCyberOS-test make vm
MESSAGE
    exit 1
fi

echo "==> creating VirtualBox VM: $vm_name ($ostype, $firmware, ${vm_memory}MB)" >&2
VBoxManage createvm --name "$vm_name" --ostype "$ostype" --register >/dev/null
VBoxManage modifyvm "$vm_name" \
    --firmware "$firmware" \
    --memory "$vm_memory" \
    --cpus "$vm_cpus" \
    --vram 128 \
    --graphicscontroller vmsvga \
    --nic1 nat \
    --audio-enabled on \
    --boot1 dvd \
    --boot2 none \
    --boot3 none \
    --boot4 none >/dev/null

VBoxManage storagectl "$vm_name" --name SATA --add sata --controller IntelAhci >/dev/null
VBoxManage storageattach "$vm_name" \
    --storagectl SATA \
    --port 0 \
    --device 0 \
    --type dvddrive \
    --medium "$iso" >/dev/null

echo "==> starting $vm_name" >&2
VBoxManage startvm "$vm_name" --type gui

cat <<MESSAGE

VirtualBox VM started: $vm_name
Live login: nezha / nezha

On a Mac, the guest SUPER key is the left Command key.
If Hyprland fails to start under VirtualBox, the virtual GPU is the
likely cause. Boot with the GRUB parameter nezha.nogui=1 for a console,
then run start-hyprland to inspect the error.

If the window drops to the EDK II UEFI shell with
"map: No mapping found", this VirtualBox build does not expose the
optical drive to its UEFI firmware. The ISO is still valid. Use
UTM/QEMU on Apple Silicon, or an Intel host, for VirtualBox testing.

MESSAGE
