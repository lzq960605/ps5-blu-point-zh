## v1.3.6 — 修复越狱成功后 PS5 无网（DNS 重定向落到错误地址）

- 现象：PS5 13.60 越狱成功、`RELAPSE: DONE`、pldmgr 推送 `PUSH_OK`，但 SmartTube 等应用无网/解析失败；`/proc/net/nf_conntrack` 显示 `10.77.0.2 → 10.77.0.1:53` 的 DNS 请求全部 `[UNREPLIED]`、回包 `packets=0`。
- 根因：`br-lan` 同时存在主地址 `192.168.10.1` 与插件追加地址 `10.77.0.1`；`ps5blu-updateblock.sh` 的 nft 规则 `redirect to :5353` 不写地址时会重定向到接口主地址 `192.168.10.1:5353`，而 `ps5blu-dnsblock` 的 dnsmasq 只监听 `10.77.0.1:5353`，导致 PS5 的 DNS 请求无人响应（其他 192.168.10.x 设备不受影响）。
- 修复：两条 DNS 规则改为 `dnat ip to $HOST:5353`（显式 `10.77.0.1:5353`），`fw4 check` 通过、`inet ps5dns` 表存在，路由器上测试 DNS 解析正常；已在 13.60 PS5 上验证越狱后可正常上网/打开 SmartTube。
- 同步更新：版本升至 1.3.6、OpenWrt payload/Windows exe/海报/README；iStore `istoreos-app-hub` PR 分支同步到 1.3.6。

## v1.3.5 — 回退核心到 02d673f（修复最新链 CE-108262-9 SceShellUI 崩溃回归）

- Issue #31：用户报告 v1.3.0/最新链（b80354b）在固件 11.00 / 12.4 / 13.0 / 13.60 上越狱成功后打开媒体应用再从 Media 切到 Games 会导致 SceShellUI 卡顿/崩溃 CE-108262-9；上游 Gl0ttis 给出 `02d673f` 测试，13.00 实测漏洞成功且回归不再出现。
- v1.3.5 将核心整体回退到 `02d673f`（Merge PR #19，2026-12-27）：
  - 恢复 kexp → elfldr 链与 `external/post_esc.bin`、`external/wobkot-kexp.bin`、`external/wobkot-elfldr.elf`；
  - 保留 v1.3.3 已有的 derive-N 扫描 / bootstrap 修复和 PR #19 的 2.00 GOT leak 修复；
  - 移除 b80354b 的直载 JIT elfldr、`--send`、`--forever` 等新增（回归范围在 02d673f 与 v1.3.0 之间）。
- 保留本分支定制：`exploit.py --target-ip` 邻居 MAC→EUI-64 来源过滤（三路合并到 02d673f，0 冲突）；`chains/relapse.py` 的 45s `_recv_exact` 与 `RELAPSE: DONE` 标记；OpenWrt payload 同步回退；Makefile 升到 1.3.5；Windows exe 重建为 v1.3.5。
- 说明：本分支尚未在 13.60 实机复测 02d673f；v1.3.3（cad94db 链）和 v1.3.5（02d673f 链）均可作回退/测试。
- 附件：luci-app-ps5blu_1.3.5-r1_all.ipk、PS5_BluPoint_v1.3.5_win_x64.exe。

## v1.3.4 — 同步上游 b80354b（去 kexp 直载 elfldr / --send / --forever / 来源过滤修复）

- 同步上游 `cad94db` → `b80354b`（2027-01-01 最新）：
  - Relapse 不再经 kexp：`external/post_esc_nkexp.*` 负责提权后 shellcode，内核链在 JIT 共享内存中直接解析并加载 `external/elfldr-ps5.elf`；`external/kexp`、`wobkot-kexp.bin`、`wobkot-elfldr.elf`、`post_esc.*` 已移除；
  - 新增 `exploit.py --send <ELF>`（越狱成功后经 IPv6 link-local 投递 ELF 到 9021）与 `--forever` 常驻 DHCPv6 服务；
  - 修复 timer 线程死亡与 elfldr 可靠性（上游 PR #29，10/10 批次验证）、early ucred+OID 恢复、per-FW spray 覆盖、RA 优先级 High、DHCPv6 socket `SO_BINDTODEVICE` 绑定（Linux）、按来源过滤 DHCPv6 Request/重传（PR #28/`93f2d26`）；
  - 支持固件范围扩展为 2.00–13.60 完整链 + 14.00 用户态 PoC（14.42+ 已修补）；`tools/emu_scenet.c`、`tools/run_emu.py`、`Makefile` 上游已移除；
  - `pyproject.toml`、`AGENTS.md`、`.gitmodules`（`external/elfldr` 子模块）、`external/flat.ld` 随上游新增。
- 保留/适配本分支定制：
  - `exploit.py` 保留可选 `--target-ip`（默认 `10.77.0.2`）：按邻居表 MAC→EUI-64 link-local 过滤 Solicit/重传，非 PS5 来源直接忽略；OpenWrt daemon 与 Windows GUI 的传参不变；
  - 在 `run_fn` 成功/失败后打印 `RELAPSE: DONE (...)` / `RELAPSE: NOT DONE (...)`，保持 daemon 对成功标记的检测；
  - `chains/relapse.py` 使用上游已放宽的 45s `_recv_exact` 超时；
  - OpenWrt `luci-app-ps5blu` payload 同步为上游新核心文件，删除旧 kexp/wobkot 文件；Makefile 升至 1.3.4；
  - 重新构建 `PS5_BluPoint_v1.3.4_win_x64.exe`（内置新 exploit 全链路）并更新 SHA256SUMS。
- 说明：上游 `b80354b` 未在本分支 13.60 实机复测；建议保留 v1.3.3 ipk/exe 作回退。
- 附件：luci-app-ps5blu_1.3.4-r1_all.ipk、PS5_BluPoint_v1.3.4_win_x64.exe。

# 更新日志（简体中文分支）

## v1.3.3 — 同步上游 cad94db（derive-N 扫描修复 / 来源改用 Solicit 链路本地地址）

- 同步上游 `652217f` → `ade513b`（合并提交 `cad94db`）：
  - 扫描 pool 中的 `buf_hdr` 候选而不是只硬编码两个地址；`buf_hdr` / `buf_data_off` 通过 exploit 地址计算一路传入 relapse bootstrap 与 orchestrator；
  - bootstrap 读取由 `read()` 改为 `recvfrom(MSG_WAITALL)`，避免分片/短读导致 bootstrap 失败；
  - 移除 `--target-ip` 依赖，exploit 内部所有 ping 改用 Solicit 里的 IPv6 link-local 地址。
- 保留简体分支定制：`exploit.py` 重新加回可选 `--target-ip`（默认 10.77.0.2），仅用于 zh 的邻居表 MAC→EUI-64 来源过滤查表，避免路由器 daemon 传参报错；重发 Solicit/Request 仍按 `_is_ps5` 过滤；`_recv_exact` timeout=45；中文 README/海报；updateblock 15 域名（7 系统 + 8 游戏 CDN，登录域名放行）；RSTRIP、pldmgr 推送、休眠守护等既有修复不变。
- 说明：上游新 derive-N 扫描逻辑未经本分支 13.60 实机复测；2.xx/14.00 相关需对应固件验证。
- 附件：luci-app-ps5blu_1.3.3-r1_all.ipk、PS5_BluPoint_v1.3.3_win_x64.exe、00_all_in_one.png v1.3.3。

## v1.3.2 — 同步上游 563a404（2.xx GOT leak / 原生 SPRX 模拟器 / 14.00 offsets 补齐 / 提速）

- 同步上游 `87255d2` → `a8f0ac9`（含中间 PR #16 提交；`d2ec4ea` 已被上游 `563a404` revert，净效果为跳过）：
  - `87255d2`：2.xx GOT leak 支持、原生 SPRX 模拟器（`tools/emu_scenet.c`、`tools/run_emu.py`，替换旧 `tools/replay_chain.py`）、`emu_scenet` DYNLIBDATA 修复、`kaslr_leak.py` 修正；
  - `dd023bd` 等：单次 exchange 与 Relapse 阶段提速；`cace872` 恢复 `setup_batch` sleep 保持 Relapse 稳定；
  - `a8f0ac9`：补齐 14.00 offsets 的 SCENET、LC_GADGETS、LK_WRAPPERS。
- 保留简体分支定制：动态 PS5 MAC/EUI-64 来源过滤；新单次流程改为对**重发 Solicit 与 Request 都做 `_is_ps5` 过滤**；`_recv_exact` timeout=45；`poc.py` 轮询采用上游更快的 `max(0.001, ...)`；中文 README/海报；OpenWrt payload 同步更新并升版到 1.3.2；更新阻断、RSTRIP、pldmgr 推送、休眠守护等既有修复保持不变。
- 说明：上游新链接未经本分支 13.60 实机复测；从上游差异看 13.60 原偏移未变，但 2.xx/14.00 相关新增需对应固件验证。
- 附件：luci-app-ps5blu_1.3.2-r1_all.ipk、PS5_BluPoint_v1.3.2_win_x64.exe、00_all_in_one.png v1.3.2。

## v1.3.1 — 定向更新阻断改为独立 procd dnsmasq（免疫 CordCloud/OpenClash 覆写 DNS）

- 问题：v1.3.0 的定向实例用 UCI `dhcp.ps5blu_dns` 命名 dnsmasq；CordCloud/OpenClash 启动或重载时会整份覆写 `dhcp` 配置（日志可见“覆写完成/守护程序：重新设置 Dnsmasq 的 DNS 转发选项…”，主 DNS 被改为 `127.0.0.1#7974`），把命名实例的 `server=127.0.0.1#53` 冲掉 → 已越狱 PS5 的 `10.77.0.1:5353` 对 PSN/Google 等普通域名返回 no-address（没网）。
- 修复：定向实例改为**独立配置文件 `/etc/ps5blu-dnsblock.conf` + 独立 procd 服务 `/etc/init.d/ps5blu-dnsblock`**（`dnsmasq -C /etc/ps5blu-dnsblock.conf -k`，监听 `10.77.0.1:5353`，15 条更新域名返回 NULL，其余 `server=127.0.0.1#53`）；不再使用 UCI 命名实例。apply 时清理旧 `dhcp.ps5blu_dns` / 旧全局 address 规则。
- nft `ps5dns` 仍仅重定向源 `10.77.0.2` 的 UDP/TCP 53 到 :5353；未越狱 PS5 用主 DNS `192.168.10.1`，完全不受影响。
- 路由器实测（模拟 CordCloud 重启主 dnsmasq 后）：
  - 独立实例 PID 存活、仅监听 `10.77.0.1:5353`；
  - 主 DNS：fsa01→23.213.218.166、gst→真实 CDN、accounts.api→104.115.209.4、google→真实 IP；
  - 定向 DNS：fsa01/gst→0.0.0.0（更新被挡）、accounts/api→104.115.209.4、google→真实 IP（普通上网/PSN正常）。
- 继承 v1.3.0：上游 efdf762 单次 DHCPv6 exchange（13.60 实测 10.5s）、36 分钟断电修复、来源过滤、RSTRIP:=true + 原始 pldmgr、PUSH_BAD_ELF、python3-codecs、休眠安全 daemon、conffiles/postinst/prerm、Windows exe v1.3.1。
- 附件：luci-app-ps5blu_1.3.1-r1_all.ipk、PS5_BluPoint_v1.3.1_win_x64.exe、00_all_in_one.png v1.3.1。

## v1.3.0 — 单次 DHCPv6 exchange（13.60 实测 10.5s）· 定向更新阻断（只挡已越狱 PS5，不伤未越狱 PS5 的 PSN）

- **同步上游 `efdf762`（含 `bcf1cb4`、`86f1dd3`、`8942420`、`144dcb4`）**：
  - `bcf1cb4` Single-exchange exploit：OOB Advertise → Request(N) → **直接 Exploit Reply**（GOT overflow/unlink/timer chain）→ timer1 带 GOT 的 Request → ROP → TCP pivot；不再等第二次 Solicit。`efdf762` README 标称约 10s。
  - `poc.py derive_N` 改为候选法（支持 warm/alt receive slot 的 bk 未对齐情况）；`rop.py`/`chains/relapse*.py`/`offsets.py` 同步 4.xx–6.xx、2.xx–5.xx 修正。
  - 13.60 实机：19:25:01 越狱成功，`Exploit time: 10.5s`（旧版 14.5–15.6s），`RELAPSE: DONE — DHCPv6 thread exited, TCP closed`，PUSH_OK attempt=2。
- **更新阻断改为按目标 PS5 定向（修复误伤未越狱 PS5 的 PSN）**：
  - 不再写全局 `dhcp.@dnsmasq[0].address`；新增独立实例 `dhcp.ps5blu_dns`（dnsmasq 监听 `10.77.0.1:5353`，15 条更新域名返回 NULL，其余转发 `127.0.0.1#53`）。
  - 新增 nft 表 `ps5dns`（`ruleset-pre/22-ps5-dns.nft`）：仅 `ip saddr 10.77.0.2`（已越狱 target_ip）的 udp/tcp 53 重定向到 :5353；未越狱 PS5/其它设备走主 DNS `192.168.10.1:53`，0 条阻断，PSN 正常。
  - 实测：主 DNS 解析 fsa01/gst/accounts 均真实 IP；定向实例 fsa01/gst → 0.0.0.0/::，accounts.api.playstation.com → 真实 184.27.40.38。
  - `block_updates` 默认恢复 `1`；旧全局规则 apply 时自动清理；`remove` 删除独立实例与 nft 表。
- 保留 zh：动态 PS5 来源过滤（新单次流程 3 处）、`wait_msg` poll 0.1s（Linux/Windows）、`_recv_exact` timeout=45、中文 README/海报、`RSTRIP:=true` + 原始 pldmgr 2,845,144 B、`PUSH_BAD_ELF`、自适应推送×35、`python3-codecs`、休眠安全 daemon（端口探测需先掉线）、`/var/run` 副本防升级退出、conffiles+postinst、prerm 清理。
- Windows exe 已用上游单次 exchange + 来源过滤代码重建；`tools/ps5upload_standby_guard.ps1` 默认不在本 ipk 内，桌面包可用（待机自动关/上线自动重开，可自行停用）。
- 附件：luci-app-ps5blu_1.3.0-r1_all.ipk、PS5_BluPoint_v1.3.0_win_x64.exe、00_all_in_one.png v1.3.0。

## v1.2.9 — 上游修复越狱后约 36–37 分钟断电崩溃（exit DHCPv6 thread + repair_net_state）

- **根因（上游确认）**：越狱成功后 DHCPv6 线程被留在 usleep 休眠，约 36–37 分钟后触发崩溃/断电；本分支 13.60 实测四次离线间隔均为越狱成功后 37m01s–37m05s，与旧/新 TCP pivot、更新阻断 7/15 条、PS5Upload 客户端均无关。
- **同步上游 `2bc4f3f`（包含 `7e2e2e9`、`1ceab1c`）**：
  - `7e2e2e9` Fix ~36-minute crash: exit DHCPv6 thread instead of sleeping（`rop.py` 增加 `repair_net_state()` + `exit_thread()`，退出 DHCPv6 线程不再 sleep）
  - `2bc4f3f` Remove exit_thread_clean; standardize on repair_net_state + exit_thread（`chains/relapse.py`、`chains/relapse_stages.py`、`rop.py`）
  - `1ceab1c` Fix RSI clobber on 2.00–5.50: pop_rdx uses mov rdx,rsi fallback（`rop.py`）
  - 保留 zh：`_recv_exact` timeout=45、动态 PS5 来源过滤、README 中文、更新阻断 15 域名、休眠安全 daemon、端口探测重武装。
- **13.60 实测**：05:07:10 越狱成功 `Exploit time: 15.6s`，日志出现 `RELAPSE: DONE — DHCPv6 thread exited, TCP closed`；到 06:10 已存活 63 分钟（旧版 37 分钟必挂），之后正常进入休眠，夜间稳定，不再断电。
- 继承全部前版：上游 91ab2ca 固件覆盖/TCP pivot；`RSTRIP:=true` + 原始 pldmgr 2,845,144 B、`PUSH_BAD_ELF`、自适应推送 ×35、来源过滤、防升级杀 daemon、conffiles+postinst、端口探测、`python3-codecs`、内置更新阻断 15 域名、RA1/poll0.1/timeout45、KASLR 0.2s 稳定版。
- 附件：luci-app-ps5blu_1.2.9-r1_all.ipk、PS5_BluPoint_v1.2.9_win_x64.exe、00_all_in_one.png v1.2.9。

## v1.2.8 — 休眠安全：端口探测重武装需先检测到 PS5 真实掉线

- 修复 v1.2.5–v1.2.7 daemon 端口探测对休眠的误判：PS5 进入休眠/网络待机时 ping 仍通、但 9021/8084/9020 关闭，旧逻辑约 10 秒后误判「已重启未越狱」，清 done 并向休眠机发 RA，两轮无 Solicit 后熔断（12-23 18:54–19:06 实测日志）。
- 新逻辑：只有**先观察到 PS5 真实掉线（连续离线 ≥3 次约 6 秒）后重新上线**，端口探测才生效（上线后 9021/8084/9020 连续 5 次全关约10秒 → 重新武装）；单纯在线但端口全关（休眠）不重新武装；连续离线 ≥30 秒仍直接判定重启。日志新增「检测到 PS5 掉线重连后越狱端口全关约10秒，判定已重启未越狱」。
- 继承 v1.2.7：内置更新阻断 15 域名（含 ps5.update.playstation.net 通配）、UCI `block_updates` 默认1、LuCI 开关、prerm 清理；v1.2.6 来源过滤、防升级杀 daemon（/var/run 副本 + conffiles + postinst）、python3-codecs；v1.2.4 提速与 `PUSH_BAD_ELF`/原始 pldmgr/RSTRIP:=true。
- 附件：luci-app-ps5blu_1.2.8-r1_all.ipk、PS5_BluPoint_v1.2.8_win_x64.exe、00_all_in_one.png v1.2.8。

## v1.2.7 — 插件内置更新检查阻断（15 域名 · 补上 ps5.update.playstation.net 通配）

- **新增内置更新阻断脚本** `/usr/libexec/ps5blu/ps5blu-updateblock.sh`：通过 dnsmasq `address=/domain/#` 把 15 个索尼更新域名解析为 NULL（0.0.0.0 / ::），不影响登录/桌面 UI。
  - 关键补漏：`ps5.update.playstation.net`（dnsmasq 通配覆盖 `fsa01/fjp01/djp01/fus01…` 所有区域 `*.ps5.update.playstation.net` 更新检查/固件节点；此前只有 update.playstation.net 等 7 条，群友主机因此弹出“发现可使用的新版本系统软件”更新提示）。
  - 其他：`update.playstation.net / update2 / update3 / update4 / update.net.playstation.net / al02.cdn.update.playstation.net / gst.prod.dl.playstation.net / gs2.ww.prod.dl.playstation.net / gs2.prod.dl.playstation.net / sgst.prod.dl.playstation.net / oss.dl.playstation.net / gs.ww.np.dl.playstation.net / b0.ww.np.dl.playstation.net / psn-rsc.prod.dl.playstation.net`。
- **UCI `ps5blu.main.block_updates` 默认 `1`**；`start_service` 自动 apply/remove；旧配置缺省按开启；Makefile `prerm` 卸载自动清理 UCI 规则；LuCI 增加中文开关「阻断 PS5 系统/游戏更新检查（DNS 黑洞）」并说明需 PS5 DNS 指向路由器、开启时商店/游戏下载也会受影响。
- 路由器实测：`15/15 domains active`；`nslookup fsa01.ps5.update.playstation.net` → `0.0.0.0` / `::`；`www.playstation.com` 正常解析。
- 继承 v1.2.6：exploit 动态 PS5 来源过滤（邻居 MAC→EUI-64 LL，拒绝 iPad 等其它设备抢包）；daemon 运行 `/var/run` 副本防升级退出；conffiles + postinst 升级自动重启；端口探测重武装；`python3-codecs` 依赖；`PUSH_BAD_ELF` 防呆；RSTRIP:=true + 原始 pldmgr 2,845,144 B；上游 91ab2ca；13.60 实测 Exploit 14.6s、成功后约 1 秒送达；RA1/poll0.1/timeout45。
- 附件：luci-app-ps5blu_1.2.7-r1_all.ipk、PS5_BluPoint_v1.2.7_win_x64.exe、00_all_in_one.png v1.2.7。

## v1.2.6 — 来源过滤（多设备 LAN 不抢包）· 升级 ipk 不再弄死 daemon

- **exploit.py 动态过滤 PS5 来源**：从 IPv4 邻居表读 PS5 MAC（Linux/iStoreOS `ip neigh show 10.77.0.2`，Windows `arp -a`）→ 算 EUI-64 链路本地（如 c0:15:1b:30:7d:ad → fe80::c215:1bff:fe30:7dad）→ ASLR 阶段 Solicit/Request、GOT 阶段 Solicit/带 GOT 的 Request 共 4 处只接受 PS5 来源，其他设备（iPad/Mac 等）的 Solicit 打印 Ignore 丢弃；取不到 MAC 时警告并回退旧行为。修复局域网其它设备 RA 触发的 DHCPv6 抢包/拖慢（群友实测被 iPad 抢走阶段二导致 GOT leak failed / 首轮 37s）。
- **升级 ipk 不再弄死正在待命的 daemon**：
  · 新增 `/usr/libexec/ps5blu/ps5blu-run.sh`：把 daemon 脚本拷到 `/var/run/ps5blu-daemon.run.sh` 再 exec（opkg 覆盖原文件不影响正在运行的 ash 副本）；init 改为启动 runner。
  · Makefile 增加 `conffiles: /etc/config/ps5blu`（升级保留 enabled/固件/目标 IP 等设置，不再重置成 0）。
  · Makefile 增加 `postinst`：升级后若 `enabled=1` 自动清 fused/done/pushfail/log 与残留 lock 并重启服务加载新代码；原来禁用则不动。
  · chmod runner。
- 继承 v1.2.5：daemon 待命端口探测重武装（9021/8084/9020 全关约10s→重新武装，快速重启<30s 也生效）；`python3-codecs` 依赖；上游 91ab2ca；13.60 实测 Exploit 14.5–14.6s、成功后约1秒送达 pldmgr；RSTRIP:=true + 原始 pldmgr 2,845,144 B；PUSH_BAD_ELF 防呆；RA1/poll0.1/timeout45；KASLR poll 0.2s 稳定版。
- 附件：luci-app-ps5blu_1.2.6-r1_all.ipk（含 runner/postinst/conffiles、来源过滤 exploit）、PS5_BluPoint_v1.2.6_win_x64.exe（内置 Python+scapy+最新 exploit）、00_all_in_one.png v1.2.6。

## v1.2.5 — 采纳群友端口探测重武装补丁 · iStoreOS 依赖补全

- **daemon 自动重新武装改进**（来自群友 iStoreOS 实测反馈）：PS5 快速重启掉线 <30 秒时，仅靠离线计时不会触发；新增待命循环端口探测——PS5 能 ping 通但 `9021`(elfldr) / `8084`(pldmgr) / `9020`(ROP) 连续 5 次（约 10 秒）全关 → 判定「已重启未越狱」→ 自动清 done 重新武装；原「连续离线约 30 秒」条件保留作兜底。休眠时 9021 仍在，不会误触发。
- **Makefile DEPENDS 增加 `python3-codecs`**：iStoreOS 等系统的 python3-light 默认缺 `unicodedata`，发 RA 时会报 `unknown encoding: idna`；装 ipk 时自动带上。
- 其余继承 v1.2.4：上游 `91ab2ca`（4.03–6.50 relapse、TCP pivot 重构、57 固件、3.21 KERNEL offsets）、13.60 实测 **Exploit 14.6s**、成功后约 **1 秒**送达原始 pldmgr（2,845,144 B，RSTRIP:=true）、`PUSH_BAD_ELF` 防呆（拒绝被 strip 成 2,843,900 B 的坏 ELF）、RA 1s / wait_msg 0.1s、push 自适应重试 ×35。
- 群友实测：打上端口探测补丁后 13.60 下一轮 `Exploit time: 14.5s`、PUSH_OK attempt=3；iStoreOS 补 `python3-codecs` 后正常。
- 附件：luci-app-ps5blu_1.2.5-r1_all.ipk、PS5_BluPoint_v1.2.5_win_x64.exe、00_all_in_one.png（v1.2.5）。

## v1.2.4 — 13.60 实操调优稳定版（Exploit 14.6s / 成功后约 1s 送达 pldmgr）

- 13.60 实测：`Exploit time: 14.6s`（v1.2.2 为 16.5–16.8s；v1.2.3 首轮 15.1–15.2s）；越狱成功到 pldmgr 送达约 1 秒（原 2–3s）。
- 保留并验证：RA interval 1s；`wait_msg` 轮询 0.1s；`_recv_exact` 45s；pldmgr 原始未 strip 2,845,144 B；RSTRIP:=true。
- 推送自适应重试：0.2/0.4/0.6/…/1.0s ×35（本次 PUSH_OK attempt=3，约 1s 送达）。
- daemon 常驻 + 自动重新武装：成功后等 PS5 离线≥30 秒才判定重启（避免休眠 9 秒掉线误触发）；重新上线自动下一轮。
- 失败尝试：KASLR poll 0.05s 被回退（过早 ping 误判 DEAD）；旧 ipk 的 pldmgr 被 RSTRIP strip 成 2,843,900 B 导致 elfldr BrokenPipe/9021 关闭——这两点已修/避开。
- 更新域名 DNS 黑洞（dnsmasq `#`）：gs2/gst/update*，不影响登录 UI。
- 附件：重新构建的 ipk（1.2.4-r1，pldmgr 2,845,144 B）、Windows exe v1.2.4（上游 91ab2ca + 内置 Python+scapy）、海报 v1.2.4。

## v1.2.3 — 同步上游 `91ab2ca` + 低风险提速（RA 1s / poll 0.1s）

### 上游同步（4b69503 → 91ab2ca）
- `e52c85b` Add 4.03-6.50 relapse support and refactor TCP pivot for all firmwares
- `a6909e8` Fix proc_aio_info: 4.xx-5.xx use 0xC00, not 0xC28
- `247fce8` / `d67ef86` 固件表更新（pre-4.03 漏洞确认，14.10–14.23 范围修正）
- `f3b4f95` 完整固件覆盖 57 个版本（2.00–14.00）；`7b6e053` 新增 3.21 KERNEL offsets（56/56 full jailbreak）；`91ab2ca` credits
- 仍包含 13.60 实机验证过的 ShellCore 恢复等修复

### 本分支
- 提速（低风险）：daemon `--ra-interval` 5→1 秒（更快催 PS5 发下一次 Solicist）；`poc.py wait_msg` 轮询切片 1.0→0.1 秒（更快响应报文）；_recv_exact 45s 保留不动。
- 插件健壮性（在 v1.2.2 之后热更并纳入仓库）：daemon 成功后常驻、通过 ping 检测 PS5 离线/重启后自动重新武装（下一次开机无需再手动重启服务）；退出保留 10.77.0.1/24；推送重试 25 次×2 秒；init restart 清 fused/done/pushfail/log 并清残留 lock；LuCI「启动服务」也走 restart。
- 更新防护：移除过宽的 raw reject；改用 dnsmasq 对索尼更新 CDN 域名做 NULL 黑洞（gs2.ww/gs2/gst.prod.dl.playstation.net、update*.playstation.net），不影响登录/桌面 UI，仅阻断系统/游戏更新解析。

## v1.2.2 — 同步上游 `4b69503`（GOT 项修正 + ShellCore 段恢复）

### 上游同步
- **`4b69503` Merge PR #5 / `a41a3f7` Restore ShellCore segment metadata after Relapse**：Relapse 后调用新增 `external/post_return_repair.bin`（由 `post_return_repair.c/.ld` 编译）恢复 SceShellCore 的段元数据，应改善越狱后 UI/系统稳定性。
- **`cb003f1` Fix wrong GOT entries for memset/_close on 16 firmwares + add GOT NID check**：修正 16 个固件的 memset/_close GOT 项，并给 `tools/verify.py` 增加 GOT NID 校验。
- **`1cda124` Revert 11.40/11.60 OID offsets to PLK values**：还原之前错误的 -8 OID 修正。
- 仍包含 `11927c5` 的固件无关 relapse 链（去掉全部硬编码 13.20 偏移，硬件确认 7.61 / 13.20 / 13.60）。

### 本分支
- OpenWrt 插件重新构建为 **1.2.2-r1**（内置 pldmgr v0.6.6、安全 daemon、自动推送/自动加载）。
- Windows 一键 exe 重建为 **PS5_BluPoint_v1.2.2_win_x64.exe**（仍内置 Python+scapy、只需一次 Npcap 驱动、在 exe 内运行 exploit）。
- 海报重新生成（v1.2.2，一图看懂）；README 移除过时的 4 张分图，仅保留合并海报；「一句话」改为准确表述（以前手动点 Y2JB/小地球，现在全自动）。
- 发行版命名不再使用“小白版/小白海报”字样（统一为“一图看懂/支持系统版本”）。

## v1.2.1 — Windows 工具依赖集成 + 小白海报修订

- **Windows exe 依赖集成**：用 PyInstaller `--collect-all scapy` 把 **Python 运行时 + scapy** 全部打进单文件 `PS5_BluPoint_v1.2.1_win_x64.exe`（25,150,537 B）；不再需要安装 Python / pip / scapy，只剩系统驱动 **Npcap** 需要装一次（exe 启动时自动检测，缺失会弹窗引导去 npcap.com 下载，安装时勾选 WinPcap API 兼容）。
- **修复 exe 不能真正运行的问题**：旧 exe 在冻结后仍用 `sys.executable` 启动 `exploit.py`，会重新启动 GUI 而不是跑漏洞脚本；v1.2.1 改为在 exe 进程内用 `runpy` 直接运行打包好的 exploit（日志重定向回中文界面）。
- 海报重做（小白版）：开头用「以前要手动点 Y2JB / 小地球」对比「现在开机自动越狱 + 自动开插件」；去掉十六进制日志堆砌与术语；**标注支持的系统版本**（PS5 4.03–13.60，8.00–13.60 完整越狱，13.60 已实测，14.42+ 已修补不支持）；Windows 卡片改为「已内置 Python + scapy，只需再装一次 Npcap 驱动」。
- README 更新为 v1.2.1，加入「一句话（小白版）」。

## v1.2.0 — 同步上游 `11927c5`（固件无关 relapse 链）· 迁回上游 fork `zh-cn` 分支

### 上游同步
- **`11927c5` Remove all hardcoded 13.20 offsets from relapse chain — firmware-agnostic**
  - BUF/CHAIN_A/CHAIN_B 改由 `rop.N_BUF_RECV` 推导；硬编码 gadget 全部换成动态查找（`LC_LOAD_RDI`、`r.set_r8()`、`clean_syscall`、`kernel_dlsym`、7.xx `LC pop_rbx_r14` 等）；
  - `post_esc.bin` 运行时按固件 patch `plt_memcpy/session_head`；`proc_aio_info` 按固件（7–9 `0xC38` / 10–11 `0xC40` / 12+ `0xC48`）；NST 栈对齐；失败路径统一 `halt=True`；运行时动态 `rop.N_*`；
  - 上游注明硬件确认：7.61（GurPeet）、13.20（cml）、**13.60（Dr.YenYen）**；replay_chain 42/42。
- `da76f3b`：11.40/11.60 relapse OID 偏移 +8 修正；replay_chain 支持 relocate_workarea。
- `b1366cc` + PR #4：Relapse 工作区 `mmap` 到 libSceNet pool 之外，所有固件启用。
- 之前已合入：`d0b5b65` Ghidra+NID 全固件函数偏移重校、`3583807` PLT 偏移重校、`d6312e8` socketex R8 修复、`9f23fc6` 11.40 OID、`7df...` 14.00 offsets 等。

### 本分支（lzq960605 fork，`zh-cn` 分支）
- 仓库改为 **直接 fork 自 Gl0ttis/ps5-blu-point**，在 `zh-cn` 分支上维护中文版；保留上游 `main` 原样便于对比/PR。
- OpenWrt 插件版本升至 **1.2.0**，GitHub Actions 在 push `main`/`zh-cn` 时自动用 ImmortalWrt 24.10.7 SDK 构建 ipk。
- 保留既有改动：OpenWrt 中文 LuCI 插件、安全 daemon（单实例锁/冷却 300s/连续 2 次失败熔断/`RELAPSE: DONE` 判定/成功后退出）、自动推送 `pldmgr_v0.6.6.elf`、Windows 一键 GUI/exe、中文文档。
- 保留对上游的两处小补丁：`poc.py derive_N` 自动 IP 模式 N 向下取整；`chains/relapse.py _recv_exact` 超时 10s→45s。
- 文档：重写 `README.zh-CN.md`（上游同步说明、我们的改动、13.60 实机记录、安装、autoload 修复、已知限制），新增本 CHANGELOG；上游 `README.md` 顶部加中文入口。

## v1.1.0 — 13.60 实机稳定版（已发布在 lzq960605/ps5-blu-point-zh）
- 合并上游 `b1366cc`/`da76f3b`：Relapse 工作区迁出 pool、Ghidra/NID 偏移重校、socketex R8 修复。
- PS5 13.60 实测：16.5 秒 `RELAPSE: DONE`、Echo OK、kexp rv=0、elfldr 9021；主机不再必崩。
- ipk **内置 pldmgr_v0.6.6.elf**，越狱成功自动推送 9021；修复 `/data/pldmgr/autoload.txt`（kstuff-ng 第一、去掉 nanodns/重复 elfldr）→ pldmgr v0.6.6 自动加载插件成功。
- 发布 Windows x64 单文件 exe `PS5_BluPoint_v1.1.0_win_x64.exe`（PyInstaller，内置最新 exploit 代码）。
- ipk sha256 `71df2d01…44558`；exe sha256 `6a907b8f…a35e`。

## v1.0.0 — 初版（lzq960605/ps5-blu-point-zh）
- 初版汉化 + OpenWrt LuCI 插件（luci-app-ps5blu 1.0.0）+ Windows tkinter 工具；
- 之后陆续加入：单实例锁/冷却/熔断、`RELAPSE DONE` 判定、自动推 pldmgr v0.5.2→v0.6.6、regenerate ipk Actions。
