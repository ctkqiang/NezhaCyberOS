<div align="center">

<img src="docs/assets/nezha-mark.svg" width="104" height="104" alt="Nezha Cyber OS mark">

<h1>哪吒网络安全 · Nezha Cyber OS</h1>

<p><b>业火为甲，莲花为刃。</b><br>
Forged in ember. Hardened by default.</p>

<p>
  <img src="https://img.shields.io/badge/base-Debian%2013%20trixie-a80030?style=for-the-badge&logo=debian&logoColor=white" alt="Debian 13">
  <img src="https://img.shields.io/badge/display-Wayland%20%2F%20Hyprland-2de2e6?style=for-the-badge" alt="Wayland and Hyprland">
  <img src="https://img.shields.io/badge/locale-zh__CN%20default-f5c451?style=for-the-badge" alt="zh_CN default">
  <img src="https://img.shields.io/badge/root-immutable%20%2F%20amnesic-ff3b1f?style=for-the-badge" alt="Immutable root">
  <img src="https://img.shields.io/badge/license-MIT-f5c451?style=for-the-badge" alt="MIT license">
</p>

<p>
  <a href="README.zh-CN.md">简体中文</a> ·
  <a href="docs/architecture.md">Architecture</a> ·
  <a href="docs/opsec.md">OpSec</a> ·
  <a href="docs/build.md">Build</a> ·
  <a href="https://www.ctkqiang.xin/NezhaCyberOS/">Website</a>
</p>

</div>

<a href="docs/assets/nezha-hero.jpg"><img src="docs/assets/nezha-hero.jpg" alt="Original Nezha-inspired ember, lotus and wind-fire wheel artwork"></a>

Nezha Cyber OS is a build recipe and live-image configuration for a small,
Chinese-first Debian 13 workstation built for security research. It is not a
fork of Debian and it is not a bundle of other people's offensive tooling. It
is the boring part done carefully: a read-only root, an amnesic session, a
Wayland desktop that feels alive, the compilers you need, and privacy defaults
that are on before you open a terminal.

The Nezha tool suite is yours. When it is ready, it belongs in `/opt/nezha/tools`
or in a protected package layer; this repository deliberately leaves that space
empty.

## What this is

- **Debian 13 (trixie), assembled with `live-build`.** No secondary package
  manager, no custom package universe, no forked base. Hyprland and its
  ABI-matched libraries come from the official `trixie-backports` archive, and
  are pinned explicitly.
- **Immutable, amnesic live root.** The lower filesystem is a read-only
  squashfs; writes go to a tmpfs overlay and disappear at reboot. A normal boot
  is disposable.
- **Optional encrypted persistence.** A LUKS volume labelled `NEZHA_PERSIST`
  can be unlocked on demand and mapped into workspace, loot, scans, keys,
  tools, Go and browser paths. The root stays untouched.
- **Wayland only.** Hyprland 0.55, Waybar, foot, fuzzel, mako and fcitx5. Xwayland
  is present only for the occasional tool that still needs it.
- **Chinese first.** `zh_CN.UTF-8` is the system default; `en_US.UTF-8` remains
  generated as the fallback. Noto CJK, WenQuanYi, fcitx5 + Pinyin and a
  Wayland-friendly font stack are installed by default.
- **Toolchains, not tool collections.** Go 1.24, Rust 1.85, Python 3.13, Ruby
  3.3, `build-essential`, `pkg-config`, vim/neovim, zsh and the usual CLI
  utilities. The baseline networking tools required to operate the system
  (nmap, tcpdump, socat, netcat, proxychains4, WireGuard/OpenVPN) are present.
  A curated offensive suite is not.

## Privacy defaults

These are defaults, not suggestions. Each one is implemented by a file in this
repository and checked where practical by the QEMU smoke test.

| Surface | Default |
| --- | --- |
| MAC address | NetworkManager clones a random MAC on every Wi-Fi / Ethernet activation; Wi-Fi scans randomize too. |
| Identity | Hostname is randomized at boot as `nz-` + 12 hex characters; machine-id is generated per boot; DHCP hostname sending is disabled. |
| DNS | systemd-resolved with DNS-over-TLS to Cloudflare / Quad9; LLMNR and mDNS off; Firefox DoH off so the system policy is used. |
| Firewall | nftables default-drop inbound; only DHCP, essential ICMP and IPv6 neighbor discovery are allowed. No SSH server is installed. |
| Bluetooth | rfkill-blocked by default. Opt in via `/etc/nezha/opsec.conf`; the boot unit attempts to rotate the controller address. |
| Location | Precise geolocation is denied by locked Firefox policy; the browser timezone is randomly selected per launch. There is no fake GPS. |
| Browser hardware APIs | WebRTC, WebGL, sensors, battery, gamepad, camera/microphone prompts, telemetry, Pocket and sponsored content are disabled. |
| IP privacy | IPv6 temporary addresses and reverse-path filtering enabled; forwarding disabled; IPv6 privacy defaults in sysctl. |
| Persistence | Amnesic by default. LUKS volume only; no unencrypted persistence path is provided. |

**On location:** refusing precise location is stronger than inventing coordinates.
A randomly spoofed GPS point is still a fingerprint. Nezha denies geolocation,
randomizes the timezone seen by the browser, and documents the trade-off in
[`docs/opsec.md`](docs/opsec.md).

## Build

`make build` detects the host and chooses how to run live-build:

| Host | Strategy | Output |
| --- | --- | --- |
| Debian 13 amd64 | native live-build | `dist/nezha-cyber-os-amd64.iso` |
| Debian 13 arm64 | native live-build | `dist/nezha-cyber-os-arm64.iso` |
| macOS (Apple Silicon) | privileged Debian 13 arm64 container | `dist/nezha-cyber-os-arm64.iso` |
| macOS (Intel) | privileged Debian 13 amd64 container | `dist/nezha-cyber-os-amd64.iso` |
| non-Debian Linux | Docker/Podman Debian 13 container | host architecture |

Run `make detect` to see the decision before building.

### On Debian 13

```sh
sudo apt-get update
sudo apt-get install -y live-build debootstrap squashfs-tools xorriso \
  grub-pc-bin grub-efi-amd64-bin mtools dosfstools qemu-system-x86

git clone https://github.com/ctkqiang/NezhaCyberOS.git
cd NezhaCyberOS

make detect
make check
make build          # native live-build; re-execs with sudo when needed
```

On an arm64 Debian host, install `grub-efi-arm64-bin` instead of the x86 GRUB
packages; `make detect` and the error message tell you which set is needed.

### On macOS

macOS cannot run live-build directly. Install a container runtime first:

```sh
brew install colima docker
colima start

git clone https://github.com/ctkqiang/NezhaCyberOS.git
cd NezhaCyberOS

make detect
make check
make build
```

`make build` starts colima if needed, then runs a privileged Debian 13 container
of the host architecture. On Apple Silicon this produces an **arm64** ISO, the
only architecture VirtualBox accepts on that host. Docker Desktop or Podman
Desktop work too; the script uses whichever daemon is available.

The ISO is copied to `dist/nezha-cyber-os-<arch>.iso` with a SHA-256 file. Build
logs land in `dist/build.log`.

### Test it

```sh
make test   # QEMU smoke test; amd64 only
make vm     # create and start a VirtualBox VM from the ISO
```

`make test` is the automated guest smoke test and is currently amd64-only.

On Apple Silicon, `make vm` creates an arm64 VM, but VirtualBox 7.1.8's UEFI
firmware may not expose the ISO's optical drive: the VM can stop at the EDK II
shell with `map: No mapping found`. That is a VirtualBox limitation, not a build
failure. Use UTM/QEMU on the Mac, or VirtualBox on an Intel host, for a full
graphical test. If the VM does boot but Hyprland stays black, boot with the GRUB
parameter `nezha.nogui=1` and check `ls /dev/dri`.

### What the QEMU smoke test checks

`make test` boots the ISO with `nezha.smoke=1`, extracts the kernel and initrd
from the image, and waits for the guest to write structured results to the
serial console. The guest checks:

1. the running root is an overlay whose lower mount is a read-only squashfs and
   whose upper layer is tmpfs;
2. `zh_CN.UTF-8` is the default locale, CJK fonts are visible to fontconfig, and
   fcitx5 is installed;
3. `Hyprland --verify-config` accepts the shipped config and a real Hyprland
   session, Waybar and a Hyprland socket come up;
4. `go`, `rustc`, `cargo`, `python3`, `ruby`, `vim`, `zsh`, `firefox-esr`,
   `pcmanfm`, `mpv`, `foot`, `waybar`, `fuzzel`, `hyprlock` and `hypridle` exist;
5. the live user's shell is zsh;
6. the MAC seen by the guest differs from the permanent address or has been
   marked randomized; the NetworkManager policy is present;
7. hostname, nftables default-drop, DoT, persistence status, Firefox policies
   and the "no SSH listener" checks pass.

The harness is deliberately honest: a failed compositor start is a failed test,
not a skipped one.

## Persistence

The default session is amnesic. To keep engagement data, create a LUKS volume,
format it as ext4 with the label `NEZHA_PERSIST`, and unlock it when needed.

> **Warning:** the commands below destroy the target partition. Verify the
> device name twice. There is no installer and no recovery process.

```sh
sudo cryptsetup luksFormat /dev/sdX
sudo cryptsetup open /dev/sdX nezha-persist
sudo mkfs.ext4 -L NEZHA_PERSIST /dev/mapper/nezha-persist
sudo cryptsetup close nezha-persist

sudo nezha-persist unlock
sudo nezha-persist status
```

Paths after unlock:

| Persistence path | Session path |
| --- | --- |
| `/persistence/workspace` | `~/workspace` |
| `/persistence/loot` | `~/loot` |
| `/persistence/scans` | `~/scans` |
| `/persistence/tools` | `/opt/nezha/tools` |
| `/persistence/keys` | `~/.ssh` |
| `/persistence/go` | `~/go` |
| `/persistence/browser` | `~/.mozilla` |

`/etc/nezha/persist.conf` controls the label, mapper name, mount point, optional
keyfile and auto-unlock behavior. A keyfile is convenient for automation but
moves the threat model; the default is an interactive passphrase.

## Repository map

```
auto/config                       live-build options and ISO branding
config/archives/                  trixie-backports source and Hyprland pin
config/boot/live.cmdline          canonical live kernel command line
config/package-lists/             apt package manifests by category
config/hooks/                     chroot build hooks (locale, account, net, ...)
config/includes.chroot/           files shipped in the image
  etc/                            system config, systemd units, opsec config
  usr/local/                      nezha-status, nezha-persist, session scripts
  etc/skel/                       Hyprland, Waybar, foot, fuzzel, zsh, GTK, Firefox
build/build.sh                    auto-detecting native/container build
build/container.sh                privileged Debian container build path
build/detect.sh                   host, target and build-strategy report
build/virtualbox.sh               VirtualBox VM helper used by `make vm`
build/test-qemu.sh                QEMU boot + serial smoke-test runner
build/verify.sh                   static checks used by CI and `make check`
docs/                             architecture, opsec, build docs and static site
tools/wallpaper.py                original artwork generator (Pillow + NumPy)
.github/workflows/ci.yml          repository checks on GitHub Actions
```

## Documentation

- [`docs/architecture.md`](docs/architecture.md) — boot chain, filesystem,
  session model, build and test pipeline.
- [`docs/opsec.md`](docs/opsec.md) — threat model, every privacy default,
  verification commands and known limits.
- [`docs/build.md`](docs/build.md) — host setup, ISO build, QEMU test, USB
  flashing, persistence creation and troubleshooting.
- [`docs/index.html`](docs/index.html) — the static project page. Live at
  <https://www.ctkqiang.xin/NezhaCyberOS/>; serve it locally with
  `python3 -m http.server -d docs` or publish `docs/` with GitHub Pages.

## Default live account

The live image auto-logs in as `nezha` on tty1 and starts Hyprland. The
documented default password is `nezha`. There is no SSH server. This is normal
for a live image and still means: **physical access is full access**. Change the
password (`passwd`) before using persistence on hardware you do not control, and
keep engagement data in the LUKS volume.

`/etc/nezha/opsec.conf` is the small switchboard:

```ini
NEZHA_RANDOM_HOSTNAME=1
NEZHA_BLUETOOTH=off
NEZHA_BLUETOOTH_ROTATE=1
NEZHA_FIREFOX_RANDOM_TZ=1
```

## Known limits

- Hyprland is pinned from `trixie-backports`; its library ABI must move together.
  The pin file in `config/archives/` lists the whole stack intentionally.
- MAC and Bluetooth address rotation depend on hardware and driver support.
  NetworkManager's software MAC clone is reliable; controller address changes
  are best-effort.
- The root is immutable, not physically tamper-proof. DMA, firmware and a
  malicious build host are outside the model.
- The live account is known and auto-logged in. Persistence is LUKS-protected,
  but an unlocked session is an unlocked session.
- The firmware package set is chosen for common laptops and Wi-Fi adapters; it
  can be trimmed in `config/package-lists/60-firmware.list.chroot` if you want a
  smaller ISO.
- There is no installer. Write the hybrid ISO to a USB device (for example with
  `dd` or Ventoy) and boot it.
- VirtualBox 7.1 on Apple Silicon is experimental: its UEFI stack may not boot
  the arm64 ISO's optical media even though the ISO is valid. Use QEMU/UTM or an
  Intel host if VirtualBox stops at the EDK II shell.
- The artwork is original, inspired by Nezha mythology and the visual language
  of the Nezha films. No film assets are used and this project is not affiliated
  with the film productions.

## License

MIT for the build configuration, hooks, scripts, documentation and artwork.
Packages included in the image retain their upstream licenses (Debian, GPL,
MIT, OFL fonts and others). See [`LICENSE`](LICENSE) and
[`SECURITY.md`](SECURITY.md).
