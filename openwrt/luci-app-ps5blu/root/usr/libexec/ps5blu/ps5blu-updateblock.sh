#!/bin/sh
# PS5 更新检查阻断（定向独立实例 + 按需重定向）：
# - 独立 procd dnsmasq（/etc/ps5blu-dnsblock.conf, 10.77.0.1:5353）常驻，不依赖 UCI dhcp，免疫 CordCloud/OpenClash 覆写
# - nft 表 ps5dns 仅把已越狱 PS5(target_ip) 的 DNS 重定向到 :5353；由 pldmgr daemon 在越狱成功后 redirect-on、离线/重启时 redirect-off
# - 因此开机/登录阶段走正常主 DNS（不卡登录）；越狱成功后才挡更新（NXDOMAIN 快速失败）
ACTION="${1:-apply}"
TARGET=$(uci -q get ps5blu.main.target_ip); [ -n "$TARGET" ] || TARGET=10.77.0.2
HOST=$(uci -q get ps5blu.main.host_ip); [ -n "$HOST" ] || HOST=10.77.0.1
CONF=/etc/ps5blu-dnsblock.conf
INIT=/etc/init.d/ps5blu-dnsblock
LEGACY_NFT=/usr/share/nftables.d/ruleset-pre/22-ps5-dns.nft
LIST="ps5.update.playstation.net update.playstation.net update2.playstation.net update3.playstation.net update4.playstation.net update.net.playstation.net al02.cdn.update.playstation.net gst.prod.dl.playstation.net gs2.ww.prod.dl.playstation.net gs2.prod.dl.playstation.net sgst.prod.dl.playstation.net oss.dl.playstation.net gs.ww.np.dl.playstation.net b0.ww.np.dl.playstation.net psn-rsc.prod.dl.playstation.net"
redirect_off() { nft delete table inet ps5dns 2>/dev/null; }
redirect_on() {
  [ -f "$CONF" ] || return 0
  redirect_off
  nft -f - <<EOF
table inet ps5dns {
	chain prerouting {
		type nat hook prerouting priority -110; policy accept;
		ip saddr $TARGET udp dport 53 counter redirect to :5353 comment "ps5blu: only jailed PS5 DNS -> update-block instance"
		ip saddr $TARGET tcp dport 53 counter redirect to :5353 comment "ps5blu: only jailed PS5 DNS TCP -> update-block instance"
	}
}
EOF
}
clean_legacy() {
  for e in $(uci -q show dhcp.@dnsmasq[0].address 2>/dev/null | sed -n "s/.*address='\([^']*\)'.*/\1/p"); do
    case "$e" in */#|/ps5.update.playstation.net/|/update.playstation.net/|/gst.prod.dl.playstation.net/) uci -q del_list dhcp.@dnsmasq[0].address="$e";; esac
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
      for d in $LIST; do echo "local=/$d/"; done
    } > "$CONF"
    rm -f "$LEGACY_NFT"
    redirect_off
    fw4 restart >/dev/null 2>&1
    [ -x "$INIT" ] && { "$INIT" enable; "$INIT" restart; }
    echo "updateblock: apply done (target=$TARGET -> ${HOST}:5353, 15 domains NXDOMAIN; redirect OFF until jailbreak success)"
    ;;
  remove)
    [ -x "$INIT" ] && { "$INIT" stop >/dev/null 2>&1; "$INIT" disable >/dev/null 2>&1; }
    rm -f "$CONF" "$LEGACY_NFT"
    redirect_off
    clean_legacy
    /etc/init.d/dnsmasq restart >/dev/null 2>&1
    fw4 restart >/dev/null 2>&1
    echo "updateblock: removed"
    ;;
  redirect-on) redirect_on; echo "updateblock: redirect ON for $TARGET" ;;
  redirect-off) redirect_off; echo "updateblock: redirect OFF" ;;
  status)
    n=$(grep -c '^local=/.*/' "$CONF" 2>/dev/null)
    echo "updateblock: standalone domains=$n/15 target=$TARGET listen=${HOST}:5353 pid=$(pgrep -f 'dnsmasq -C /etc/ps5blu-dnsblock.conf' | head -1) redirect_rules=$(nft list table inet ps5dns 2>/dev/null | grep -c redirect)"
    ;;
  *) echo "usage: $0 apply|remove|redirect-on|redirect-off|status"; exit 1;;
esac