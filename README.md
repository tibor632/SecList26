# BỘ ÔN THI KẾT THÚC MÔN KHAI THÁC KIỂM THỬ (KALI LINUX) - 2026

Thư mục gốc: `/home/kali/OnThi_2026`

> Lưu ý: thư mục share `/mnt/hgfs/Share/Lab` có antivirus của máy host quét và xóa file binary/PoC.
> Toàn bộ tài liệu + PoC + tool đã được lưu cục bộ trên Kali tại đây.
>
> **Nếu chỉ đọc 1 file: đọc `docs/00_MASTER_STEP_BY_STEP.md` (lộ trình tuần tự Bước 0 -> Bước 12).**
> Các file 01-19 là tài liệu tham chiếu chuyên sâu theo chủ đề.

## Cấu trúc

| File | Nội dung |
|---|---|
| **`docs/00_MASTER_STEP_BY_STEP.md`** | **LỘ TRÌNH CHÍNH: làm tuần tự Bước 0 -> Bước 12, đầy đủ lệnh + dấu hiệu + quyết định** |
| `docs/00_CHIEN-LUOC-VA-BAO-CAO.md` | Kịch bản đề, 12 flag, phân bổ thời gian, mẫu báo cáo |
| `docs/01_RECON_TONG-HOP.md` | Chuỗi lệnh nmap, enum HTTP/SMB/FTP/NFS/SNMP/Redis/DB/LDAP |
| `docs/02_PIVOT_2-LOP.md` | Ligolo-ng, Chisel, SSH tunnel, socat, proxychains, 2 lớp pivot |
| `docs/03_LINUX_PRIVESC.md` | Enum, GTFOBins, SUID/cap/cron, kernel LPE 2024-2026, credential hunt |
| `docs/04_WINDOWS_PRIVESC.md` | Service, DLL hijacking, token privilege, CVE Windows 2025-2026 |
| `docs/05_AD_ATTACKS.md` | AD enum, Kerberos, ADCS, ESC8/ESC1, BadSuccessor, Certighost, RBCD, DCSync |
| `docs/06_WEB_CVE_2024-2026.md` | Web CVE 2024-2026 + PoC + các chuỗi lab thường gặp |
| `docs/07_BRUTEFORCE_CRACKING.md` | Hydra, nxc spray, hashcat/john, wordlist, timebox |
| `docs/08_LAB_THAM-KHAO.md` | Lab/writeup mới tương ứng + đối chiếu bài cũ đã làm |
| `docs/09_CHECKLIST_NGAY-THI.md` | Checklist từng bước, one-liner copy-paste, lỗi thường gặp |
| `docs/10_PAYLOADS_VA_BYPASS.md` | Webshell, reverse shell, SSTI, XXE, JWT, SQLi, upload bypass... |
| `docs/11_QUICK_REFERENCE.md` | 1 trang tóm tắt lệnh nhanh |
| `docs/12_PLAYBOOK_TUNG-BUOC.md` | **Playbook từng bước từ 0 -> 12 flag, kèm dấu hiệu và quyết định** |
| `docs/13_DAU-HIEU_NHAN-DIEN-CVE.md` | **Bảng dấu hiệu -> CVE -> lệnh xác nhận -> khai thác (web/Linux/Windows/AD)** |
| `docs/14_TUNNEL_SSH_VA_AD.md` | **SSH tunnel (-L/-R/-D/-J), sshuttle, Chisel, Ligolo, socat; kết nối Linux -> AD** |
| `docs/15_TOOLS_REFERENCE.md` | **Toàn bộ lệnh tool: nmap, nxc, impacket, certipy, hydra, hashcat, msfvenom...** |
| `docs/16_CHISEL_VA_SSH_DYNAMIC.md` | **Cài đặt & dùng Chisel, SSH -D/-L/-R/-J, SOCKS, reverse shell qua pivot** |
| `docs/17_POC_TUNING_VA_CHAY_OFFLINE.md` | **Chạy PoC offline: chuyển file, sửa tham số, compile, prebuilt, lỗi thường gặp** |
| `docs/18_POC_2026_MO_RONG.md` | **Danh sách CVE 2026 mở rộng + kho PoC offline + ưu tiên cho đề** |
| `docs/19_MSFVENOM_PAYLOADS.md` | **Build payload msfvenom: exe/dll/msi/war/elf/php/aspx/ps1... + handler** |
| `docs/ALL_IN_ONE.md` | Toàn bộ tài liệu gộp lại để Ctrl+F nhanh |
| `Mau_Bao_Cao_Thi_2026.docx` | Mẫu báo cáo Word điền sẵn khung (6 mục tiêu, bảng flag) |
| `PoC/` | Các repo PoC đã clone sẵn |
| `tools/` | Ligolo-ng, Chisel, linpeas/winpeas, Potato, mimikatz, SharpHound, ysoserial... |
| `wordlists/` | rockyou.txt, top1k.txt, top10k.txt, seclists (raft, quickhits...) |
| `env.sh` | Thêm `tools/bin`, `adb`, `ligolo`, `chisel` vào PATH |
| `check_env.sh` | Script kiểm tra nhanh tool/wordlist/PoC trước khi thi |
| `vars.example.sh` | Mẫu biến IP/domain/user/pass cho range thực tế |
| `scripts/scan_range.sh` | Scan nhanh toàn subnet (host + full TCP + service) |
| `scripts/serve.sh` | HTTP server offline để target tải PoC/tool |
| `scripts/gen_payloads.sh` | Sinh nhanh bộ payload msfvenom |
| `scripts/find_poc.sh` | Tìm nhanh PoC/tài liệu theo CVE/sản phẩm |

## Dùng nhanh trong phòng thi

```bash
cd /home/kali/OnThi_2026
source ./env.sh          # thêm sshpass, sshuttle, adb, ligolo, chisel vào PATH
./check_env.sh           # kiểm tra tool, wordlist, PoC
ls docs
# MỞ FILE NÀY TRƯỚC TIÊN:
less docs/00_MASTER_STEP_BY_STEP.md
# Khi cần tra sâu:
less docs/13_DAU-HIEU_NHAN-DIEN-CVE.md
less docs/17_POC_TUNING_VA_CHAY_OFFLINE.md
less docs/18_POC_2026_MO_RONG.md
less docs/19_MSFVENOM_PAYLOADS.md
```

Kiểm tra tool:

```bash
ls -lh tools/ligolo tools/chisel tools/windows tools/linux tools/web
```

## Quy ước placeholder trong tài liệu

- `<IP>`, `<TARGET>`: IP mục tiêu
- `<USER>`, `<PASS>`, `<HASH>`: credential
- `<DOMAIN>`: ví dụ `corp.local`
- `<DC>`: IP Domain Controller
- `<LHOST>`: IP Kali (hoặc IP tun ligolo / IP pivot nếu đi qua pivot)
- `<LPORT>`: port listener
- `<KALI>`: IP Kali nhìn từ mục tiêu

Luôn thay placeholder trước khi chạy. Ghi lại từng lệnh + kết quả để đưa vào báo cáo.

## Nguyên tắc đề (tóm tắt)

- 6 máy: 4 Linux, 2 Windows (1 AD).
- Không BOF. Có DLL hijacking. Có proxy 2 lớp.
- DMZ -> Nội bộ -> AD.
- 12 flag (mỗi máy 2 flag: user + root/SYSTEM, nằm trong thư mục user).
- CVE sau 2023 (chỉ 1-2 CVE 2023), ưu tiên CVE mới/nổi.
- Kernel LPE bằng PoC, không cần restart máy.
- Linux có gcc; Windows dùng `x86_64-w64-mingw32-gcc`.
- Không enum vhost, không enum subdomain.
- Bruteforce tối đa ~5 phút (máy yếu ~10 phút).
- Được tra cứu Internet, KHÔNG dùng AI.
