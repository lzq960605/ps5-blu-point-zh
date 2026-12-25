#!/bin/sh
# PS5 更新检查阻断（定向独立实例）：只重定向已越狱目标 PS5(target_ip) 的 DNS 到独立 dnsmasq（HOST:5353）。
# 独立进程/独立 /etc/ps5blu-dnsblock.conf + procd 服务，不受 CordCloud/OpenClash 覆写 UCI dhcp / 重启 dnsmasq 影响。
# 主 dnsmasq / 其它设备（未越狱 PS5）不受影响；非更新域名转发回主 dnsmasq 127.0.0.1#53。
ACTION="${1:-apply}"
TARGET=$(uci -q get ps5blu.main.target_ip); [ -n "$TARGET" ] || TARGET=10.77.0.2
HOST=$(uci -q get ps5blu.main.host_ip); [ -n "$HOST" ] || HOST=10.77.0.1
CONF=/etc/ps5blu-dnsblock.conf
NFT=/usr/share/nftables.d/ruleset-pre/22-ps5-dns.nft
INIT=/etc/init.d/ps5blu-dnsblock
LIST="ps5.update.playstation.net update.playstation.net update2.playstation.net update3.playstation.net update4.playstation.net update.net.playstation.net al02.cdn.update.playstation.net gst.prod.dl.playstation.net gs2.ww.prod.dl.playstation.net gs2.prod.dl.playstation.net sgst.prod.dl.playstation.net oss.dl.playstation.net gs.ww.np.dl.playstation.net b0.ww.np.dl.playstation.net psn-rsc.prod.dl.playstation.net"
clean_legacy() {
  for e in $(uci -q show dhcp.@dnsmasq[0].address 2>/dev/null | sed -n "s/.*address='\([^']*\)'.*/\1/p"); do
    case "$e" in */#) uci -q del_list dhcp.@dnsmasq[0].address="$e";; esac
  done
  uci -q delete dhcp.ps5blu_dns 2>/dev/null
  uci commit dhcp 2>/dev/null
}
case "$ACTION" in
  apply)
    clean_legacy
    /etc/init.d/dnsmasq restart >/dev/null 2>&1
    {
      echo "port=5353"
      echo "listen-address=$HOST"
      echo "bind-dynamic"
      echo "no-resolv"
      echo "no-hosts"
      echo "no-poll"
      echo "user=dnsmasq"
      echo "group=dnsmasq"
      echo "server=127.0.0.1#53"
      for d in $LIST; do echo "address=/$d/#"; done
    } > "$CONF"
    mkdir -p /usr/share/nftables.d/ruleset-pre
    cat > "$NFT" <<EOF
table inet ps5dns {
	chain prerouting {
		type nat hook prerouting priority -110; policy accept;
		ip saddr $TARGET udp dport 53 counter redirect to :5353 comment "ps5blu: only jailed PS5 DNS -> update-block instance"
		ip saddr $TARGET tcp dport 53 counter redirect to :5353 comment "ps5blu: only jailed PS5 DNS TCP -> update-block instance"
	}
}
EOF
    nft delete table inet ps5dns 2>/dev/null
    fw4 restart >/dev/null 2>&1
    [ -x "$INIT" ] && { "$INIT" enable; "$INIT" restart; }
    echo "updateblock: standalone targeted apply done (target=$TARGET -> ${HOST}:5353, $(echo $LIST | wc -w) domains; main DNS/other devices untouched)"
    ;;
  remove)
    [ -x "$INIT" ] && { "$INIT" stop >/dev/null 2>&1; "$INIT" disable >/dev/null 2>&1; }
    rm -f "$CONF" "$NFT"
    nft delete table inet ps5dns 2>/dev/null
    clean_legacy
    /etc/init.d/dnsmasq restart >/dev/null 2>&1
    fw4 restart >/dev/null 2>&1
    echo "updateblock: standalone targeted removed"
    ;;
  status)
    n=$(grep -c '^address=/.*/#' "$CONF" 2>/dev/null)
    echo "updateblock: standalone instance domains=$n/$(echo $LIST | wc -w) target=$TARGET listen=${HOST}:5353 pid=$(pgrep -f 'dnsmasq -C /etc/ps5blu-dnsblock.conf' | head -1)"
    echo "nft redirect rules: $(nft list table inet ps5dns 2>/dev/null | grep -c redirect)"
    ;;
  *) echo "usage: $0 apply|remove|status"; exit 1;;
esac