<div align="center">

<img src="docs/assets/nezha-mark.svg" width="104" height="104" alt="哪吒网络安全标记">

<h1>哪吒网络安全 · Nezha Cyber OS</h1>

<p><b>业火为甲，莲花为刃。</b><br>
对世界隐身，对代码坦诚。</p>

<p>
  <img src="https://img.shields.io/badge/底座-Debian%2013%20trixie-a80030?style=for-the-badge&logo=debian&logoColor=white" alt="Debian 13">
  <img src="https://img.shields.io/badge/显示-Wayland%20%2F%20Hyprland-2de2e6?style=for-the-badge" alt="Wayland 与 Hyprland">
  <img src="https://img.shields.io/badge/默认语言-zh__CN-f5c451?style=for-the-badge" alt="默认中文">
  <img src="https://img.shields.io/badge/根文件系统-只读%20%2F%20即焚-ff3b1f?style=for-the-badge" alt="只读根">
  <img src="https://img.shields.io/badge/许可证-MIT-f5c451?style=for-the-badge" alt="MIT">
</p>

<p>
  <a href="README.md">English</a> ·
  <a href="docs/architecture.md">架构</a> ·
  <a href="docs/opsec.md">隐私</a> ·
  <a href="docs/build.md">构建</a> ·
  <a href="https://www.ctkqiang.xin/NezhaCyberOS/">项目主页</a>
</p>

</div>

<a href="docs/assets/nezha-hero.jpg"><img src="docs/assets/nezha-hero.jpg" alt="原创哪吒主题壁纸：业火、莲花与风火轮"></a>

哪吒网络安全是一个面向安全研究员的 Debian 13 live 系统构建方案。它不是 Debian
的分支，也不是别家攻击工具的打包合集。它把“无聊但重要”的部分认真做完：只读
根文件系统、重启即焚的会话、真正能用的 Wayland 桌面、开箱即用的编译器，以及
在打开终端之前就已经生效的隐私默认值。

哪吒的工具集属于你。等它准备好以后，放进 `/opt/nezha/tools`，或者做成受保护的
软件包层；这个仓库故意把位置留空，不替你选择武器。

## 这是什么

- **Debian 13（trixie）+ `live-build`。** 没有第二套包管理器，没有自建软件源，
  也没有魔改的底座。Hyprland 及其 ABI 匹配的库来自官方 `trixie-backports`，并在
  配置里显式钉住版本。
- **只读、即焚的 live 根。** 下层是只读 squashfs，所有写入进入 tmpfs overlay，
  重启后消失。普通启动是一次性会话。
- **可选的加密持久化。** 标签为 `NEZHA_PERSIST` 的 LUKS 分区可以按需解锁，并映射到
  workspace、loot、扫描结果、密钥、工具、Go 与浏览器目录；根文件系统始终不变。
- **纯 Wayland。** Hyprland 0.55、Waybar、foot、fuzzel、mako 与 fcitx5。只在必要时
  保留 Xwayland，给仍然依赖 X11 的零散工具。
- **中文优先。** 系统默认 `zh_CN.UTF-8`，同时生成 `en_US.UTF-8` 作为回退。预装
  Noto CJK、文泉驿、fcitx5 与拼音输入法，终端、浏览器和文件管理器不会出现豆腐块。
- **工具链，而不是工具包。** Go 1.24、Rust 1.85、Python 3.13、Ruby 3.3、
  `build-essential`、`pkg-config`、vim/neovim、zsh 与常用 CLI。维持系统运转所需的
  基础网络工具（nmap、tcpdump、socat、netcat、proxychains4、WireGuard/OpenVPN）
  在镜像里；成套的进攻工具不在。

## 隐私默认值

这些都是默认行为，不是“可配置项”。每一项都能在仓库里找到对应文件，并尽可能由
QEMU 冒烟测试检查。

| 表面 | 默认行为 |
| --- | --- |
| MAC 地址 | NetworkManager 在每次 Wi-Fi / 以太网激活时克隆随机 MAC；Wi-Fi 扫描同样随机化。 |
| 身份 | 启动时随机主机名 `nz-` + 12 位十六进制；machine-id 每次启动重新生成；DHCP 不发送主机名。 |
| DNS | systemd-resolved 强制 DNS-over-TLS（Cloudflare / Quad9）；关闭 LLMNR 与 mDNS；Firefox 关闭 DoH，统一走系统策略。 |
| 防火墙 | nftables 默认拒绝入站，只放行 DHCP、必要的 ICMP 与 IPv6 邻居发现；不安装 SSH 服务。 |
| 蓝牙 | 默认 rfkill 关闭。在 `/etc/nezha/opsec.conf` 里显式开启后，启动单元会尝试轮换控制器地址。 |
| 位置 | Firefox 策略锁定为拒绝精确地理位置；浏览器时区在每次启动时随机选择。不伪造 GPS。 |
| 浏览器硬件接口 | WebRTC、WebGL、传感器、电池、手柄、摄像头/麦克风提示、遥测、Pocket 与赞助内容全部关闭。 |
| IP 隐私 | 启用 IPv6 临时地址与反向路径过滤，关闭转发；内核 sysctl 收紧。 |
| 持久化 | 默认即焚；只提供 LUKS 加密卷，不提供明文持久化路径。 |

**关于位置：** 拒绝精确定位比伪造坐标更彻底。一个随机假 GPS 点本身仍然是新的指纹。
哪吒拒绝定位，并随机浏览器时区；具体取舍写在 [`docs/opsec.md`](docs/opsec.md)。

## 构建

`make build` 会检测主机并自动选择构建方式：

| 主机 | 方式 | 产物 |
| --- | --- | --- |
| Debian 13 amd64 | 原生 live-build | `dist/nezha-cyber-os-amd64.iso` |
| Debian 13 arm64 | 原生 live-build | `dist/nezha-cyber-os-arm64.iso` |
| macOS（Apple Silicon） | 特权 Debian 13 arm64 容器 | `dist/nezha-cyber-os-arm64.iso` |
| macOS（Intel） | 特权 Debian 13 amd64 容器 | `dist/nezha-cyber-os-amd64.iso` |
| 非 Debian Linux | Docker/Podman 容器 | 主机架构 |

先运行 `make detect` 可以看到检测结果。

### Debian 13

```sh
sudo apt-get update
sudo apt-get install -y live-build debootstrap squashfs-tools xorriso \
  grub-pc-bin grub-efi-amd64-bin mtools dosfstools qemu-system-x86

git clone https://github.com/ctkqiang/NezhaCyberOS.git
cd NezhaCyberOS

make detect
make check
make build          # 原生 live-build；需要时自动 sudo
```

arm64 Debian 主机上安装 `grub-efi-arm64-bin`，代替 x86 的 GRUB 包；`make detect`
和错误信息会提示需要哪一组。

### macOS

macOS 不能直接运行 live-build。先安装容器运行时：

```sh
brew install colima docker
colima start

git clone https://github.com/ctkqiang/NezhaCyberOS.git
cd NezhaCyberOS

make detect
make check
make build
```

`make build` 会按需启动 colima，然后在与主机同架构的特权 Debian 13 容器中构建。
Apple Silicon 上会生成 **arm64** ISO，这是该 Mac 上 VirtualBox 唯一接受的架构。
Docker Desktop 或 Podman Desktop 同样可用；脚本会使用可用的守护进程。

ISO 会复制到 `dist/nezha-cyber-os-<arch>.iso`，并生成 SHA-256；构建日志位于
`dist/build.log`。

### 测试

```sh
make test   # QEMU 冒烟测试；目前仅支持 amd64
make vm     # 从 ISO 创建并启动 VirtualBox 虚拟机
```

`make test` 是自动化的 guest 冒烟测试，目前仅支持 amd64。

Apple Silicon 上 `make vm` 会创建 arm64 虚拟机，但 VirtualBox 7.1.8 的 UEFI
固件可能无法把 ISO 的光驱暴露给 guest，最终停在 EDK II shell 并显示
`map: No mapping found`。这是 VirtualBox 的限制，不是构建失败。要在 Mac 上做完整
图形测试，请使用 UTM/QEMU，或在 Intel 主机上使用 VirtualBox。如果虚拟机能够启动但
Hyprland 黑屏，在 GRUB 中添加 `nezha.nogui=1`，登录后检查 `ls /dev/dri`。

### QEMU 冒烟测试检查什么

`make test` 用 `nezha.smoke=1` 引导 ISO，从镜像中提取内核与 initrd，等待 guest 将
结构化结果写到串口。guest 会检查：

1. 当前根是 overlay，下层的 squashfs 为只读，上层为 tmpfs；
2. 默认 locale 是 `zh_CN.UTF-8`，fontconfig 能看到中日韩字体，fcitx5 已安装；
3. `Hyprland --verify-config` 接受随镜像附带的配置，真实 Hyprland 会话、Waybar 与
   Hyprland socket 都能启动；
4. `go`、`rustc`、`cargo`、`python3`、`ruby`、`vim`、`zsh`、`firefox-esr`、
   `pcmanfm`、`mpv`、`foot`、`waybar`、`fuzzel`、`hyprlock`、`hypridle` 均存在；
5. live 用户的登录 shell 是 zsh；
6. guest 实际 MAC 与永久 MAC 不同，或被驱动标记为随机；NetworkManager 策略存在；
7. 主机名、nftables 默认拒绝、DoT、持久化状态、Firefox 策略与“没有 SSH 监听”均通过。

这个测试是诚实的：合成器启动失败就是失败，而不是跳过。

## 持久化

默认会话即焚。需要保留任务数据时，创建 LUKS 卷，格式化为带 `NEZHA_PERSIST` 标签的
ext4，然后按需解锁。

> **警告：** 下面命令会销毁目标分区。请反复确认设备名。没有安装器，也没有恢复流程。

```sh
sudo cryptsetup luksFormat /dev/sdX
sudo cryptsetup open /dev/sdX nezha-persist
sudo mkfs.ext4 -L NEZHA_PERSIST /dev/mapper/nezha-persist
sudo cryptsetup close nezha-persist

sudo nezha-persist unlock
sudo nezha-persist status
```

解锁后的映射：

| 持久化路径 | 会话路径 |
| --- | --- |
| `/persistence/workspace` | `~/workspace` |
| `/persistence/loot` | `~/loot` |
| `/persistence/scans` | `~/scans` |
| `/persistence/tools` | `/opt/nezha/tools` |
| `/persistence/keys` | `~/.ssh` |
| `/persistence/go` | `~/go` |
| `/persistence/browser` | `~/.mozilla` |

`/etc/nezha/persist.conf` 控制卷标、mapper 名、挂载点、可选 keyfile 与自动解锁行为。
keyfile 方便自动化，但会改变威胁模型；默认使用交互式口令。

## 仓库结构

```
auto/config                       live-build 选项与 ISO 标识
config/archives/                  trixie-backports 源与 Hyprland 固定
config/boot/live.cmdline          规范的内核命令行
config/package-lists/             按类别拆分的 apt 包清单
config/hooks/                     chroot 构建钩子（locale、账户、网络……）
config/includes.chroot/           写入镜像的文件
  etc/                            系统配置、systemd 单元、opsec 配置
  usr/local/                      nezha-status、nezha-persist、会话脚本
  etc/skel/                       Hyprland、Waybar、foot、fuzzel、zsh、GTK、Firefox
build/build.sh                    自动检测原生/容器的构建入口
build/container.sh                特权 Debian 容器构建路径
build/detect.sh                   主机、目标架构与构建策略
build/virtualbox.sh               make vm 使用的 VirtualBox 辅助脚本
build/test-qemu.sh                QEMU 引导 + 串口冒烟测试
build/verify.sh                   CI 与 make check 的静态检查
docs/                             架构、隐私、构建文档与静态主页
tools/wallpaper.py                原创壁纸生成器（Pillow + NumPy）
.github/workflows/ci.yml          GitHub Actions 仓库检查
```

## 文档

- [`docs/architecture.md`](docs/architecture.md)：启动链、文件系统、会话模型、
  构建与测试流水线。
- [`docs/opsec.md`](docs/opsec.md)：威胁模型、每一项隐私默认值、验证命令与已知边界。
- [`docs/build.md`](docs/build.md)：构建机准备、ISO 构建、QEMU 测试、U 盘写入、
  持久化创建与排错。
- [`docs/index.html`](docs/index.html)：静态项目主页，在线地址
  <https://www.ctkqiang.xin/NezhaCyberOS/>。可用 `python3 -m http.server -d docs`
  本地预览，或用 GitHub Pages 发布 `docs/`。

## 默认 live 账户

镜像会在 tty1 自动登录为 `nezha` 并启动 Hyprland。默认密码是 `nezha`。没有 SSH
服务。对 live 镜像来说这很正常，但它同样意味着：**物理接触即完全控制**。在不受控
的硬件上使用持久化之前，请先 `passwd`，并把任务数据放进 LUKS 卷。

`/etc/nezha/opsec.conf` 是小小的开关面板：

```ini
NEZHA_RANDOM_HOSTNAME=1
NEZHA_BLUETOOTH=off
NEZHA_BLUETOOTH_ROTATE=1
NEZHA_FIREFOX_RANDOM_TZ=1
```

## 已知边界

- Hyprland 固定自 `trixie-backports`；它的库 ABI 必须整体演进。
  `config/archives/` 中的 pin 文件故意列出整个栈。
- MAC 与蓝牙地址轮换依赖硬件与驱动。NetworkManager 的软件 MAC 克隆可靠；控制器
  地址修改是尽力而为。
- 只读根不等于物理防篡改。DMA、固件与恶意构建机不在威胁模型内。
- live 账户是公开且自动登录的。持久化有 LUKS 保护，但已解锁的会话就是已解锁的会话。
- 固件包按常见笔记本与无线网卡选择；想要更小的 ISO，可以裁剪
  `config/package-lists/60-firmware.list.chroot`。
- 没有安装器。把混合 ISO 写入 U 盘（例如 `dd` 或 Ventoy）后启动。
- Apple Silicon 上的 VirtualBox 7.1 仍是实验性功能：即使 ISO 本身有效，它的 UEFI
  固件也可能无法从光驱启动 arm64 镜像。若停在 EDK II shell，请使用 QEMU/UTM 或
  Intel 主机。
- 所有美术为原创，受哪吒神话与哪吒系列电影视觉语言启发；不使用电影素材，与电影
  制作方无关联。

## 许可证

构建配置、钩子、脚本、文档与美术采用 MIT。镜像内软件包保留各自的上游许可证
（Debian、GPL、MIT、OFL 字体等）。详见 [`LICENSE`](LICENSE) 与
[`SECURITY.md`](SECURITY.md)。
