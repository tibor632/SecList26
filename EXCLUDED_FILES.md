# Các file không đưa lên GitHub

Repo này là bản snapshot tài liệu/PoC/tool phục vụ ôn thi. Một số file lớn hoặc bị GitHub Push Protection chặn đã được loại khỏi repo:

| File | Lý do | Cách lấy lại trên Kali |
|---|---|---|
| `wordlists/rockyou.txt` | 139MB, vượt giới hạn file GitHub | `gunzip -k /usr/share/wordlists/rockyou.txt.gz` |
| `PoC/**/qemu-system-x86_64` | File QEMU ~62MB, không cần cho đề | Có trong repo gốc `v12-security-pocs` |
| `tools/windows/winpeas.exe` | GitHub Push Protection báo nhầm chuỗi giống secret trong binary | Tải từ PEASS-ng hoặc dùng bản local trên Kali |

Các file còn lại (docs, PoC, tools, wordlists nhỏ, scripts) đều có trong repo.
