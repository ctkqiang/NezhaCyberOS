# 隐私与硬化 / OpSec

本文说明哪吒网络安全在默认启动时的隐私行为、实现位置、验证方法，以及它**不能**
保证的事情。默认值的目标不是“匿名一切”，而是把明显不必要的信息泄露关掉，并让
剩下的取舍可解释。

## 威胁模型

| 对手 | 默认是否缓解 | 说明 |
| --- | --- | --- |
| 本地网络上的被动观察者 | 部分 | MAC 每次激活轮换、DHCP 不发送主机名、DNS 走 DoT；但流量内容、流量特征和上游网络仍可见。 |
| 网站与广告追踪器 | 是（尽力） | ETP 严格模式、禁用 WebRTC/WebGL/传感器/电池、严格 Cookie 行为、无遥测。指纹识别是概率问题，不是绝对匿名。 |
| 跨重启的恶意软件 | 部分 | 根为只读 squashfs + tmpfs overlay；持久化卷中的文件仍可能是恶意的，且解锁后 root 可访问。 |
| 设备丢失 / 被盗 | 部分 | 持久化卷为 LUKS；live 账户默认密码公开，且没有 SSH 服务。物理持有者可以启动自己的系统。 |
| 物理攻击、DMA、固件植入 | 否 | 不在威胁模型内。 |
| 恶意构建机 / 上游投毒 | 部分 | 只使用 Debian 官方源并钉住 Hyprland 栈；构建机本身必须可信，没有做可复现二进制验证。 |
| 浏览器 0day | 否 | 策略减少攻击面，但不能替代沙箱与及时更新。 |

## 身份与标识

### 主机名

- 单元：`nezha-identity.service`（`Before=NetworkManager.service`）。
- 脚本：`/usr/local/sbin/nezha-identity`。
- 行为：启动时生成 `nz-` + 12 位十六进制，调用 `hostnamectl`，更新
  `/etc/hostname` 与 `/etc/hosts` 的 `127.0.1.1` 行。
- 关闭：在 `/etc/nezha/opsec.conf` 设置 `NEZHA_RANDOM_HOSTNAME=0`。

### machine-id

- 镜像内的 `/etc/machine-id` 在最后一个构建钩子中被清空。
- 每次启动时 systemd 生成新的 machine-id；`/var/lib/dbus/machine-id` 是指向
  `/etc/machine-id` 的符号链接。
- 因为 `/etc` 在 tmpfs overlay 中，重启后不会保留。
- 若你自行把 `/etc` 挂到持久化卷，machine-id 就不再每次轮换；这不是默认行为。

### DHCP 主机名

`/etc/NetworkManager/conf.d/99-nezha-anonymity.conf`：

```ini
[main]
hostname-mode=none

[connection]
ipv4.dhcp-send-hostname=false
ipv6.dhcp-send-hostname=false
```

`hostname-mode=none` 让 NetworkManager 不根据 DHCP / 反向 DNS 更新主机名，避免
租约与主机名之间的关联。

## MAC 地址

`/etc/NetworkManager/conf.d/99-nezha-anonymity.conf`：

```ini
[device]
wifi.scan-rand-mac-address=yes

[connection]
wifi.cloned-mac-address=random
ethernet.cloned-mac-address=random
```

- `random`：每次连接激活时生成一个新的软件 MAC，而不是每个网络一个稳定值。
- 扫描也使用随机地址，减少 Wi-Fi 探测时的固定标识。
- 部分硬件/驱动、虚拟网卡或 USB 网卡可能不支持克隆；以 `ip link` 与
  `addr_assign_type` 的实际结果为准。
- 这也可能影响按 MAC 绑定的企业网络、强制门户或 DHCP 白名单；这是隐私换便利的
  已知代价。
- 检查：

```sh
ip -o link show dev eth0
cat /sys/class/net/eth0/address
cat /sys/class/net/eth0/addr_assign_type
nmcli connection show
```

`nezha-smoke` 会实际比较当前 MAC 与永久 MAC，或确认驱动把地址标记为随机。

## Bluetooth

默认关闭：

- `/etc/bluetooth/main.conf` 的 `[Policy] AutoEnable=false`。
- `nezha-bluetooth.service` 启动时执行 `rfkill block bluetooth`。
- `bluetooth.service` 被禁用；不启动 BlueZ 守护进程。

显式开启：编辑 `/etc/nezha/opsec.conf`：

```ini
NEZHA_BLUETOOTH=on
NEZHA_BLUETOOTH_ROTATE=1
```

下次启动时单元会解除 rfkill、启动 BlueZ，并尝试用 `btmgmt public-addr` 写入一个
本地管理、单播的随机地址。控制器是否接受 `public-addr` 取决于芯片与固件；不支持时
只记录日志，不会阻塞启动。

关闭是更安全的默认值：不使用的无线电台就是不存在的攻击面。

## DNS

`/etc/systemd/resolved.conf.d/nezha.conf`：

- `DNSOverTLS=yes`，使用 Cloudflare / Quad9 的 IP + SNI 形式；
- `DNSSEC=allow-downgrade`；
- `Cache=no`（减少本地查询缓存痕迹，代价是延迟）；
- `LLMNR=no`、`MulticastDNS=no`；
- `FallbackDNS=`（不留明文回退）。

配套：

- NetworkManager 使用 `dns=systemd-resolved`；
- `/etc/resolv.conf` 指向 `/run/systemd/resolve/stub-resolv.conf`；
- Firefox 的 `network.trr.mode=0`（关闭浏览器 DoH），统一走系统 DoT，避免二次泄漏
  或策略冲突。

注意：

- DoT 到公共解析器意味着信任 Cloudflare / Quad9；如果网络封锁 853 端口，DNS 会
  失败而不是退回明文。需要修改
  `/etc/systemd/resolved.conf.d/nezha.conf` 并重启 `systemd-resolved`。
- systemd-timesyncd 使用 `time.cloudflare.com`（`/etc/systemd/timesyncd.conf.d/nezha.conf`）。
  NTP 仍是 UDP/123；如果这属于你的威胁模型，可以关闭时间同步并手动校时。

验证：

```sh
resolvectl status
resolvectl query example.com
grep -R DNSOverTLS /etc/systemd/resolved.conf.d/
```

## 防火墙与监听面

`/etc/nftables.conf` 定义 `table inet nezha`：

- `input` 策略 `drop`；
- 允许 `iif lo`、`ct state established,related`；
- 允许 DHCPv4 `udp 67→68`、DHCPv6 `udp 547→546`；
- 允许必要的 ICMP 错误与 ICMPv6 邻居发现；
- `forward` 策略 `drop`；
- `output` 策略 `accept`。

效果：

- 没有 SSH 服务（只安装 `openssh-client`）；
- 默认没有其他监听端口；
- 入站 ping 被默认策略丢弃，降低可发现性；
- 需要做 VPN 服务端、端口转发或实验时，必须自己修改规则并明确接受风险。

验证：

```sh
sudo nft list ruleset
sudo ss -tulpn
systemctl is-active nftables
```

## 位置与硬件指纹

### 位置

这里刻意没有实现“伪造 GPS 坐标”。

- Firefox 策略锁定：
  - `geo.enabled=false`
  - `permissions.default.geo=2`
  - `geo.provider.network.url` 不使用；
- 每次通过 `/usr/local/bin/firefox-esr` 包装器启动时，从
  `/etc/nezha/timezones` 随机选择一个 `TZ`，再执行 `/usr/bin/firefox-esr`。
- 网站看到的是“拒绝定位 + 随机时区”，而不是一个可能自相矛盾的假坐标。
- 系统时区保持 `Asia/Shanghai`，方便本地日志与文件时间；只有浏览器进程被随机化。

关闭：

```ini
# /etc/nezha/opsec.conf
NEZHA_FIREFOX_RANDOM_TZ=0
```

删除包装器或清空 `/etc/nezha/timezones` 也会停止随机化。

### 浏览器硬件接口

`/etc/nezha/firefox-policies.json`（安装到 `/etc/firefox-esr/policies/policies.json`
与 `/etc/firefox/policies/policies.json`）锁定：

- WebRTC（`media.peerconnection.enabled=false`）
- WebGL（`webgl.disabled=true`）
- 传感器（`device.sensors.enabled=false`）
- 电池（`dom.battery.enabled=false`）
- 手柄（`dom.gamepad.enabled=false`）
- 摄像头 / 麦克风 / 通知 / 位置默认拒绝
- 遥测、实验、Pocket、Firefox Accounts、赞助内容、搜索建议
- 磁盘缓存、预取、预测连接、崩溃报告
- ETP 严格模式、GPC、query stripping

这些是**锁定**策略；`about:config` 不能覆盖。需要放行某个能力时，必须编辑策略文件并
重启 Firefox。禁用 WebGL 会让部分地图、3D 与图形工具无法使用，这是刻意的取舍。

### 指纹的边界

- 默认开启 `privacy.fingerprintingProtection=true`，但没有开启完整的
  `privacy.resistFingerprinting`。后者会把时区固定为 UTC、改变窗口尺寸行为，并
  破坏更多站点；需要更强匿名性时可以自行开启，但要理解它和“随机时区”的设计冲突。
- 字体、CPU 核数、屏幕尺寸、语言等仍可能被组合识别。真正的匿名浏览应使用 Tor
  Browser 或专门的隔离环境，而不是仅靠本项目的策略。

## 内核与系统表面

`/etc/sysctl.d/90-nezha-network.conf`：

| 设置 | 目的 |
| --- | --- |
| `kernel.dmesg_restrict=1` | 非 root 不能读内核日志 |
| `kernel.kptr_restrict=2` | 隐藏内核指针 |
| `kernel.kexec_load_disabled=1` | 禁止运行时 kexec |
| `kernel.yama.ptrace_scope=1` | 限制跨进程 ptrace（仍允许调试自己的进程） |
| `kernel.unprivileged_bpf_disabled=1` | 非特权 BPF 关闭 |
| `net.core.bpf_jit_harden=2` | BPF JIT 加固 |
| `net.ipv4.tcp_syncookies=1` | SYN cookie |
| `net.ipv4.conf.*.rp_filter=1` | 反向路径过滤 |
| `net.ipv4.conf.*.accept_redirects=0` | 不接受重定向 |
| `net.ipv4.conf.*.send_redirects=0` | 不发送重定向 |
| `net.ipv4.ip_forward=0` / IPv6 forwarding=0 | 不做路由器 |
| `net.ipv6.conf.*.use_tempaddr=2` | IPv6 临时地址 |
| `fs.protected_*` | 链接/管道/symlink 保护 |

`nftables` 与 sysctl 都在启动时由 systemd 应用；修改后：
`sudo systemctl restart nftables` 或 `sudo sysctl --system`。

## 代理链

- `/etc/proxychains4.conf` 默认指向 `socks5 127.0.0.1 1080`，并开启 `proxy_dns`。
- `/etc/nezha/proxy.sh` 提供 `nezha_proxy_on [url]`、`nezha_proxy_off`、
  `nezha_proxy_status` 三个 shell 函数；zsh 登录时自动加载。
- `nezha-firefox-proxy on [port]` 修改当前 Firefox profile 的 `user.js`，写入 SOCKS5
  设置；`off` 恢复直连；`status` 查看。修改后需要重启 Firefox。
- Tor 没有预装。Waybar 的 `TOR` 指示只在 `127.0.0.1:9050` 有监听时出现；需要你
  自己安装/启动 Tor 或其他 SOCKS5 服务。

```sh
nezha_proxy_on socks5h://127.0.0.1:1080
proxychains4 curl https://example.com
nezha-firefox-proxy on 1080
```

`ALL_PROXY` 使用 `socks5h` 可以把 DNS 也交给代理解析；具体程序是否支持取决于客户端。
`proxychains4` 的 `proxy_dns` 负责其子进程的解析。

## 持久化的 OpSec

- 默认不自动解锁 LUKS；需要交互式 `nezha-persist unlock`。
- `NEZHA_PERSIST_AUTO=1` 只对未加密卷或可读 keyfile 生效；不要把 keyfile 放在与
  加密卷同一块未加密介质上。
- 解锁后 `/persistence` 对所有 root 进程可见；不要在解锁状态下运行不可信代码。
- `/persistence/keys` 映射到 `~/.ssh`，`/persistence/browser` 映射到 `~/.mozilla`。
- 卷上仍可能留下明文工作数据（loot、截图、浏览器缓存）；LUKS 只保护静态数据。

## 验证清单

```sh
nezha-status
hostname
cat /etc/machine-id
rfkill list bluetooth
resolvectl status
sudo nft list ruleset
sudo ss -tulpn
systemctl is-active nftables systemd-resolved NetworkManager
fc-list :lang=zh | head
localectl status
```

QEMU 冒烟测试覆盖其中大部分，并在串口输出 `NEZHA-SMOKE:` 结果。静态检查：

```sh
make check
```

## 已知限制

- MAC / 蓝牙地址轮换依赖驱动与固件，不是所有硬件都支持。
- 公共 DoT 解析器是信任转移；被封锁时会断网，而不是回退明文。
- 指纹防护是启发式；没有 RFP 时仍可能被高级指纹识别。
- 不禁用一切硬件接口；摄像头、麦克风、USB 存储仍存在，只是浏览器默认拒绝访问。
- 不提供内存加密、DMA 防护、固件校验或安全启动签名。
- live 账户密码公开且自动登录；物理接触是游戏结束。
- 没有安装器、没有自动更新机制；镜像需要重新构建或用持久化工具更新。
