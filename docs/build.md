# 构建与验证 / Build

## 自动检测

`make build` 会检测主机操作系统、架构和可用容器运行时，然后选择构建方式：

| 主机 | 策略 | 产物 |
| --- | --- | --- |
| Debian 13 amd64 | 原生 live-build | `dist/nezha-cyber-os-amd64.iso` |
| Debian 13 arm64 | 原生 live-build | `dist/nezha-cyber-os-arm64.iso` |
| macOS Apple Silicon | 特权 Debian 13 arm64 容器 | `dist/nezha-cyber-os-arm64.iso` |
| macOS Intel | 特权 Debian 13 amd64 容器 | `dist/nezha-cyber-os-amd64.iso` |
| 其他 Linux | Docker/Podman Debian 13 容器 | 主机架构 |

先看决策，不开始构建：

```sh
make detect
```

目标架构默认跟随主机。可以使用 `NEZHA_ARCH=amd64` 或 `NEZHA_ARCH=arm64`
覆盖；跨架构构建会通过容器平台模拟完成，速度可能很慢。

ISO 构建是 amd64 与 arm64 双架构的：

- amd64：BIOS + UEFI，混合 ISO。
- arm64：UEFI only，使用 `grub-efi`；适用于 Apple Silicon 上的 VirtualBox 等
  arm64 虚拟化环境。

## 构建机要求

### 原生 Debian 13

- Debian 13（trixie），amd64 或 arm64。
- root 权限（`debootstrap`、`live-build`、chroot 挂载）。
- 至少 15 GB 可用磁盘、4 GB 内存；构建时间取决于网络与 CPU。

amd64 主机依赖：

```sh
sudo apt-get update
sudo apt-get install -y \
  live-build debootstrap squashfs-tools xorriso \
  grub-pc-bin grub-efi-amd64-bin mtools dosfstools \
  qemu-system-x86 qemu-utils
```

arm64 主机依赖：

```sh
sudo apt-get update
sudo apt-get install -y \
  live-build debootstrap squashfs-tools xorriso \
  grub-efi-arm64-bin mtools dosfstools qemu-system-arm qemu-utils
```

`qemu-system-*` 只用于测试；只构建时可以省略。

### macOS

macOS 不能直接运行 `live-build`。`make build` 会在 Linux 容器里执行完整构建。

```sh
brew install colima docker
colima start
```

也可以使用 Docker Desktop 或 Podman Desktop；脚本会使用可用的守护进程。
容器需要 `--privileged`，因为 `live-build` 要在其中创建 chroot 并挂载
`proc`/`sys`/`dev`。

### 其他 Linux

脚本会优先使用原生 Debian；非 Debian 主机自动回退到 Docker 或 Podman 的
Debian 13 容器。

## 快速构建

```sh
git clone https://github.com/ctkqiang/NezhaCyberOS.git
cd NezhaCyberOS

make detect
make check
make build
```

原生 Debian 上，`make build` 在需要时会自动用 `sudo` 重新执行自身；容器路径
不需要宿主机 root。

产物：

| 路径 | 内容 |
| --- | --- |
| `dist/nezha-cyber-os-<arch>.iso` | hybrid ISO |
| `dist/nezha-cyber-os-<arch>.iso.sha256` | SHA-256 |
| `dist/build.log` | live-build 日志 |

`make build` 的真正工作目录是 `.work/`，不会污染仓库根。仓库根只保留源码与
`dist/` 产物。

## 构建流程

1. `build/detect.sh` 或 `build/build.sh` 判断主机、目标架构与策略。
2. 原生 Debian：`build/build.sh` 检查依赖，必要时 `sudo`，然后运行 live-build。
3. macOS / 非 Debian：`build/container.sh` 启动 Docker/Podman，挂载仓库到
   `/src`，在容器内复制到 `/build`，安装 live-build 依赖并执行构建；ISO 复制回
   宿主机的 `dist/`。
4. `auto/config` 调用 `lb config noauto`，参数包括：
   - `--distribution trixie`
   - `--architectures amd64|arm64`
   - `--archive-areas "main contrib non-free non-free-firmware"`
   - `--binary-image iso-hybrid`
   - `--bootloaders "grub-pc grub-efi"`（amd64）或 `grub-efi`（arm64）
   - `--linux-flavours amd64|arm64`
   - `--bootappend-live "$(cat config/boot/live.cmdline)"`
   - `--image-name nezha-cyber-os`
   - `--apt-recommends false`
   - `--firmware-chroot false`（避免 live-build 自动注入全部固件；只安装清单中的固件）
5. live-build 安装 `config/package-lists/*.list.chroot` 中的包，再复制
   `config/includes.chroot/`，最后执行 `config/hooks/*.hook.chroot`。
6. 生成 squashfs、GRUB、hybrid ISO。`build.sh` 把 ISO 复制到 `dist/` 并生成 SHA-256。

### 包来源

- trixie 官方源 + `trixie-backports`（仅 Hyprland 栈）。
- `config/archives/nezha-backports.list.chroot` 添加源。
- `config/archives/nezha-backports.pref.chroot` 将整个 Hyprland 生态的 pin 设为 500。
  这包括 `libxkbcommon0`、`libxkbregistry0`、`libhypr*`、`libaquamarine*` 等，
  因为 backports 的 Hyprland 依赖比 trixie 更新的 ABI。不要只 pin `hyprland` 一个包。
- 没有第三方仓库、没有 Homebrew、没有自建 APT 源。

## 静态检查

```sh
make check
```

`build/verify.sh` 检查：

- 必需文件是否存在；
- `build/*.sh`、hooks 与 `/usr/local` 脚本的 shell 语法；
- Waybar 与 Firefox 策略 JSON；
- package list 的格式、重复项与空行；
- 启动参数是否包含 `boot=live`、`noswap`、`username=nezha`、`zh_CN`；
- Hyprland 配置是否残留已删除的 `windowrulev2` / `layerrulev2`；
- Firefox 策略是否包含定位/WebRTC/硬件接口限制；
- 壁纸资源是否存在；
- 是否误提交了编辑器/AI 代理元数据；
- 如果本机有 `shellcheck`，以 error 级别运行它。

CI 在 GitHub Actions 上执行同一套检查。

## QEMU 冒烟测试

```sh
make test
# 或
./build/test-qemu.sh [--window] [--timeout 600] dist/nezha-cyber-os-amd64.iso
```

**QEMU 自动化测试目前只支持 amd64。** arm64 ISO 请用 `make vm` 在 VirtualBox
中手动测试，或改用 QEMU aarch64 的手动启动。

流程：

1. 使用 `hdiutil`（macOS）或 `xorriso`/`7z`（Linux）从 ISO 提取
   `/live/vmlinuz*` 与 `/live/initrd*`。
2. 直接启动内核：

   ```sh
   qemu-system-x86_64 -m 4096 -smp 2 \
     -kernel vmlinuz -initrd initrd \
     -append "boot=live ... nezha.smoke=1 console=ttyS0,115200" \
     -drive file=ISO,media=cdrom,readonly=on \
     -device virtio-gpu-pci -display none \
     -netdev user,id=n0 -device virtio-net-pci,netdev=n0,mac=52:54:00:6e:7a:01 \
     -serial file:serial.log
   ```

3. guest 中的 `nezha-smoke.service` 由 `nezha.smoke=1` 条件触发，执行
   `/usr/local/sbin/nezha-smoke`，结果写入串口。
4. 宿主解析 `NEZHA-SMOKE: RESULT PASS`，失败时打印串口尾部并返回非零。
5. guest 完成后自动关机。

### 通过的标准

`nezha-smoke` 输出 `RESULT PASS`，失败项数量为 0。它覆盖：

- overlay 下层 squashfs 为 ro、上层为 tmpfs；
- 默认 locale、CJK 字体、fcitx5；
- `Hyprland --verify-config`、真实 Hyprland 会话、Waybar 进程；
- 工具链与桌面二进制；
- live 用户默认 shell 为 zsh；
- MAC 随机策略与实际地址；
- 随机主机名；
- nftables default-drop；
- DNS-over-TLS；
- 持久化单元状态（无卷时也应优雅通过）；
- Firefox 策略与 profile；
- 蓝牙默认关闭 / 无适配器；
- 无 SSH 监听；
- machine-id 已生成。

### 加速与超时

- Linux：有 `/dev/kvm` 时脚本自动启用 KVM；没有则 TCG，慢很多。
- macOS Intel：脚本使用 HVF；Apple Silicon 上的 x86_64 模拟使用 TCG，建议把
  `--timeout` 调到 900 或更长。
- 没有图形界面时 Hyprland 仍使用 virtio-gpu 与 Mesa 软件渲染；如果虚拟 GPU
  初始化失败，`hyprland-session` 会失败，而不是被跳过。
- 想看窗口：`--window`（使用 virtio-vga，不再 `-display none`）。

## VirtualBox 测试

构建完成后：

```sh
make vm
```

`make vm` 会调用 `build/virtualbox.sh`，根据 ISO 文件名检测架构：

- amd64：`Debian_64`，BIOS。
- arm64：`Debian_arm64`，EFI。

默认 VM 名称为 `NezhaCyberOS-<host_arch>`，4 GB 内存、4 CPU、NAT 网络（可用
`NEZHA_VM_MEMORY` / `NEZHA_VM_CPUS` 覆盖）。VM 没有虚拟硬盘，直接从 SATA 光驱
启动。若同名 VM 已存在，脚本会提示删除或改名：

```sh
VBoxManage unregistervm NezhaCyberOS-arm64 --delete
# 或
NEZHA_VM_NAME=NezhaCyberOS-test make vm
```

Apple Silicon 上 VirtualBox 只能启动 arm64 guest，因此必须使用 arm64 ISO。即使
架构正确，VirtualBox 的虚拟显卡也不一定能给 Hyprland 提供 DRM/EGL 路径。

在这台 M2 + VirtualBox 7.1.8 的实际测试中，SATA 光驱可以启动 UEFI 固件，但固件
最终停在 EDK II shell 并显示 `map: No mapping found`，也就是看不到 ISO 的光驱。
这是 VirtualBox arm64 UEFI 的限制；ISO 本身已验证为可引导的 arm64 EFI 镜像。遇到
这种情况，请使用 UTM/QEMU 或 Intel 主机，而不是继续改镜像配置。

如果虚拟机能够启动但 Hyprland 黑屏：

1. GRUB 菜单按 `e`，在 `linux` 行追加 `nezha.nogui=1`，按 Ctrl+X。
2. 控制台登录 `nezha` / `nezha`。
3. 检查 `ls -l /dev/dri`，再手动运行 `start-hyprland` 查看错误。

如果 `/dev/dri` 不存在，问题在虚拟 GPU，不在镜像；请用 QEMU/virtio-gpu 或
真实硬件测试。

## 写入 U 盘

**先确认设备名。** 下面命令会覆盖目标设备。

```sh
lsblk
sudo dd if=dist/nezha-cyber-os-<arch>.iso of=/dev/sdX bs=4M status=progress conv=fsync
sync
```

或使用 Ventoy / balenaEtcher 等工具。amd64 ISO 是 hybrid 的，支持 BIOS 与 UEFI；
arm64 ISO 是 UEFI only。Secure Boot 未签名，需要关闭或使用你自己的签名流程。

## 首次启动

- 自动登录：`nezha` / `nezha`，tty1，随后启动 Hyprland。
- 无 SSH 服务；默认没有远程入口。
- 默认会话即焚；重启会丢弃所有写入。
- 常用命令：
  - `nezha-status`：身份、网络、隐私与持久化状态；
  - `nezha-persist`：解锁 / 锁定 / 查看持久化卷；
  - `nezha-session-menu`：锁屏、注销、挂起、重启、关机；
  - `nezha-screenshot`：区域或全屏截图并复制到剪贴板；
  - `nezha-firefox-proxy`：切换 Firefox SOCKS5；
  - `nezha_proxy_on` / `nezha_proxy_off`：shell 代理环境。
- 修改密码：`passwd`。建议在使用持久化前修改。

## 创建 LUKS 持久化

> 会销毁目标分区。没有安装器、没有恢复流程。

```sh
sudo cryptsetup luksFormat /dev/sdX
sudo cryptsetup open /dev/sdX nezha-persist
sudo mkfs.ext4 -L NEZHA_PERSIST /dev/mapper/nezha-persist
sudo cryptsetup close nezha-persist

sudo nezha-persist unlock
sudo nezha-persist status
```

映射由 `/etc/nezha/persist.conf` 控制：

```ini
NEZHA_PERSIST_LABEL=NEZHA_PERSIST
NEZHA_PERSIST_MOUNT=/persistence
NEZHA_PERSIST_MAPPER=nezha-persist
NEZHA_PERSIST_KEYFILE=
NEZHA_PERSIST_AUTO=1
```

- 默认 `auto` 不会在启动时询问口令，避免无 TTY 卡住；需要手动 `unlock`。
- 若设置了可读的 keyfile，auto 会自动解锁。不要把 keyfile 与卷放在同一块未加密
  介质上。
- 锁定：`sudo nezha-persist lock`。会先卸载所有绑定，再关闭 mapper。
- 卷内目录会自动创建：workspace、loot、scans、tools、keys、go、browser。

## 定制

| 需求 | 修改位置 |
| --- | --- |
| 增删软件包 | `config/package-lists/*.list.chroot` |
| 修改 ISO 名称 / 卷标 | `auto/config` |
| 修改目标架构 | `make build NEZHA_ARCH=amd64|arm64`；`auto/config` 读取 `NEZHA_ARCH` |
| 修改内核命令行 | `config/boot/live.cmdline`（同时被测试脚本读取） |
| 固定/更新 Hyprland | `config/archives/nezha-backports.pref.chroot` |
| 修改桌面外观 | `config/includes.chroot/etc/skel/.config/{hypr,waybar,...}` |
| 修改系统配置 | `config/includes.chroot/etc/...` |
| 增加构建钩子 | `config/hooks/NNNN-name.hook.chroot`，保持编号顺序 |
| 修改壁纸 | 运行 `python3 tools/wallpaper.py`，或替换
`config/includes.chroot/usr/share/backgrounds/nezha/nezha-lotus.png` |

修改包清单后重新跑 `make check` 与 `make build`。不要直接编辑 `.work/` 或
`dist/`，它们会被下一次构建覆盖。

## 排错

### `build: missing tools`

- amd64 原生：安装 `live-build debootstrap squashfs-tools xorriso grub-pc-bin
  grub-efi-amd64-bin mtools dosfstools`。
- arm64 原生：把 GRUB 包换成 `grub-efi-arm64-bin`。

不要用 `--force` 绕过。

### macOS：没有容器运行时

```sh
brew install colima docker
colima start
```

或启动 Docker Desktop / Podman Desktop。脚本会在需要时自动启动 colima；若已有
Docker 上下文，则直接使用。

### apt 解析失败：Hyprland / libxkbcommon

确认 `config/archives/nezha-backports.list.chroot` 与 `.pref.chroot` 都在，并且
`--archive-areas` 包含 `main contrib non-free non-free-firmware`。改动架构或发行版时，
需要重新核对 pin 列表与 backports 版本。

### 没有 KVM，测试非常慢

使用具备 `/dev/kvm` 的 Linux 主机，或提高 `--timeout`。Apple Silicon 上运行
x86_64 镜像只能 TCG；这是仿真，不是虚拟化。

### Hyprland 在 QEMU 中启动失败

- 确认使用的是 `virtio-gpu-pci` / `virtio-vga`，而不是纯 `-display none` 加
  无 DRM 的显示设备；
- 查看串口日志中的 `hyprland-session` 失败信息；
- 在没有 GPU 的环境里，Hyprland 可能需要 Mesa 软件渲染；本镜像安装了
  `libgl1-mesa-dri` 与相关依赖；
- 这不是可以静默跳过的检查。要么修好，要么在报告中明确失败。

### Hyprland 在 VirtualBox 中黑屏

VirtualBox 的虚拟 GPU 可能不提供可用的 DRM/EGL 路径。`nezha.nogui=1` 可以进入
控制台；`ls /dev/dri` 为空时，Hyprland 无法启动。改用 QEMU/virtio-gpu 或真实硬件，
而不是修改镜像绕过检查。

### 中文显示为方块

- 确认 `fonts-noto-cjk`、`fonts-wqy-*` 在包清单中；
- `fc-list :lang=zh` 应有输出；
- `locale-gen` 只生成 zh_CN 与 en_US；检查 `/etc/locale.gen` 与
  `/etc/default/locale`；
- fcitx5 需要在 Hyprland 会话内启动（`exec-once = fcitx5 -d --replace`），并加载
  `GTK_IM_MODULE=fcitx` / `QT_IM_MODULE=fcitx`。

### 持久化不出现

- `sudo blkid -L NEZHA_PERSIST` 应返回设备；
- LUKS 卷需要 `sudo nezha-persist unlock`；
- `sudo nezha-persist status` 第一行应为 `persistence=locked` 或 `mounted`；
- 如果 `auto` 在启动阶段失败，检查 `journalctl -u nezha-persist`。

## 可复现性与 CI

- 全部配置在 git 中；包版本随 Debian 稳定版/backports 变化。
- 没有做 bit-for-bit 可复现构建；不做此承诺。固定 `SOURCE_DATE_EPOCH`、使用
  snapshot.debian.org 与固定内核版本是后续工作。
- GitHub Actions 只运行 `make check`（静态检查），不构建 3 GB 的 ISO；ISO 构建与
  QEMU/VirtualBox 测试应在本地或构建机上完成并归档日志。

## 安全提醒

- 这是 live 系统，默认密码公开、自动登录。不要把 live 账户当作安全边界。
- 构建机与下载源必须可信；本仓库没有签名发布流程。
- 修改 nftables、DNS、MAC、蓝牙默认值之前，先读 [`opsec.md`](opsec.md)。
