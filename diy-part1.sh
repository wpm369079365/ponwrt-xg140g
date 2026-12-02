#!/bin/bash
# diy-part1.sh — 在源码 clone 完成、feeds 更新之前执行
# 工作目录: openwrt/
#
# 源码来自 wuziwei/ponwrt-ZN504-HG5585F（pbs05/ponwrt 的活跃增强 fork），
# 以下修复已由上游源码原生包含，本脚本无需重复注入：
#   - 931 IPv6 PPPoE 硬件流卸载三大 bug / 932 网桥从端口卸载
#   - 941/947/951/995 NPU 固件信息、SRAM 拥塞、bridge TTL、doorbell 修复
#   - package/honk + luci-app-honk + luci-lib-daeuniverse（eBPF 透明代理）
#   - 内核 BTF / eBPF CO-RE 配置
# 只做 XG-140G-MD 设备别名适配（上游只声明 040G-MD）。
set -euo pipefail

# ---------------------------------------------------------------------------
# XG-140G-MD 设备别名：040G-MD 与 140G-MD 同为 AN7581 同一块板子，
# 上游设备表只列 040G-MD-UBI，这里补上 140G-MD 别名与 SUPPORTED_DEVICES，
# 避免 sysupgrade 时因型号名不匹配被拒刷。
# ---------------------------------------------------------------------------
MK="target/linux/airoha/image/an7581.mk"
if [ -f "$MK" ]; then
    python3 - <<'PY'
from pathlib import Path
p = Path("target/linux/airoha/image/an7581.mk")
s = p.read_text(encoding="utf-8")
anchor = "define Device/nokia_xg-040g-md-ubi\n"
addition = (
    "  DEVICE_ALT0_VENDOR := Nokia Bell\n"
    "  DEVICE_ALT0_MODEL := XG-140G-MD\n"
    "  SUPPORTED_DEVICES += nokia,xg-140g-md\n"
)
if "XG-140G-MD" not in s and anchor in s:
    s = s.replace(anchor, anchor + addition, 1)
    p.write_text(s, encoding="utf-8")
    print("diy-part1: patched an7581.mk for XG-140G-MD alias")
else:
    print("diy-part1: XG-140G-MD alias already present or anchor missing (skip)")
PY
else
    echo "diy-part1: WARNING $MK not found"
fi

# ---------------------------------------------------------------------------
# 设备型号显示：040G-MD 与 140G-MD 是同一块板子（共用 DTS），上游 DTS 写死
# model = "Nokia XG-040G-MD (UBI)"。OpenWrt 的 LuCI 状态页与 /tmp/sysinfo/model
# 都取自 DTS 的 model 属性（DEVICE_ALT0_MODEL 只管 sysupgrade 校验，不改显示）。
# 这里把 model 改成 XG-140G-MD，让设备信息正确显示；compatible 保持 040G 不变，
# 确保 U-Boot / sysupgrade 仍按同一板子识别。
# ---------------------------------------------------------------------------
DTS="target/linux/airoha/dts/an7581-nokia_xg-040g-md-ubi.dts"
if [ -f "$DTS" ]; then
    sed -i 's/model = "Nokia XG-040G-MD (UBI)"/model = "Nokia XG-140G-MD (UBI)"/' "$DTS"
    if grep -q 'XG-140G-MD' "$DTS"; then
        echo "diy-part1: DTS model -> Nokia XG-140G-MD (UBI)"
    else
        echo "diy-part1: WARNING DTS model change did not apply"
    fi
else
    echo "diy-part1: WARNING $DTS not found"
fi

echo "diy-part1: done (upstream carries all AN7581 PPE/NPU fixes + Honk)"
