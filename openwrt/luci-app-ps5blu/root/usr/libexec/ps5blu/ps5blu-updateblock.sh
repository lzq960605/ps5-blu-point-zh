#!/bin/sh
# PS5 更新检查阻断：用 dnsmasq address=/domain/# 返回 NULL（0.0.0.0 / ::），
# 不影响登录/桌面 UI，只封索尼更新元数据与更新 CDN。由 ps5blu init 在启用时调用。
ACTION="${1:-apply}"
LIST="ps5.update.playstation.net update.playstation.net update2.playstation.net update3.playstation.net update4.playstation.net update.net.playstation.net al02.cdn.update.playstation.net gst.prod.dl.playstation.net gs2.ww.prod.dl.playstation.net gs2.prod.dl.playstation.net sgst.prod.dl.playstation.net oss.dl.playstation.net gs.ww.np.dl.playstation.net b0.ww.np.dl.playstation.net psn-rsc.prod.dl.playstation.net"
changed=0
case "$ACTION" in
  apply)
    for d in $LIST; do
      entry="/$d/#"
      if ! uci -q show dhcp.@dnsmasq[0].address 2>/dev/null | grep -Fq "'$entry'"; then
        uci add_list dhcp.@dnsmasq[0].address="$entry" || exit 1
        changed=1
      fi
    done
    if [ "$changed" = "1" ]; then uci commit dhcp; /etc/init.d/dnsmasq restart >/dev/null 2>&1; fi
    echo "updateblock: applied ($(echo $LIST | wc -w) domains, changed=$changed)"
    ;;
  remove)
    for d in $LIST; do
      entry="/$d/#"
      if uci -q show dhcp.@dnsmasq[0].address 2>/dev/null | grep -Fq "'$entry'"; then
        uci -q del_list dhcp.@dnsmasq[0].address="$entry"
        changed=1
      fi
    done
    if [ "$changed" = "1" ]; then uci commit dhcp; /etc/init.d/dnsmasq restart >/dev/null 2>&1; fi
    echo "updateblock: removed (changed=$changed)"
    ;;
  status)
    n=0; for d in $LIST; do entry="/$d/#"; uci -q show dhcp.@dnsmasq[0].address 2>/dev/null | grep -Fq "'$entry'" && n=$((n+1)); done
    echo "updateblock: $n/$(echo $LIST | wc -w) domains active"
    ;;
  *) echo "usage: $0 apply|remove|status"; exit 1;;
esac
