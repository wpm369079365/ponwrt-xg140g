#!/bin/bash
# diy-part2.sh — 在 feeds install、.config 载入之后执行
# 工作目录: openwrt/
#
# 源码来自 wuziwei/ponwrt-ZN504-HG5585F，已原生带 BTF/eBPF 内核配置与
# Honk 包。本脚本只负责：配置开关对齐 + 默认设置。
#   - Honk on / HomeProxy + sing-box off
#   - 硬件流卸载 on（配合上游 931/932 内核补丁）
#   - LAN IP / root 密码（保留官方 pon0 WAN 布局）
#   - 关闭 sing-box naive 出站（历史遗留兜底）
set -euo pipefail

# --- 1) 确保 Honk 相关包 open、HomeProxy/sing-box close -----------------------
# wuziwei 源码的 configs/release.config 已含这些，但我们的 .config 是完整
# defconfig，这里统一 normalize 一次，保证结果确定。
ON_KEYS="CONFIG_PACKAGE_honk CONFIG_PACKAGE_luci-app-honk CONFIG_PACKAGE_v2ray-geoip CONFIG_PACKAGE_v2ray-geosite CONFIG_PACKAGE_bpftool-minimal CONFIG_PACKAGE_kmod-veth CONFIG_PACKAGE_kmod-nft-queue CONFIG_PACKAGE_kmod-nfnetlink-queue CONFIG_PACKAGE_kmod-sched-bpf CONFIG_PACKAGE_kmod-sched-core"
OFF_KEYS="CONFIG_PACKAGE_luci-app-homeproxy CONFIG_PACKAGE_sing-box CONFIG_PACKAGE_sing-box-tiny CONFIG_PACKAGE_luci-i18n-homeproxy-zh-cn"

for key in $ON_KEYS $OFF_KEYS; do
    sed -i "/^# $key is not set$/d; /^$key=/d" .config
done
for key in $ON_KEYS; do
    echo "$key=y" >> .config
done
for key in $OFF_KEYS; do
    echo "# $key is not set" >> .config
done

# 兜底：关闭 sing-box naive 出站
sed -i 's/^CONFIG_SING_BOX_BUILD_NAIVE_OUTBOUND=y/# CONFIG_SING_BOX_BUILD_NAIVE_OUTBOUND is not set/' .config
sed -i 's/^CONFIG_SING_BOX_TINY_BUILD_NAIVE_OUTBOUND=y/# CONFIG_SING_BOX_TINY_BUILD_NAIVE_OUTBOUND is not set/' .config

# --- 2) 默认设置：只改 LAN IP / root 密码 / 硬件流卸载，不覆盖 network --------
# 040G-MD / 140G-MD 是光猫，官方 board.d/02_network 把 pon0 设为 WAN、lan1-lan4
# 为 LAN，直接覆盖 network 会丢掉 pon0，导致光猫无法注册/拨号。
mkdir -p files/etc/uci-defaults

cat > files/etc/uci-defaults/99-xg140g-settings <<'EOF'
#!/bin/sh
# LAN 地址改为 10.0.0.1（保留官方生成的 pon0 WAN 与 lan 口布局）
if [ -f /etc/config/network ]; then
    uci -q set network.lan.ipaddr='10.0.0.1'
    uci -q set network.lan.netmask='255.255.255.0'
    uci -q commit network
fi

# root 密码设为 password（md5crypt hash）
echo 'root:$1$xg140g$gIXN4WOFLjad9ZLoIyvf./:0:0:99999:7:::' > /etc/shadow
chmod 600 /etc/shadow

# 默认开启硬件流卸载（配合上游 931/932 内核补丁，修复 IPv6 PPPoE 黑洞）
uci -q set firewall.@defaults[0].flow_offloading='1'
uci -q set firewall.@defaults[0].flow_offloading_hw='1'
uci -q commit firewall

exit 0
EOF
chmod +x files/etc/uci-defaults/99-xg140g-settings

echo "diy-part2: done (Honk on, HomeProxy/sing-box off, HW offload on)"
