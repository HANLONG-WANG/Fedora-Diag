# fedora-diag

`fedora-diag` 是一个面向 Fedora／systemd 系统的通用命令行诊断收集器。它用于在系统冻结、崩溃、异常重启、驱动故障、磁盘或 I/O 问题、内存压力、应用崩溃、服务失败、桌面无响应、网络异常、USB 设备问题等场景中，生成一份可直接上传分析的压缩包。

它不是针对某一次故障写死的脚本。收集范围覆盖内核、systemd journal、进程与资源状态、硬件、存储、显卡与桌面、输入设备、网络、coredump 元数据、pstore、kdump、ABRT、软件包更新和关键配置。

## 1. 安装

解压源码包后进入目录：

```bash
cd fedora-diag-1.0.0
chmod +x install.sh
./install.sh
```

默认安装位置：

```text
/usr/local/bin/fedora-diag
/usr/local/share/doc/fedora-diag/README.md
```

安装过程只复制主程序和 README，不会创建服务、定时任务、内核参数或系统配置。

### 用户级安装

```bash
./install.sh --user
```

安装到：

```text
~/.local/bin/fedora-diag
~/.local/share/doc/fedora-diag/README.md
```

若 `~/.local/bin` 不在 `PATH` 中，安装脚本会显示应加入 shell 配置的命令。

### 同时安装推荐诊断工具

```bash
./install.sh --with-tools
```

这会通过 DNF 安装以下只读诊断工具：

```text
smartmontools
nvme-cli
lm_sensors
sysstat
ethtool
pciutils
usbutils
lshw
```

这些工具不是主程序运行的硬性依赖。未安装时，相应项目会标记为“跳过”，其余内容仍会正常收集。

### 卸载

系统级安装：

```bash
./install.sh --uninstall
```

用户级安装：

```bash
./install.sh --uninstall --user
```

卸载只删除程序与 README，不会删除已经生成的诊断包。

---

## 2. 两种使用场景

### 场景 A：系统崩溃后不得不重启

重启进入 Fedora 后运行：

```bash
fedora-diag post-reboot
```

也可使用以下等价命令：

```bash
fedora-diag crash
fedora-diag previous
fedora-diag after-reboot
```

最终只会在主目录生成一份文件：

```text
~/fedora-diag-post-reboot-YYYYMMDD-HHMMSS.tar.gz
```

此模式以**上一次启动**为主要分析对象，同时收集本次重新启动后的恢复信息。

### 场景 B：系统出现问题后两小时内，尚未重启

问题发生后，在系统仍可操作或已经自行恢复时运行：

```bash
fedora-diag live
```

最终只会在主目录生成一份文件：

```text
~/fedora-diag-live-YYYYMMDD-HHMMSS.tar.gz
```

默认收集当前启动中最近两小时的日志，并立即抓取进程、CPU、内存、swap、I/O、压力阻塞、桌面、显卡、输入设备和服务状态。

可改变时间窗口：

```bash
fedora-diag live --hours 4
```

允许范围为 1～168 小时。针对本项目约定的现场抓取场景，直接使用默认的两小时即可。

### 交互模式

直接运行：

```bash
fedora-diag
```

程序会要求选择：

```text
1) 重启后抓取上一次启动
2) 当前系统最近两小时现场抓取
```

---

## 3. 对系统会做什么

程序执行时会：

1. 请求一次 `sudo` 权限，用于读取 root journal、内核状态、硬件健康信息和崩溃元数据。
2. 在 `/var/tmp`（不可写时回退到 `/tmp`）下创建权限为 `0700` 的临时目录。
3. 运行一系列只读诊断命令，并对每条命令设置超时，防止某个故障组件永久拖住收集过程。
4. 默认执行一次尽力而为的隐私脱敏。
5. 在临时目录中打包。
6. 只把最终 `.tar.gz` 移动到当前用户的主目录。
7. 自动删除临时目录。

程序**不会**：

- 注销用户；
- 结束应用程序；
- 重启 GDM、GNOME Shell 或任何服务；
- 重启或关机；
- 修改 sysctl、内核参数、驱动设置或 systemd 配置；
- 执行 `fsck`、Btrfs scrub、修复操作或 SMART 自检；
- 清理 journal、coredump、缓存或软件包；
- 复制完整 core dump 或 `vmcore`；
- 读取 shell 历史、浏览器数据、源代码、用户文档或密码文件；
- 在主目录留下校验文件或解压目录。

SMART/NVMe 查询是只读查询，不会启动磁盘自检。它可能唤醒处于休眠状态的机械硬盘；不需要时可使用：

```bash
fedora-diag live --no-smart
```

---

## 4. 收集内容

压缩包内部按类别组织。以下为主要内容。

### 4.1 Manifest 与索引

```text
00-manifest.txt
01-quick-indicators.txt
95-redaction-report.txt
96-file-index.txt
97-optional-tools-not-installed.txt
98-collection-errors.txt
```

包括：

- 程序版本和模式；
- 抓取时间；
- 当前、上一次和目标 boot ID；
- 日志时间窗口及条目上限；
- 是否执行脱敏与 SMART 查询；
- 常见严重异常关键词的机械计数；
- 包内所有文件及大小；
- 未安装的可选工具；
- 超时或返回非零状态的收集命令。

`01-quick-indicators.txt` 只是关键词计数，不是自动诊断结论。

### 4.2 systemd journal

目录：

```text
10-journal/
```

收集：

- boot 列表、boot ID 和每次启动的首尾时间；
- 目标启动的系统 journal；
- 目标启动的完整内核 journal；
- warning～emergency 和 error～emergency 级别消息；
- 目标启动最后 10,000 条记录；
- 当前用户的 user journal；
- systemd-coredump、pstore、kdump 相关服务日志；
- GDM、logind、getty、suspend、resume、hibernate 相关日志；
- 广泛故障关键词筛选结果；
- 高频重复日志统计，用于发现日志风暴。

`post-reboot` 模式还会收集当前新启动的系统与内核日志，用于检查文件系统恢复、挂载、驱动加载和启动服务失败。

为避免日志风暴生成失控的大文件，主系统 journal 默认最多保留目标范围中最新的 250,000 条记录。完整内核日志、告警日志、末尾日志和关键词筛选文件会单独保存。

确认需要完全不限制条数时可运行：

```bash
fedora-diag post-reboot --full-journal
```

或：

```bash
fedora-diag live --full-journal
```

此选项在 journald 正在刷屏时可能生成很大的压缩包。

### 4.3 系统、启动、服务与软件包

目录：

```text
20-system/
```

收集：

- Fedora 版本、内核版本和内核命令行；
- systemd 版本、启动时间、运行时间、虚拟化类型；
- 当前桌面会话环境；
- loginctl 会话、用户、seat、TTY 状态；
- failed、activating、deactivating 和排队中的系统／用户 unit；
- `systemd-analyze time`、`blame`、`critical-chain`；
- bootloader 与已安装内核条目；
- 内核 taint、lockdown、SysRq、watchdog、hung-task 参数；
- 已加载内核模块、中断、softirq 和锁；
- SELinux、Secure Boot、audit 和 AVC 拒绝记录；
- 最近 DNF 事务；
- 最近安装／更新的 RPM；
- 内核、systemd、glibc、固件、Mesa、GNOME、NVIDIA、存储、网络、音频、虚拟化等关键软件包版本；
- Flatpak 应用和 runtime；
- journal 占用、持久化路径与 journald 服务状态。

### 4.4 当前进程与资源现场

目录：

```text
30-runtime/
```

收集：

- 按 CPU 和内存排序的完整进程快照；
- PID、PPID、状态、TTY、优先级、CPU、RSS、运行时间、wait channel、命令行；
- 两次 `top` 快照；
- `/proc/meminfo`、swap、PSI pressure、vmstat、zoneinfo 和 slab 摘要；
- 多次 `vmstat` 采样；
- 安装 `sysstat` 时的 `iostat` 与 `pidstat` 采样；
- systemd cgroup 资源快照；
- D 状态不可中断任务和可读取的内核栈；
- CPU 与内存占用最高进程的 `/proc` 详细状态、线程、I/O、cgroup、limits、内核栈和文件描述符数量；
- Podman、Docker、libvirt 和 systemd machine 的状态（存在时）。

`live` 模式下，这一部分通常是判断“系统尚未完全死机但极度迟缓”的关键证据。

### 4.5 硬件、温度与 RAS

目录：

```text
40-hardware/
```

收集：

- CPU 拓扑、特性和频率；
- BIOS、主板、CPU 插槽和内存条 DMI 信息；
- PCI 设备、内核驱动和能力；
- USB 设备与拓扑；
- 温度、电压和风扇传感器；
- thermal zone、cooling device、供电与 CPU governor；
- fwupd 可见设备；
- EDAC、MCE 和 RAS 状态（工具存在时）；
- 电池／供电、rfkill、Bluetooth、PipeWire／WirePlumber、PulseAudio 兼容层和打印服务摘要。

序列号、资产标签等身份字段会在默认脱敏阶段处理。

### 4.6 存储与文件系统

目录：

```text
50-storage/
```

收集：

- 块设备、容量、文件系统、挂载点、传输类型和扇区信息；
- mount 选项、空间和 inode 使用率；
- swap、`/proc/diskstats` 和 RAID 状态；
- Btrfs filesystem usage、device stats 和设备信息；
- XFS 几何信息；
- LVM、device-mapper、MD RAID 和 ZFS 状态；
- 物理磁盘的选定 udev 属性；
- SMART/NVMe 健康、错误计数和历史记录。

程序不会运行文件系统修复、scrub、trim 或磁盘自检。

### 4.7 显卡、桌面、DRM 与输入设备

目录：

```text
60-graphics-input/
```

收集：

- 显卡 PCI 设备和驱动；
- NVIDIA、AMDGPU、i915、Xe、DRM 模块状态与参数；
- DRM connector 的连接状态、启用状态和可用模式；
- `nvidia-smi` 摘要与详细查询；
- GNOME Shell、Mutter、GDM 版本；
- GNOME 扩展启用／禁用状态、版本和扩展配置；
- GNOME Shell D-Bus 是否仍能响应；
- OpenGL 与 Vulkan renderer 摘要（工具存在时）；
- `/proc/bus/input/devices`、libinput 和 USB HID 拓扑。

这部分适用于黑屏、无法点亮、鼠标不动、Wayland／Mutter／GNOME 卡死、GPU reset、驱动异常和 TTY 显示问题。

### 4.8 网络与解析

目录：

```text
70-network/
```

收集：

- interface、地址、路由、policy rule 和 neighbor 状态；
- socket 摘要及监听端口；
- systemd-resolved 状态和 `resolv.conf`；
- NetworkManager general、radio、device 和 active connection 状态；
- 每个网卡的驱动、链路和 offload 信息；
- firewalld 与 nftables 状态；
- 无线接口与当前 link 信息，不执行主动扫描。

默认脱敏会处理常见 IP、MAC、SSID／connection name 等字段，但脱敏不是绝对保证。

### 4.9 崩溃证据

目录：

```text
80-crash/
```

收集：

- 目标 boot 的 `coredumpctl list`；
- 最近 coredump 的元数据和 journal 中已记录的 stack trace；
- **不复制 core dump 二进制内容**；
- pstore／ramoops 文本；
- kdump 服务状态和 `/var/crash` 文件清单；
- 最多 32 MiB 的 `vmcore-dmesg`、backtrace、文本和日志文件；
- **明确排除 `vmcore` 二进制文件**；
- ABRT 问题摘要和 spool 清单；
- `/var/lib/systemd/coredump` 的占用与文件名；
- reboot、shutdown、crash 和登录历史。

因此，你自己开发的软件发生崩溃时，系统记录的 coredump 元数据和 stack trace 可以进入诊断包，但程序不会上传可能包含大量内存内容和敏感数据的完整 core 文件。

### 4.10 关键配置

目录：

```text
90-config/
```

收集：

- `fstab`、`crypttab`、GRUB 和 kernel cmdline；
- `/etc/sysctl.conf` 与 sysctl drop-in；
- modprobe 和 dracut drop-in；
- systemd coredump、journald、logind、sleep、OOM、system/user manager 的有效配置；
- `systemd-delta` 显示的本地覆盖；
- 资源限制、`kernel.core_pattern` 和有效 coredump 策略。

不会读取 NetworkManager 密钥文件、SSH 私钥、浏览器配置或用户项目配置。

---

## 5. 隐私与脱敏

默认情况下，程序在打包前进行尽力而为的文本脱敏，处理：

- 当前用户名和主目录路径；
- hostname；
- IPv4／IPv6 地址；
- MAC 地址；
- 常见序列号、资产标签、machine ID／system UUID 字段；
- 常见 SSID 和 NetworkManager connection name；
- 常见 `password=`、`token=`、`api_key=`、Bearer token、URL 用户名密码等模式。

映射后的 IP、MAC 和 SSID 使用编号占位符，尽量保留“同一个值在不同日志中仍是同一个对象”的关联关系。

但必须注意：

- journal 和程序命令行由系统中的程序自行生成；
- 某些程序可能使用非标准格式输出路径、账号、令牌或业务数据；
- 自动脱敏无法保证覆盖所有敏感信息。

上传前可查看包内目录：

```bash
tar -tzf ~/fedora-diag-*.tar.gz | less
```

需要人工审查时，可自行解压到临时目录：

```bash
mkdir -p /tmp/fedora-diag-review
tar -xzf ~/fedora-diag-*.tar.gz -C /tmp/fedora-diag-review
```

程序本身不会在主目录生成解压目录。

若某次问题要求保留精确 IP、hostname、用户名或序列号，可显式关闭脱敏：

```bash
fedora-diag live --no-redact
```

只有在理解隐私影响后才应使用此选项。

---

## 6. 对 coredump 的处理

本程序**不会更改**系统的 coredump 策略，也不会关闭你自己开发的软件的 core dump。

它只读取：

- `coredumpctl list`；
- `coredumpctl info`；
- journal 中已经存在的 crash metadata 和 stack trace；
- coredump 存储目录的大小和文件名。

它不会执行：

```text
coredumpctl dump
coredumpctl debug
```

也不会把 `/var/lib/systemd/coredump/` 中的完整 core 文件复制进包。

因此，应用程序之后仍可正常通过以下方式调试：

```bash
coredumpctl list
coredumpctl info <程序名>
coredumpctl debug <程序名>
```

---

## 7. 上一次启动日志不存在时

`post-reboot` 依赖 journal 中仍保留 `-1` 启动记录。若程序显示没有上一次启动：

- journal 可能只保存在 `/run`，重启后已消失；
- 日志可能被 vacuum；
- 故障前 journald 未能落盘；
- pstore／kdump 仍可能提供内核级证据。

程序仍会生成压缩包，并包括当前启动、pstore、kdump、coredump、ABRT、硬件和系统状态；同时在 `98-collection-errors.txt` 中明确标注上一次启动日志不可用。

可检查 Fedora 当前是否有持久 journal：

```bash
ls -ld /var/log/journal
journalctl --list-boots
```

本程序不会自动修改 journald 持久化配置。

---

## 8. 错误与退出行为

诊断系统本身可能处于异常状态，因此程序采用“尽量继续”的策略：

- 单个可选命令未安装：记录在 `97-optional-tools-not-installed.txt`；
- 单个命令失败或超时：记录在 `98-collection-errors.txt`；
- 其余项目继续收集；
- 只要打包步骤成功，仍会生成诊断包。

以下情况会直接失败并且不在主目录留下半成品：

- 缺少核心命令；
- 无法取得必要 sudo 权限；
- 无法创建临时目录；
- 主目录不可写；
- tar/gzip 打包失败；
- 用户中断收集。

---

## 9. 推荐工作流

系统已经重启：

```bash
fedora-diag post-reboot
```

系统未重启，问题发生在两小时内：

```bash
fedora-diag live
```

命令结束后终端会显示唯一需要上传的文件，例如：

```text
Archive: /home/<USER>/fedora-diag-live-20260802-124045.tar.gz
```

直接上传该 `.tar.gz` 文件即可。无需手动解压，也无需生成校验文件。

---

## 10. 命令摘要

```bash
# 上一次启动／崩溃后重启
fedora-diag post-reboot

# 当前启动最近两小时
fedora-diag live

# 当前启动最近四小时
fedora-diag live --hours 4

# 不限制主 journal 条目数
fedora-diag post-reboot --full-journal

# 跳过 SMART/NVMe 健康查询
fedora-diag live --no-smart

# 禁用自动隐私脱敏
fedora-diag live --no-redact

# 查看帮助与版本
fedora-diag --help
fedora-diag --version
```

## 11. 设计边界

`fedora-diag` 的目标是生成一份大小可控、诊断覆盖面广、可直接上传的文本型证据包。它不替代：

- 完整 `vmcore` 的内核调试；
- 完整应用 core dump 的 GDB 调试；
- 专用硬件压力测试；
- 离线文件系统检查；
- 网络抓包；
- 厂商专用 GPU bug report。

出现需要这些深度材料的情况时，可以依据本包中的初步证据再单独收集，避免每次都生成数 GB 的高敏感度文件。
