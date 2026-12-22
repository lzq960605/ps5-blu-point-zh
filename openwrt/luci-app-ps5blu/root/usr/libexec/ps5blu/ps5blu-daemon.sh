#!/bin/sh
# PS5 Blu-Point OpenWrt 守护进程：开机/接口就绪后自动对 PS5 发 DHCPv6 诱饵包
IFACE="${PS5BLU_IFACE:-br-lan}"
FW="${PS5BLU_FW:-13.60}"
TARGET="${PS5BLU_TARGET:-10.77.0.2}"
IP="${PS5BLU_IP:-10.77.0.1}"
PAYLOAD="${PS5BLU_PAYLOAD:-relapse}"
FALLBACK="${PS5BLU_FALLBACK:-1}"
DIR=/usr/libexec/ps5blu
LOG=/tmp/ps5blu.log
ordered="13.60 13.42 13.40 13.20 13.00 12.70 12.60 12.40 12.20 12.02 12.00 11.60 11.40 11.20 11.00 10.60 10.40 10.20 10.01 10.00 9.60 9.40 9.20 9.00 8.60 8.40 8.20 8.00"

log() { echo "[$(date '+%F %T')] $*" >> $LOG; logger -t ps5blu "$*"; }

# 等接口出现
n=0
while ! ip link show dev "$IFACE" >/dev/null 2>&1; do
	n=$((n+1)); [ $n -gt 60 ] && { log "接口 $IFACE 不存在，退出"; exit 1; }
	sleep 1
done
# 给 LAN 加别名地址，供 PS5 手动网关/DNS 使用
ip addr show dev "$IFACE" | grep -q " $IP/" || ip addr add "$IP/24" dev "$IFACE" 2>/dev/null
log "PS5 Blu-Point 启动：iface=$IFACE fw=$FW target=$TARGET payload=$PAYLOAD fallback=$FALLBACK"
while :; do
	tries="$FW"
	[ "$FALLBACK" = "1" ] && tries="$FW $ordered"
	for f in $tries; do
		log "尝试固件 $f …"
		python3 "$DIR/exploit.py" --iface "$IFACE" --target-ip "$TARGET" --firmware "$f" --payload "$PAYLOAD" -v >> $LOG 2>&1
		rc=$?
		log "固件 $f 结束 rc=$rc"
		[ $rc -eq 0 ] && break
		[ "$FALLBACK" = "1" ] || break
	done
	sleep "${PS5BLU_INTERVAL:-30}"
done