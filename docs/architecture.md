# 架构 / Architecture

哪吒网络安全是 Debian 13 之上的一层声明式 live-build 配置，而不是 Debian 的分支。
目标不是增加功能，而是减少默认值、缩短启动链，并让系统的每一层都能被检查。

## 目标与非目标

**目标**

- 只读、可验证的 live 根文件系统；普通启动不留下持久状态。
- 中文优先、英文回退；终端与 GUI 都能正确显示和输入中文。
- Wayland 原生、低占用的桌面；动效来自合成器，而不是额外的动画守护进程。
- Go / Rust / Python / Ruby 工具链与基础网络工具开箱即用。
- 网络身份（MAC、主机名、machine-id）与浏览器指纹默认收紧。
- 所有配置可版本化、可重放；构建失败应尽早、明确地失败。

**非目标**

- 不提供安装器；这是 live 镜像。
- 不预装成套进攻工具；工具集由用户提供。
- 不承诺对物理接触、DMA、恶意固件或恶意构建机的防护。
- 不引入第二套包管理器或自建软件源。
- 不为所有硬件提供完整固件；按常见笔记本/无线网卡选择，可裁剪。

## 启动链

| 阶段 | 组件 | 行为 |
| --- | --- | --- |
| 固件 | BIOS / UEFI | 混合 ISO 支持两种启动；Secure Boot 未签名，需关闭或使用自定义签名。 |
| 引导 | GRUB（grub-pc / grub-efi） | 加载内核与 live-boot initramfs；默认参数来自 `config/boot/live.cmdline`。 |
| initramfs | Debian live-boot | 找到 `/live/filesystem.squashfs`，将 squashfs 挂为只读下层。 |
| 根 | overlayfs | `lowerdir` 为只读 squashfs，`upperdir` 为 tmpfs；`/` 表现为可写但重启即弃。 |
| init | systemd | 启用 NetworkManager、nftables、systemd-resolved、身份/蓝牙/持久化单元。 |
| 登录 | getty@tty1 | 通过 drop-in 自动登录 `nezha`，不使用显示管理器。 |
| 会话 | zsh → start-hyprland | `.zprofile` 在 tty1 启动 Hyprland；退出后 getty 重新拉起会话。 |
| 桌面 | Hyprland / Waybar / foot | 纯 Wayland；Xwayland 仅按需使用。 |

### 为什么把 `/` 写成“只读”

live-boot 的默认 overlay 让 `/` 看起来可写，但真正的下层 squashfs 是只读的。
`nezha-smoke` 会检查：

- `/` 的文件系统是 `overlay`；
- overlay 的 `lowerdir` 位于 `squashfs`，且挂载选项包含 `ro`；
- `upperdir` 位于 `tmpfs`。

这比简单地跑 `mount -o remount,ro /` 更符合 live 系统的实际行为，也能避免把
tmpfs 写入误判成持久化。

## 文件系统与状态

| 路径 | 生命周期 | 说明 |
| --- | --- | --- |
| `/`（overlay） | 本次启动 | 所有写入进入 tmpfs；重启后重置。 |
| `/run` | 本次启动 | systemd 与运行时 socket。 |
| `/home/nezha` | 本次启动 | 从 `/etc/skel` 复制；含桌面点文件与空工作目录。 |
| `/persistence` | 手动解锁后 | LUKS 卷挂载点；不自动创建。 |
| `~/workspace`、`~/loot`、`~/scans` | 解锁后 | 绑定到 `/persistence/*`。 |
| `/opt/nezha/tools` | 解锁后 | 绑定到 `/persistence/tools`；默认 PATH 包含该目录。 |
| `~/.ssh`、`~/go`、`~/.mozilla` | 解锁后 | 绑定到对应的持久化目录。 |

`nezha-persist` 负责查找标签为 `NEZHA_PERSIST` 的分区、判断是否 LUKS、解锁、
挂载并建立绑定。`auto` 模式只在“未加密”或“提供了可读 keyfile”时自动挂载；
默认加密卷需要手动 `sudo nezha-persist unlock`，避免在无 TTY 的启动阶段卡住。

## 会话与桌面组件

| 组件 | 作用 | 关键配置 |
| --- | --- | --- |
| Hyprland 0.55.2 | 合成器 / 平铺窗口管理 | `etc/skel/.config/hypr/hyprland.conf`（classic hyprlang；0.55 在缺失 Lua 配置时回退） |
| Waybar 0.12 | 状态栏 | `etc/skel/.config/waybar/{config.jsonc,style.css}` |
| foot 1.21 | GPU 加速终端 | `etc/skel/.config/foot/foot.ini` |
| fuzzel 1.12 | 启动器 / dmenu | `etc/skel/.config/fuzzel/fuzzel.ini` |
| mako 1.10 | 通知 | `etc/skel/.config/mako/config` |
| fcitx5 5.1 | 中文输入 | `etc/skel/.config/fcitx5/profile`、环境变量 |
| hyprlock / hypridle | 锁屏 / 空闲 | `etc/skel/.config/hypr/{hyprlock,hypridle}.conf` |
| xdg-desktop-portal-hyprland | 屏幕共享 / 文件选择 | 由 DBus 激活 |
| hyprpolkitagent | polkit 图形认证 | `exec-once = systemctl --user start hyprpolkitagent.service` |

没有显示管理器。`getty@tty1` 自动登录后由 zsh 启动 `start-hyprland`。这个选择减少
了启动链和攻击面，也让“注销”变成“重新拉起一个干净会话”。代价是 live 账户的
密码是公开的，必须配合物理访问模型理解。

## 包来源与 Hyprland 钉版

- 基础：`deb.debian.org/debian trixie`，启用 `main contrib non-free non-free-firmware`。
- Hyprland：官方 `trixie-backports`。`config/archives/nezha-backports.list.chroot`
  添加源，`nezha-backports.pref.chroot` 把 Hyprland 及其 ABI 库的 pin 提到 500。
- 为什么需要显式 pin：backports 的 Hyprland 依赖较新的 `libxkbcommon0` 等库；
  Debian 默认的 backports pin 是 100，单纯在包清单里写 `hyprland` 可能解析失败。
  pin 文件列出整个栈，而不是只列顶层包。
- 不添加任何非 Debian 的第三方仓库。Go / Rust / Python / Ruby 均来自 Debian。

## 构建流水线

`make build` 先检测主机：Debian 13 原生执行 live-build；macOS / 非 Debian 主机进入
Docker 或 Podman 的 Debian 13 特权容器。`NEZHA_ARCH` 决定目标架构，默认跟随主机；
amd64 使用 `grub-pc + grub-efi`，arm64 使用 `grub-efi`。

1. `auto/config` 调用 `lb config noauto`，传入发行版、架构、包区域、启动参数、
   ISO 标识、压缩与校验选项。`--firmware-chroot false` 防止 live-build 自动注入
   全部固件；固件只来自包清单。
2. live-build 引导 trixie chroot，先复制
   `config/includes.chroot_before_packages`（本仓库未使用），再安装 package lists。
3. 复制 `config/includes.chroot`，随后按编号执行 `config/hooks/*.hook.chroot`。
4. 清理、生成 squashfs、安装 GRUB、生产 hybrid ISO。
5. `build/build.sh` 在 `.work/` 中工作，把 ISO、构建日志与 SHA-256 复制到 `dist/`。

构建产物不进入 git；`.work/`、`dist/` 与 `*.iso` 均在忽略列表中。

## 测试流水线

`build/test-qemu.sh`：

1. 从 ISO 提取 `/live/vmlinuz*` 与 `/live/initrd*`。Linux 使用 `xorriso` 或 `7z`；
   macOS 使用 `hdiutil` 挂载 ISO。
2. 用 QEMU 直接引导内核，附加 `nezha.smoke=1 console=ttyS0`，并把 ISO 作为光驱
   提供给 live-boot。NIC 使用固定 MAC 以便观察轮换。
3. guest 内的 `nezha-smoke.service` 由内核参数条件触发，执行
   `/usr/local/sbin/nezha-smoke`，把 `NEZHA-SMOKE:` 结果写到串口和
   `/run/nezha-smoke.log`。
4. 测试脚本解析 `RESULT PASS` / `RESULT FAIL`，失败时返回非零并打印串口尾部。
5. 完成后 guest 关机，QEMU 退出；宿主清理临时目录。

无 KVM 的 Linux 或 Apple Silicon 上的 x86 模拟会使用 TCG，启动时间明显更长；脚本
默认超时 420 秒，可以用 `--timeout` 调整。

## 安全边界

- 根文件系统的不可变性由 squashfs 只读挂载保证，而不是由用户承诺。
- 所有隐私控制都是“镜像内文件”，可以被审计、替换和关闭；关闭意味着接受风险。
- 持久化只保护静态数据。解锁后的卷对当前 root 可见。
- 构建链的信任起点是 Debian 与构建机；没有做可复现二进制或签名发布。
- 默认 live 账户、自动登录与已知密码是 live 镜像的便利性妥协；不要把它当作
  多用户系统。

## 目录映射

```
auto/                          lb config 参数
config/archives/               backports 源与 pin
config/boot/                   内核命令行
config/hooks/                  chroot 阶段钩子
config/includes.chroot/        镜像文件系统
config/package-lists/          apt 清单
build/                         构建 / 测试 / 静态检查
docs/                          文档与静态站
tools/                         壁纸生成器
```

更细的运行时配置见 [`opsec.md`](opsec.md)，构建步骤见 [`build.md`](build.md)。
