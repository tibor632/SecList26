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
