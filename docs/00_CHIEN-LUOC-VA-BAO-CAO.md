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
