# 18. POC 2026 MỞ RỘNG - KHO OFFLINE & DANH SÁCH CVE

> Tập trung 2026. Đã tải sẵn nhiều bộ PoC offline:
> - `PoC/cve_exps/` - 30+ PoC 2026 (Tomcat, GitLab, TeamCity, WordPress, ColdFusion, FUXA, Marimo, MCPJam, Rails, Metabase, Langflow, FreePBX...).
> - `PoC/linux-lpe-2026/` - CopyFail, DirtyFrag, Fragnesia, DirtyClone, pedit COW, ptrace.
> - `PoC/CVE-2026-PoCs/2026/` - 73 thư mục CVE 2026 (nhiều scanner/PoC cộng đồng; kiểm tra trước khi dùng).
> - `PoC/v12-security-pocs/fragnesia/` - Fragnesia C source.
> - `PoC/copy-fail-c/` - CopyFail C (static binary).
> - Các repo lẻ: PHP2Shell, NemesIIS, GitLab 85706, React2Shell, TeamCity, CrushFTP, SAP, ServiceNow, Certighost, BadSuccessor, LDAP Switcheroo, NTLM Reflection, RoguePlanet, TrustedHive, Dark Elevator, TrustedDpx...

## 1. Cách dùng nhanh các bộ offline

### 1.1 `PoC/cve_exps/` (khuyến nghị cho web 2026)

```bash
cd /home/kali/OnThi_2026/PoC/cve_exps/<dir>
python3 exp.py check http://<TARGET>
python3 exp.py exploit http://<TARGET> --cmd 'id; whoami'
# một số script có tham số riêng: xem README trong thư mục
```

Danh sách nổi bật:

| CVE | Thư mục | Cách chạy nhanh |
|---|---|---|
| CVE-2026-34486 Tomcat Tribes | `tomcat-cve-2026-34486/` | `python3 exp.py check <host> 4000`; cần payload CC6 (xem README) |
| CVE-2026-63077 TeamCity agent polling | `teamcity-cve-2026-63077/` | `python3 exp.py exploit http://<IP>:8111 --cmd 'id' --webroot-relative ../webapps/ROOT` |
| CVE-2026-14282 GoDAM WP upload | `godam-wp-cve-2026-14282/` | `python3 exp.py -u 'http://<IP>/?page_id=7' --cmd 'id'` |
| CVE-2026-16098 ProSolution WP | `prosolution-wp-cve-2026-16098/` | `python3 exp.py check --url http://<IP>:3401`; `exploit --url ... --nonce ... --cmd 'id'` |
| CVE-2026-15748 Forminator WP | `forminator-wp-cve-2026-15748/` | `python3 exp.py https://<IP>/page --mode exploit --cmd 'id'` |
| CVE-2026-63030/60137 WP2Shell | `wp2shell-cve-2026-63030-60137/` | xem README (public tools) |
| CVE-2026-64638 WordPress XSS2Shell | `wordpress-cve-2026-64638/` | `python3 exp.py check http://<IP>:8080`; `exploit --target ...`; `shell ... --app-password ...` |
| CVE-2026-48282 ColdFusion RDS | `coldfusion-cve-2026-48282/` | `python3 exp.py --url http://<IP>:8500 --cmd 'id;whoami'` |
| CVE-2026-25938 FUXA | `fuxa-cve-2026-25938/` | `python3 exp.py check http://<IP>:1881`; `exploit ... --cmd 'id'` |
| CVE-2026-39987 Marimo | `marimo-cve-2026-39987/` | `python3 exp.py exploit http://<IP>:2718 'id'` |
| CVE-2026-23744 MCPJam | `mcpjam-cve-2026-23744/` | `python3 exp.py http://<IP>:6274 exploit --cmd 'id'` |
| CVE-2026-66066 Rails Active Storage | `rails-cve-2026-66066/` | `python3 kr2s.py check http://<IP>:3000`; `read ... /etc/passwd` |
| CVE-2026-72898 Metabase SQLi | `metabase-cve-2026-72898/` | `python3 exp.py check http://<IP>:3001`; `exploit ...` |
| CVE-2026-9198 Langflow | `langflow-cve-2026-9198/` | `python3 exp.py exploit http://<IP>:7860` |
| CVE-2026-42271/48710 LiteLLM | `litellm-cve-2026-42271/` | xem README |
| CVE-2026-73665 FreePBX UCP | `freepbx-ucp-cve-2026-73665/` | `node l1_runner.js` (xem README) |
| CVE-2026-52608 Reportico | `reportico-cve-2026-52608/` | xem README |
| CVE-2026-19478 GitLab GraphQL | `gitlab-cve-2026-19478/` | `python3 check.py https://<IP>` (safe probe) |
| GeoServer 0day | `geoserver-jsonarraycontains-0day/` | xem README |
| CVE-2026-67195 Perspective | `perspective-cve-2026-67195/` | xem README |
| CVE-2026-69098 kotaemon | `kotaemon-cve-2026-69098/` | xem README |
| CVE-2026-69263 Flowise | `flowise-cve-2026-69263/` | xem README |
| CVE-2026-72776 AgenticSeek | `agenticseek-cve-2026-72776/` | xem README |
| CVE-2026-73034 DB-GPT | `dbgpt-cve-2026-73034/` | xem README |
| CVE-2026-73222 Claude Code Studio | `claude-code-studio-cve-2026-73222/` | xem README |
| CVE-2026-73519 WolfStack | `wolfstack-cve-2026-73519/` | xem README |
| CVE-2026-73678 MindsDB | `mindsdb-cve-2026-73678/` | xem README |
| CVE-2026-73843 OpenChoreo | `openchoreo-cve-2026-73843/` | `node exec_client.js` |
| CVE-2026-46339 9router | `9router-cve-2026-46339/` | xem README |
| CVE-2026-49819 UpSnap | `upsnap-cve-2026-49819/` | xem README |
| CVE-2026-9586 Switchvox | `switchvox-cve-2026-9586/` | xem README |
| CVE-2026-8452 Citrix NetScaler | `citrix-netscaler-cve-2026-8452/` | xem README (record) |
| CVE-2026-8037 Kemp LoadMaster | `kemp-cve-2026-8037/` | xem README |
| CVE-2026-20349 Cisco ASA/FTD | `cisco-cve-2026-20349/` | xem README (mock) |
| CVE-2026-71398 Adobe Campaign | `adobe-cve-2026-71398/` | xem README (framework) |
| CVE-2024-45519 Zimbra | `zimbra-postjournal-cve-2024-45519/` | xem README |

### 1.2 `PoC/linux-lpe-2026/` (Linux 2026)

| CVE | Thư mục | Lệnh |
|---|---|---|
| CVE-2026-31431 CopyFail | `pocs/CVE-2026-31431-copy-fail/` | `python3 copy_fail_exp.py` |
| CVE-2026-43284/43500 DirtyFrag | `pocs/CVE-2026-43284-43500-dirty-frag/` | `gcc -O0 -Wall -o exp exp.c -lutil && ./exp` |
| CVE-2026-46300 Fragnesia | `pocs/CVE-2026-46300-fragnesia/` | `python3 CVE-2026-46300.py` hoặc C |
| CVE-2026-43503 DirtyClone | `pocs/CVE-2026-43503-dirty-clone/` | `gcc -O2 -o dc CVE-2026-43503.c && ./dc` |
| CVE-2026-46331 pedit COW | `pocs/CVE-2026-46331-pedit-cow/` | `make; ./packet_edit_meme` (Ubuntu: `--ubuntu`) |
| CVE-2026-46333 ptrace | `pocs/CVE-2026-46333-ptrace/` | `gcc -O2 -o pt CVE-2026-46333.c && ./pt` |
| CVE-2026-64600 RefluXFS | (không có public exploit) | cần patch/reboot; không dùng PoC |
| CVE-2026-53264 net/sched | (public writeup) | tìm repo STAR Labs |
| CVE-2026-46215 DRM GEM | (public) | tìm PoC |
| CVE-2026-23111 nftables UAF | (public) | tìm PoC |
| CVE-2026-43456 bonding | (public) | tìm PoC |
| OVSwrap CVE-2026-64531 | (public) | tìm PoC |
| PinTheft / Januscape / Bad Epoll | (public) | tìm PoC |

### 1.3 `PoC/CVE-2026-PoCs/2026/` (73 CVE)

```bash
ls /home/kali/OnThi_2026/PoC/CVE-2026-PoCs/2026 | grep -i -E 'tomcat|gitlab|teamcity|wordpress|coldfusion|exchange|sharepoint|vcenter|forti|cisco|nginx|java|php|iis'
ls /home/kali/OnThi_2026/PoC/CVE-2026-PoCs/2026/CVE-2026-34486
```

Nhiều thư mục chỉ chứa scanner/PoC cộng đồng; đọc `README.md` trong từng thư mục trước khi chạy. Một số CVE nổi bật có trong bộ này:
- CVE-2026-34486 Tomcat Tribes
- CVE-2026-33824 Windows IKEEXT
- CVE-2026-46300 Fragnesia
- CVE-2026-31431 CopyFail
- CVE-2026-35616 FortiClient EMS
- CVE-2026-21643 FortiClient EMS SQLi
- CVE-2026-3854 GitHub Enterprise Server RCE
- CVE-2026-26980 Ghost CMS
- CVE-2026-27470 ZoneMinder SQLi
- CVE-2026-45659 SharePoint deserialization
- CVE-2026-0257 PAN-OS GlobalProtect
- CVE-2026-20182 Cisco SD-WAN auth bypass
- CVE-2026-0300 PAN-OS
- CVE-2026-21509 Office
- CVE-2026-24061 telnetd
- CVE-2026-25253 One-click RCE
- CVE-2026-27825 path traversal
- CVE-2026-42208 LiteLLM SQLi
- CVE-2026-41651 PackageKit
- CVE-2026-3888 snap-confine + systemd-tmpfiles
- CVE-2026-45585 YellowKey WinRE
- CVE-2026-42945 NGINX
- CVE-2026-0770 Langflow
- CVE-2026-1512 WordPress
- CVE-2026-22200 osTicket
- CVE-2026-22557 SQLi
- CVE-2026-22812 AI Agent
- CVE-2026-23980 Apache Superset
- CVE-2026-24688 pypdf
- CVE-2026-25769
- CVE-2026-26118 MCP
- CVE-2026-27172 camel-consul
- CVE-2026-29909 MRCMS
- CVE-2026-29923 LPE
- CVE-2026-32013 OpenClaw
- CVE-2026-33032 MCPwn
- CVE-2026-3891
- CVE-2026-40175
- CVE-2026-41091 Defender
- CVE-2026-44578
- CVE-2026-45185
- CVE-2026-48172
- CVE-2026-48710 BadHost
- CVE-2026-5027
- CVE-2026-5118 Divi Form Builder
- CVE-2026-9082 PostgreSQL
- CVE-2026-10520
- CVE-2026-1405
- CVE-2026-1492
- CVE-2026-1731
- CVE-2026-1999
- CVE-2026-20045
- CVE-2026-20131
- CVE-2026-20643
- CVE-2026-20687
- CVE-2026-21858
- CVE-2026-21962
- CVE-2026-22241
- CVE-2026-22738
- CVE-2026-23398
- CVE-2026-27579
- CVE-2026-27607
- CVE-2026-3055
- CVE-2026-31802
- CVE-2026-32809
- CVE-2026-30655
- CVE-2026-0265
- CVE-2026-0897

## 2. Bảng CVE 2026 trọng tâm (theo nhóm)

### 2.1 Web / ứng dụng (ưu tiên cao trong đề)

| CVE | Sản phẩm | Loại | PoC offline / lệnh | Ghi chú |
|---|---|---|---|---|
| CVE-2026-109618/109619 | PHP 5.4-8.5.11 | Unauth RCE | `PoC/php2shell-.../poc_109618.py` | Rất dễ gặp; app PHP bất kỳ |
| CVE-2026-142748 | IIS + ASP.NET | Unauth RCE | `PoC/CVE-2026-142748/poc.py` | NemesIIS |
| CVE-2026-85706 | GitLab 18.7-19.3.1 | Unauth file read | `PoC/CVE-2026-85706/exploit.py` | Cần public project |
| CVE-2026-19478 | GitLab GraphQL | Unauth code injection | `PoC/cve_exps/gitlab-cve-2026-19478/check.py` | Probe an toàn |
| CVE-2026-34486 | Tomcat Tribes | RCE | `PoC/cve_exps/tomcat-cve-2026-34486/` | Port 4000; cần CC6 payload |
| CVE-2026-63077 | TeamCity agent polling | RCE | `PoC/cve_exps/teamcity-cve-2026-63077/` | Deserialization |
| CVE-2026-14282 | GoDAM WP plugin | Upload RCE | `PoC/cve_exps/godam-wp-cve-2026-14282/` | WordPress plugin |
| CVE-2026-16098 | ProSolution WP | Unauth upload RCE | `PoC/cve_exps/prosolution-wp-cve-2026-16098/` | WordPress plugin |
| CVE-2026-15748 | Forminator WP | Unauth upload RCE | `PoC/cve_exps/forminator-wp-cve-2026-15748/` | WordPress plugin |
| CVE-2026-63030/60137 | WordPress 6.9.0-6.9.4 | Pre-auth RCE chain | `PoC/cve_exps/wp2shell-...` | Record/public tools |
| CVE-2026-64638 | WordPress | XSS -> RCE | `PoC/cve_exps/wordpress-cve-2026-64638/` | Cần admin app password |
| CVE-2026-48282 | Adobe ColdFusion | Unauth read/write -> RCE | `PoC/cve_exps/coldfusion-cve-2026-48282/` | RDS |
| CVE-2026-157914 | Lucee | RCE | `PoC/CVE-2026-PoCs/2026/CVE-2026-157914` | Kiểm tra |
| CVE-2026-25938 | FUXA | Unauth root RCE | `PoC/cve_exps/fuxa-cve-2026-25938/` | `/nodered/flows` |
| CVE-2026-39987 | Marimo | Unauth RCE | `PoC/cve_exps/marimo-cve-2026-39987/` | `/terminal/ws` |
| CVE-2026-23744 | MCPJam Inspector | Unauth command injection | `PoC/cve_exps/mcpjam-cve-2026-23744/` | `/api/mcp/connect` |
| CVE-2026-66066 | Rails Active Storage | File read -> RCE | `PoC/cve_exps/rails-cve-2026-66066/` | libvips |
| CVE-2026-72898 | Metabase | SQLi -> RCE | `PoC/cve_exps/metabase-cve-2026-72898/` | Pre-auth SQLi |
| CVE-2026-9198 | Langflow | Unauth RCE | `PoC/cve_exps/langflow-cve-2026-9198/` | |
| CVE-2026-42271/48710 | LiteLLM | Unauth RCE | `PoC/cve_exps/litellm-cve-2026-42271/` | CVSS 10/KEV |
| CVE-2026-73665 | FreePBX UCP | Unauth RCE | `PoC/cve_exps/freepbx-ucp-cve-2026-73665/` | Socket.IO + AMI |
| CVE-2026-52608 | Reportico | Unauth PHP code injection | `PoC/cve_exps/reportico-cve-2026-52608/` | |
| CVE-2026-67195 | Perspective | Unauth eval RCE | `PoC/cve_exps/perspective-cve-2026-67195/` | |
| CVE-2026-69098 | kotaemon | Unauth deserialization RCE | `PoC/cve_exps/kotaemon-cve-2026-69098/` | |
| CVE-2026-69263 | Flowise | Unauth RCE | `PoC/cve_exps/flowise-cve-2026-69263/` | |
| CVE-2026-72776 | AgenticSeek | Unauth RCE | `PoC/cve_exps/agenticseek-cve-2026-72776/` | |
| CVE-2026-73034 | DB-GPT | Path traversal -> file write | `PoC/cve_exps/dbgpt-cve-2026-73034/` | |
| CVE-2026-73222 | Claude Code Studio | Command injection | `PoC/cve_exps/claude-code-studio-cve-2026-73222/` | |
| CVE-2026-73519 | WolfStack | Hardcoded secret -> RCE | `PoC/cve_exps/wolfstack-cve-2026-73519/` | |
| CVE-2026-73678 | MindsDB | BYOK -> RCE | `PoC/cve_exps/mindsdb-cve-2026-73678/` | |
| CVE-2026-73843 | OpenChoreo | Unauth proxy/exec | `PoC/cve_exps/openchoreo-cve-2026-73843/` | Node script |
| CVE-2026-46339 | 9router | Unauth RCE | `PoC/cve_exps/9router-cve-2026-46339/` | |
| CVE-2026-49819 | UpSnap | Unauth superuser -> RCE | `PoC/cve_exps/upsnap-cve-2026-49819/` | |
| CVE-2026-9586 | Switchvox | SQLi -> RCE | `PoC/cve_exps/switchvox-cve-2026-9586/` | |
| CVE-2026-93603 | vm2 < 3.12.1 | Sandbox escape RCE | `PoC/CVE-2026-PoCs/2026/CVE-2026-93603` | Kiểm tra |
| CVE-2026-138442 | ServiceNow AI Platform | Sandbox escape | (theo dõi) | |
| CVE-2026-145693 | Exchange Server SE | XSS zero-day | `PoC/CVE-2026-PoCs/2026/CVE-2026-145693` | Chưa có patch |
| CVE-2026-55192 | Exchange | SSRF/deserialization/RCE | `PoC/CVE-2026-PoCs/2026/CVE-2026-55192` | Kiểm tra |
| CVE-2026-52194 | SharePoint | Deserialization/RCE | `PoC/CVE-2026-PoCs/2026/CVE-2026-52194` | Kiểm tra |
| CVE-2026-105519 | Microsoft IIS | RCE | `PoC/CVE-2026-PoCs/2026/CVE-2026-105519` | OOB Dec 2026 |
| CVE-2026-42945 | NGINX | RCE (public PoC) | `PoC/CVE-2026-PoCs/2026/CVE-2026-42945` | |
| CVE-2026-114938 | Java4Shell | RCE | (theo dõi) | |
| CVE-2026-142383 | FortiWeb | Path traversal | `PoC/CVE-2026-PoCs/2026/CVE-2026-142383` | |
| CVE-2026-147577 | FortiManager/FortiAnalyzer | Auth bypass RCE | (chưa có PoC) | KEV |
| CVE-2026-123890/123903/123910/123911 | VMware vCenter/ESXi | Auth bypass/RCE | `PoC/CVE-2026-PoCs/2026/CVE-2026-123903` | Kiểm tra |
| CVE-2026-59309 | VMware vCenter | Auth bypass | `PoC/CVE-2026-PoCs/2026/CVE-2026-59309` | |
| CVE-2026-0300 | PAN-OS Captive Portal | Buffer overflow | `PoC/CVE-2026-PoCs/2026/CVE-2026-0300` | |
| CVE-2026-0257 | PAN-OS GlobalProtect | Auth bypass/RCE | `PoC/CVE-2026-PoCs/2026/CVE-2026-0257` | |
| CVE-2026-131530 | Cisco Secure Email | Root RCE | `PoC/CVE-2026-PoCs/2026/CVE-2026-131530` | |
| CVE-2026-131524 | Cisco ASA/FTD | Unauth root RCE | `PoC/CVE-2026-PoCs/2026/CVE-2026-131524` | |
| CVE-2026-20182 | Cisco SD-WAN | Auth bypass | `PoC/CVE-2026-PoCs/2026/CVE-2026-20182` | |
| CVE-2026-20349 | Cisco ASA/FTD | SSL VPN DoS | `PoC/cve_exps/cisco-cve-2026-20349/` | Mock |
| CVE-2026-35616 | FortiClient EMS | Unauth RCE | `PoC/CVE-2026-PoCs/2026/CVE-2026-35616` | |
| CVE-2026-21643 | FortiClient EMS | SQLi | `PoC/CVE-2026-PoCs/2026/CVE-2026-21643` | |
| CVE-2026-52841 | FortiOS | Auth bypass/RCE | `PoC/CVE-2026-PoCs/2026/CVE-2026-52841` | |
| CVE-2026-21344 | FortiGate SSL-VPN | Heap overflow | `PoC/CVE-2026-PoCs/2026/CVE-2026-21344` | |
| CVE-2026-21588 | VMware ESXi OpenSLP | UAF | `PoC/CVE-2026-PoCs/2026/CVE-2026-21588` | |
| CVE-2026-63587 | VMware ESXi | Sandbox escape | `PoC/CVE-2026-PoCs/2026/CVE-2026-63587` | |
| CVE-2026-8452 | Citrix NetScaler | SAML heap overflow | `PoC/cve_exps/citrix-netscaler-cve-2026-8452/` | Record |
| CVE-2026-8037 | Kemp LoadMaster | Pre-auth RCE | `PoC/cve_exps/kemp-cve-2026-8037/` | Mock |

### 2.2 Linux kernel LPE 2026

| CVE / tên | Ảnh hưởng | PoC offline | Ghi chú |
|---|---|---|---|
| CVE-2026-31431 CopyFail | kernel 2017 -> 2026-04 | `PoC/copy-fail-CVE-2026-31431/`, `PoC/copy-fail-c/`, `PoC/linux-lpe-2026/...` | Rất ổn định, ưu tiên |
| CVE-2026-43284/43500 DirtyFrag | xfrm-ESP + RxRPC | `PoC/dirtyfrag/`, `PoC/linux-lpe-2026/...` | Cần userns (ESP) |
| CVE-2026-46300 Fragnesia | ESP-in-TCP | `PoC/v12-security-pocs/fragnesia/`, `PoC/CVE-2026-46300/` | Có bản C + Python |
| CVE-2026-43503 DirtyClone | skb clone | `PoC/CVE-2026-43503/` | Cần userns + netns |
| CVE-2026-46331 pedit COW | net/sched act_pedit | `PoC/linux-lpe-2026/pocs/CVE-2026-46331-pedit-cow/` | Ubuntu dùng `--ubuntu` |
| CVE-2026-46333 ptrace | ptrace/pidfd_getfd | `PoC/linux-lpe-2026/pocs/CVE-2026-46333-ptrace/` | Steal SSH key/shadow |
| CVE-2026-64600 RefluXFS | XFS reflink | Không có public exploit | Cần patch/reboot |
| CVE-2026-53264 | net/sched tc_action UAF | Tìm repo STAR Labs | |
| CVE-2026-46215 | DRM GEM UAF | Tìm PoC | |
| CVE-2026-23111 | nftables UAF | Tìm PoC | |
| CVE-2026-43456 | bonding type confusion | Tìm PoC | |
| CVE-2026-64531 OVSwrap | OVS nla_len | Tìm PoC | |
| CVE-2026-98232 USB2Shell | Linux USB | Tìm PoC | |
| PinTheft / Januscape / Bad Epoll | kernel | Tìm PoC | |
| CVE-2024-1086 | kernel 5.14-6.6 | `PoC/CVE-2024-1086/` | Dự phòng |
| CVE-2025-32463 | sudo chroot | `PoC/CVE-2025-32463-sudo-chwoot/` | Dự phòng |

### 2.3 Windows 2026

| CVE / tên | Sản phẩm | PoC offline | Ghi chú |
|---|---|---|---|
| CVE-2026-50656 RoguePlanet | Defender race | `PoC/RoguePlanet/RoguePlanet.exe` | Win10/11, không Server |
| CVE-2026-50343 Dark Elevator | InstallService DLL | `PoC/CVE-2026-50343-InstallService-EoP/` | Win11 25H2 |
| CVE-2026-81963 TrustedHive | CBS COM | `PoC/TrustedHive/bin/` | Win11/Server 2025 |
| CVE-2026-81963 TrustedDpx | CBS + dpx.dll | `PoC/CVE-2026-81963-TrustedDpx/bin/` | Prebuilt mingw |
| CVE-2026-68820 afd.sys | WinSock UAF | `PoC/CVE-2026-PoCs/2026/CVE-2026-68820` | Kiểm tra |
| CVE-2026-85880 ALPC | ALPC heap overflow | `PoC/CVE-2026-PoCs/2026/CVE-2026-85880` | Kiểm tra |
| CVE-2026-21519 DWM | DWM type confusion | `PoC/CVE-2026-PoCs/2026/CVE-2026-21519` | Kiểm tra |
| CVE-2026-33824 IKEEXT | IKEv2 RCE | `PoC/CVE-2026-PoCs/2026/CVE-2026-33824/` | Source C++; cần MSVC |
| CVE-2026-105519 IIS | IIS RCE | `PoC/CVE-2026-PoCs/2026/CVE-2026-105519` | Web |
| CVE-2026-145705 HTTP.sys | Info disclosure | `PoC/CVE-2026-PoCs/2026/CVE-2026-145705` | |
| CVE-2026-56155 ADFS | EoP | `PoC/CVE-2026-PoCs/2026/CVE-2026-56155` | |
| CVE-2026-21510 Windows Shell | Security bypass | `PoC/CVE-2026-PoCs/2026/CVE-2026-21510` | |
| CVE-2026-69328 Windows Storage | Untrusted search path | `PoC/CVE-2026-PoCs/2026/CVE-2026-69328` | |
| CVE-2026-125526 Lock2Win | Windows | `PoC/CVE-2026-PoCs/2026/CVE-2026-125526` | |
| CVE-2026-31099 Microsoft Teams | 1-click RCE | `PoC/CVE-2026-PoCs/2026/CVE-2026-31099` | |
| CVE-2026-45585 YellowKey | WinRE | `PoC/CVE-2026-PoCs/2026/CVE-2026-45585` | |
| CVE-2025-29824 CLFS | CLFS UAF | `PoC/CVE-2025-29824/` | Build MSVC |
| CVE-2025-62215 | Kernel race | `PoC/CVE-2025-62215_Windows_Kernel_PE/` | Build MSVC |
| CVE-2024-30088 | Win32k | (Exploit-Street) | Dự phòng |
| CVE-2023-21768 | afd.sys | (Exploit-Street) | Dự phòng |

### 2.4 Active Directory 2026

| CVE / tên | Sản phẩm | PoC offline | Ghi chú |
|---|---|---|---|
| CVE-2026-54121 Certighost | ADCS | `PoC/CVE-2026-54121/certighost.py` | Cần user domain + ADCS |
| CVE-2026-70229 LDAP Switcheroo | DC LDAP | `PoC/CVE-2026-70229/CVE-2026-70229.py` | Bypass LDAP signing |
| CVE-2025-53779 BadSuccessor | Server 2025 dMSA | `PoC/BadSuccessor-PoC/` | Cần Rubeus + OU right |
| CVE-2025-33073 NTLM Reflection | SMB/NTLM | `PoC/CVE-2025-33073/` | SMB signing off + DNS record |
| CVE-2026-20961 SyncJacking | Entra Connect | Tìm PoC | On-prem AD escalation |
| CVE-2026-56155 ADFS | ADFS EoP | `PoC/CVE-2026-PoCs/2026/CVE-2026-56155` | |
| CVE-2026-133146 PingAM | Ping Identity | Tìm PoC | KEV |
| CVE-2026-54121 | ADCS | `certighost.py` | Đã có |
| ADCS ESC8/ESC1/ESC17 | ADCS | `certipy-ad` | 2025-2026 |

### 2.5 Thiết bị mạng / enterprise (watchlist)

| CVE | Sản phẩm | Loại | Ghi chú |
|---|---|---|---|
| CVE-2026-147577 | FortiManager/FortiAnalyzer | Auth bypass RCE | KEV, chưa PoC |
| CVE-2026-142383 | FortiWeb | Path traversal | PoC |
| CVE-2026-52841 | FortiOS | Auth bypass/RCE | PoC |
| CVE-2026-21344 | FortiGate SSL-VPN | Heap overflow | PoC |
| CVE-2026-35616 | FortiClient EMS | Unauth RCE | PoC |
| CVE-2026-21643 | FortiClient EMS | SQLi | PoC |
| CVE-2026-0300 | PAN-OS Captive Portal | Buffer overflow | PoC |
| CVE-2026-0257 | PAN-OS GlobalProtect | Auth bypass/RCE | PoC |
| CVE-2026-123890/123903/123910/123911 | VMware vCenter/ESXi | Auth bypass/RCE | PoC |
| CVE-2026-59309 | VMware vCenter | Auth bypass | PoC |
| CVE-2026-131530 | Cisco Secure Email | Root RCE | PoC |
| CVE-2026-131524 | Cisco ASA/FTD | Unauth root RCE | PoC |
| CVE-2026-20182 | Cisco SD-WAN | Auth bypass | PoC |
| CVE-2026-20349 | Cisco ASA/FTD | SSL VPN DoS | Mock |
| CVE-2026-49721 | Cisco IOS | Command injection | PoC |
| CVE-2026-22150 | Cisco Identity | Pre-auth command injection | PoC |
| CVE-2026-20262 | Cisco SD-WAN Manager | File creation | PoC |
| CVE-2026-8452 | Citrix NetScaler | SAML heap overflow | PoC |
| CVE-2026-8037 | Kemp LoadMaster | Pre-auth RCE | Mock |
| CVE-2026-155111 | Mitel MiCollab | Insecure default | KEV |
| CVE-2026-146868 | Mitel MiCollab | Upload RCE | KEV |
| CVE-2026-151754 | Barracuda ESG | Command injection | KEV |
| CVE-2026-152079/152070 | Acronis Backup cPanel | LPE | KEV |
| CVE-2026-133146 | PingAM | Privilege escalation | KEV |
| CVE-2026-123903 | vCenter | Auth bypass | KEV |
| CVE-2026-145693 | Exchange | XSS zero-day | KEV |
| CVE-2026-105519 | IIS | RCE | KEV |
| CVE-2026-0300 | PAN-OS | Buffer overflow | KEV |

## 3. CVE 2025/2024 nền tảng phổ biến (dự phòng)

| CVE | Sản phẩm | PoC offline | Ghi chú |
|---|---|---|---|
| CVE-2025-55182 | React Server Components | `PoC/react2shell-poc/` | Next.js/React |
| CVE-2025-29927 | Next.js middleware | header | Bypass auth |
| CVE-2025-24813 | Tomcat | `PoC/CVE-2025-24813/` | Deserialization |
| CVE-2025-49113 | Roundcube | `PoC/CVE-2025-49113/` | Post-auth |
| CVE-2025-32432 | Craft CMS | `PoC/CVE-2025-32432/` | Unauth RCE |
| CVE-2025-31324 | SAP NetWeaver | `PoC/CVE-2025-31324_PoC/` | Unauth upload |
| CVE-2024-4577 | PHP-CGI Windows | `PoC/CVE-2024-4577/` | XAMPP |
| CVE-2024-23897 | Jenkins | `PoC/CVE-2024-23897/` | CLI file read |
| CVE-2024-27198 | TeamCity | `PoC/RCity-CVE-2024-27198/` | Auth bypass |
| CVE-2024-4040 | CrushFTP | `PoC/CrushFTP-CVE-2024-4040-illdeed/` | Auth bypass |
| CVE-2024-4879 | ServiceNow | `PoC/CVE-2024-4879/` | Jelly template |
| CVE-2024-1086 | Linux kernel | `PoC/CVE-2024-1086/` | nf_tables |
| CVE-2025-32463 | sudo | `PoC/CVE-2025-32463-sudo-chwoot/` | chroot |
| CVE-2024-37085 | VMware ESXi | manual | ESX Admins |
| CVE-2024-30088 | Windows kernel | Exploit-Street | |
| CVE-2023-6553 | WordPress Backup Migration | searchsploit/PoC | LFI -> RCE |
| CVE-2023-23752 | Joomla | searchsploit | Info disclosure |
| CVE-2023-4911 | glibc | PoC | Looney Tunables |
| CVE-2023-0386 | overlayfs | PoC | |
| CVE-2023-32233 | nf_tables | PoC | |
| CVE-2021-4034 | PwnKit | PwnKit | Dự phòng |

## 4. CVE 2026 có PoC nhưng chưa tải offline

Tìm nhanh bằng `searchsploit`, `pocindex.io`, `shellcodex.com`, `github.com`:

- CVE-2026-147577 FortiManager (chưa có PoC công khai)
- CVE-2026-145693 Exchange (PoC XSS, chưa patch)
- CVE-2026-105519 IIS (PoC?)
- CVE-2026-0300 PAN-OS
- CVE-2026-131530 Cisco Secure Email
- CVE-2026-131524 Cisco ASA/FTD
- CVE-2026-114938 Java4Shell
- CVE-2026-98232 USB2Shell
- CVE-2026-20961 SyncJacking
- CVE-2026-138442 ServiceNow AI
- CVE-2026-123890/123910/123911 VMware
- CVE-2026-142383 FortiWeb
- CVE-2026-52841 FortiOS
- CVE-2026-55192 Exchange
- CVE-2026-52194 SharePoint
- CVE-2026-59309 vCenter
- CVE-2026-63587 ESXi
- CVE-2026-49721 Cisco IOS
- CVE-2026-22150 Cisco Identity
- CVE-2026-155111/146868 Mitel
- CVE-2026-151754 Barracuda
- CVE-2026-152079/152070 Acronis
- CVE-2026-133146 PingAM

## 5. Ưu tiên cho đề 6 máy (Linux/Windows/AD)

1. **Linux**: CopyFail, DirtyFrag, Fragnesia, DirtyClone, pedit COW, ptrace.
2. **Web Linux**: PHP2Shell, GitLab 85706, Tomcat 34486, WordPress plugin 2026, Craft 32432, Roundcube 49113, Next.js/React2Shell.
3. **Windows web**: NemesIIS, IIS 105519, Exchange 145693, SharePoint 52194.
4. **Windows LPE**: RoguePlanet, Dark Elevator, TrustedHive, TrustedDpx, afd.sys, ALPC, DWM, CLFS.
5. **AD**: Certighost, LDAP Switcheroo, BadSuccessor, NTLM Reflection, ESC8/ESC1/ESC17.
6. **Dự phòng**: CVE-2024-1086, CVE-2025-32463, CVE-2025-55182, CVE-2025-24813, CVE-2024-4577, CVE-2024-23897, CVE-2024-27198, CVE-2024-4040.

## 6. Ghi chú quan trọng

- Nhiều PoC trong `CVE-2026-PoCs` là **scanner/unverified**; đọc code/README trước khi chạy.
- `cve_exps` được kiểm chứng L1/Live nhiều hơn; ưu tiên dùng.
- `linux-lpe-2026` có PoC CopyFail/DirtyFrag/Fragnesia/DirtyClone/pedit/ptrace; dùng bản này cho Linux 2026.
- Luôn chạy `check`/`probe` trước `exploit`.
- Không reboot sau page-cache exploit.
- Xem `17_POC_TUNING_VA_CHAY_OFFLINE.md` để biết sửa tham số và chạy offline.
