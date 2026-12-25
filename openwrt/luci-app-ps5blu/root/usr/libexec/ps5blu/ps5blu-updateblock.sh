#!/bin/sh
# PS5 更新检查阻断（定向）：只为已越狱目标 PS5 (target_ip) 的 DNS 启动第二个 dnsmasq 实例（10.77.0.1:5353）
# 主 dnsmasq / 其它设备（未越狱 PS5）完全不受影响；未匹配域名转发回主 dnsmasq 127.0.0.1#53。
ACTION="${1:-apply}"
TARGET=$(uci -q get ps5blu.main.target_ip); [ -n "$TARGET" ] || TARGET=10.77.0.2
HOST=$(uci -q get ps5blu.main.host_ip); [ -n "$HOST" ] || HOST=10.77.0.1
SEC=dhcp.ps5blu_dns
LIST="ps5.update.playstation.net update.playstation.net update2.playstation.net update3.playstation.net update4.playstation.net update.net.playstation.net al02.cdn.update.playstation.net gst.prod.dl.playstation.net gs2.ww.prod.dl.playstation.net gs2.prod.dl.playstation.net sgst.prod.dl.playstation.net oss.dl.playstation.net gs.ww.np.dl.playstation.net b0.ww.np.dl.playstation.net psn-rsc.prod.dl.playstation.net"
NFT=/usr/share/nftables.d/ruleset-pre/22-ps5-dns.nft
case "$ACTION" in
  apply)
    # 清掉旧版全局 address 规则（避免影响未越狱 PS5 的 PSN）
    for e in $(uci -q show dhcp.@dnsmasq[0].address 2>/dev/null | sed -n "s/.*address='\([^']*\)'.*/\1/p"); do
      case "$e" in */#) uci -q del_list dhcp.@dnsmasq[0].address="$e";; esac
    done
    uci -q delete $SEC 2>/dev/null
    uci set $SEC=dnsmasq
    uci set $SEC.port='5353'
    uci set $SEC.listen_address="$HOST"
    uci set $SEC.noresolv='1'
    uci set $SEC.boguspriv='0'
    uci set $SEC.localise_queries='0'
    uci set $SEC.rebind_protection='0'
    uci set $SEC.expandhosts='0'
    uci set $SEC.domainneeded='0'
    uci set $SEC.authoritative='0'
    uci set $SEC.readethers='0'
    uci set $SEC.local_service='0'
    uci add_list $SEC.server='127.0.0.1#53'
    for d in $LIST; do uci add_list $SEC.address="/$d/#"; done
    uci commit dhcp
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
    /etc/init.d/dnsmasq restart >/dev/null 2>&1
    nft delete table inet ps5dns 2>/dev/null
    fw4 restart >/dev/null 2>&1
    echo "updateblock: targeted apply done (target=$TARGET via ${HOST}:5353, $(echo $LIST | wc -w) domains; other LAN devices untouched)"
    ;;
  remove)
    uci -q delete $SEC 2>/dev/null
    uci commit dhcp
    rm -f "$NFT"
    nft delete table inet ps5dns 2>/dev/null
    /etc/init.d/dnsmasq restart >/dev/null 2>&1
    fw4 restart >/dev/null 2>&1
    echo "updateblock: targeted removed (global rules untouched)"
    ;;
  status)
    n=$(uci -q show $SEC 2>/dev/null | grep -o "\.address=" | wc -l)
    echo "updateblock: targeted instance=$SEC domains=$n/$(echo $LIST | wc -w) target=$TARGET"
    nft list table inet ps5dns 2>/dev/null | grep -c redirect || true
    ;;
  *) echo "usage: $0 apply|remove|status"; exit 1;;
esac