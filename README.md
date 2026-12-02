# XG-140G-MD 固件（P3TERX 模板 · wuziwei 增强源码）

用 [P3TERX/Actions-OpenWrt](https://github.com/P3TERX/Actions-OpenWrt) 风格的工作流，从 [wuziwei/ponwrt-ZN504-HG5585F](https://github.com/wuziwei/ponwrt-ZN504-HG5585F) 编译诺基亚贝尔 **XG-140G-MD** 光猫固件。

该源码是 [pbs05/ponwrt](https://github.com/pbs05/ponwrt)（ImmortalWrt 6.18 内核）的活跃增强 fork，原生包含 AN7581 硬件流卸载与 NPU 稳定性修复；每次构建跟随上游 master 最新提交。

## 上游已包含的内核修复（对比 pbs05 官方）

| 补丁 | 作用 |
|---|---|
| `931` | 修复 AN7581 WAN IPv6 PPPoE 硬件流卸载三大 bug（L3 路由误入 L2 subflow 清零 PPPoE ID、NPU 端口 6 黑洞、MTU 1518 截断）——下行从几十 KB/s 卡顿恢复到线速 |
| `932` | 网桥从端口硬件卸载（br-lan 被 `-EINVAL` 拒绝，下行卸载率 17% → 90%+） |
| `941` / `947` / `951` / `995` | NPU 固件信息、SRAM 拥塞初始化、bridge TTL/hop-limit 保留、NPU mailbox doorbell 顺序修复 |

> 明确排除 `990/991/992/993/994`（WED / MT7916 WiFi 卸载补丁）——XG-140G-MD 是纯有线光猫，无无线。

## 设备说明

XG-140G-MD 与 XG-040G-MD 是同一块 AN7581 板子（共用 DTS）。上游设备表只列 `XG-040G-MD (UBI)`。`diy-part1.sh` 做两件事：

1. 给镜像补上 140G-MD 的 `DEVICE_ALT0_MODEL` 与 `SUPPORTED_DEVICES`，避免 sysupgrade 拒刷；
2. 把 DTS 的 `model` 从 `Nokia XG-040G-MD (UBI)` 改为 `Nokia XG-140G-MD (UBI)`，让 LuCI 状态页与 `/tmp/sysinfo/model` **显示为 XG-140G-MD**（compatible 保持不变，U-Boot 仍按同一板子识别）。

- 编译目标：`nokia_xg-040g-md-ubi`
- WAN：`pon0`（接光纤后由 PON 注册上网）
- LAN：`lan1`–`lan4`
- 默认地址：`10.0.0.1`，root 密码 `password`
- 硬件流卸载：默认开启（`flow_offloading` + `flow_offloading_hw`），由 931/932 补丁兜底

## 包含的插件

| 功能 | 包 |
|---|---|
| 透明代理 | `honk` + `luci-app-honk`（eBPF 零拷贝，内核 BTF/CO-RE 已开启；核心 `honk-core` 刷机后按需执行 `honk-install` 在线安装） |
| DDNS | `luci-app-ddns` + `ddns-scripts`，含 aliyun / cloudflare / dnspod / noip / freedns |
| 网盘 | `luci-app-openlist` + `openlist` |
| KMS | `vlmcsd` + `luci-app-vlmcsd` |
| 拨号 | PPPoE / `luci-proto-ppp` / `luci-proto-ipv6` + ponwrt 原生 PON |
| IPv6 | 内核 IPv6、`odhcp6c`、`odhcpd-ipv6only`、dnsmasq DHCPv6 均已开启 |
| USB 存储 | `block-mount` + `automount` + `ntfs-3g`（自动挂载、NTFS 读写） |
| 网络共享 | `samba4-server` + `luci-app-samba4` |
| 下载工具 | `luci-app-transmission` + Transmission daemon/CLI/remote/Web Control；aria2 已移除 |
| 主题 | argon，中文语言 |

已关闭：HomeProxy / sing-box（换成 Honk）。

## 构建

在 Actions 页面手动运行 **Build XG-140G-MD**（`workflow_dispatch`），或：

```bash
curl -X POST \
  -H "Authorization: Bearer <TOKEN>" \
  -H "Accept: application/vnd.github+json" \
  https://api.github.com/repos/wpm369079365/ponwrt-xg140g/actions/workflows/build.yml/dispatches \
  -d '{"ref":"main"}'
```

固件同时上传为 Artifact 和 GitHub Release。

## 文件结构

- `.config` — 单设备 + 所需插件的完整 defconfig
- `diy-part1.sh` — feeds 更新前：140G-MD 别名 + DTS model 改为 140G-MD
- `diy-part2.sh` — feeds 安装后：Honk on / HomeProxy+sing-box off、硬件流卸载 on、注入 LAN IP/密码
- `.github/workflows/build.yml` — 构建流程

## 刷机提醒

刷写光猫固件有风险，可能导致无法注册 PON 或丢失运营商数据。操作前务必备份原厂固件及 `bosa`/`ri` 校准分区。
