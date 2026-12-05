# 构建与验证 / Build

## 构建机要求

- Debian 13（trixie），amd64。
- root 权限（`debootstrap`、`live-build`、chroot 挂载）。
- 至少 15 GB 可用磁盘、4 GB 内存；构建时间取决于网络与 CPU。
- 依赖：

```sh
sudo apt-get update
sudo apt-get install -y \
  live-build debootstrap squashfs-tools xorriso \
  grub-pc-bin grub-efi-amd64-bin mtools dosfstools \
  qemu-system-x86 qemu-utils
```

macOS 可以运行 `make test`（QEMU 支持 HVF / TCG），但 `make iso` 需要 Debian 主机，
因为 `live-build` 依赖 Debian 工具链与 chroot。

## 快速构建

```sh
git clone https://github.com/ctkqiang/NezhaCyberOS.git
cd NezhaCyberOS

make check
sudo make iso
make test
```

产物：

| 路径 | 内容 |
| --- | --- |
| `dist/nezha-cyber-os-amd64.iso` | hybrid ISO（BIOS + UEFI） |
| `dist/nezha-cyber-os-amd64.iso.sha256` | SHA-256 |
| `dist/build.log` | live-build 日志 |

`make iso` 的实际工作目录是 `.work/`，不会污染仓库根。仓库根只保留源码与
`dist/` 产物。

## 构建流程

1. `build/build.sh` 检查 Debian 与依赖，必要时用 `sudo` 重新执行自身。
2. 复制 `auto/` 与 `config/` 到 `.work/`，运行 `auto/config`。
3. `auto/config` 调用 `lb config noauto`，参数包括：
   - `--distribution trixie`
   - `--archive-areas "main contrib non-free non-free-firmware"`
   - `--binary-image iso-hybrid`
   - `--bootloaders "grub-pc grub-efi"`
   - `--bootappend-live "$(cat config/boot/live.cmdline)"`
   - `--image-name nezha-cyber-os`
   - `--apt-recommends false`
4. live-build 安装 `config/package-lists/*.list.chroot` 中的包，再复制
   `config/includes.chroot/`，最后执行 `config/hooks/*.hook.chroot`。
5. 生成 squashfs、GRUB、hybrid ISO。`build.sh` 把 ISO 复制到 `dist/` 并生成 SHA-256。

### 包来源

- trixie 官方源 + `trixie-backports`（仅 Hyprland 栈）。
- `config/archives/nezha-backports.list.chroot` 添加源。
- `config/archives/nezha-backports.pref.chroot` 将整个 Hyprland 生态的 pin 设为 500。
  这包括 `libxkbcommon0`、`libhypr*`、`libaquamarine*` 等，因为 backports 的
  Hyprland 依赖比 trixie 更新的 ABI。不要只 pin `hyprland` 一个包。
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

## 写入 U 盘

**先确认设备名。** 下面命令会覆盖目标设备。

```sh
lsblk
sudo dd if=dist/nezha-cyber-os-amd64.iso of=/dev/sdX bs=4M status=progress conv=fsync
sync
```

或使用 Ventoy / balenaEtcher 等工具。ISO 是 hybrid 的，支持 BIOS 与 UEFI。
Secure Boot 未签名，需要关闭或使用你自己的签名流程。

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
| 修改内核命令行 | `config/boot/live.cmdline`（同时被测试脚本读取） |
| 固定/更新 Hyprland | `config/archives/nezha-backports.pref.chroot` |
| 修改桌面外观 | `config/includes.chroot/etc/skel/.config/{hypr,waybar,...}` |
| 修改系统配置 | `config/includes.chroot/etc/...` |
| 增加构建钩子 | `config/hooks/NNNN-name.hook.chroot`，保持编号顺序 |
| 修改壁纸 | 运行 `python3 tools/wallpaper.py`，或替换
`config/includes.chroot/usr/share/backgrounds/nezha/nezha-lotus.png` |

修改包清单后重新跑 `make check` 与 `sudo make iso`。不要直接编辑 `.work/` 或
`dist/`，它们会被下一次构建覆盖。

## 排错

### `build: missing tools`

安装 `live-build debootstrap squashfs-tools xorriso grub-pc-bin grub-efi-amd64-bin mtools dosfstools`。不要用 `--force` 绕过。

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
  QEMU 测试应在 Debian 13 构建机上完成并归档日志。

## 安全提醒

- 这是 live 系统，默认密码公开、自动登录。不要把 live 账户当作安全边界。
- 构建机与下载源必须可信；本仓库没有签名发布流程。
- 修改 nftables、DNS、MAC、蓝牙默认值之前，先读 [`opsec.md`](opsec.md)。
