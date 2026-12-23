# Các file lớn / bị GitHub chặn và bản thay thế

Một số file gốc không thể đưa trực tiếp lên GitHub (vượt 100MB hoặc bị GitHub Push Protection báo nhầm secret). Repo đã bổ sung **bản nén** để vẫn có dữ liệu:

| File gốc | Lý do | Bản thay thế trong repo |
|---|---|---|
| `wordlists/rockyou.txt` | 139MB, vượt giới hạn file GitHub | `wordlists/rockyou.txt.gz` (51MB) |
| `tools/windows/winpeas.exe` | GitHub Push Protection báo nhầm chuỗi giống secret | `tools/windows/winpeas.exe.gz` (6.9MB) |
| `PoC/v12-security-pocs/qemu/qemu-system-x86_64` | File QEMU ~62MB | `PoC/v12-security-pocs/qemu/qemu-system-x86_64.gz` (18MB) |
| `PoC/pocs/qemu/qemu-system-x86_64` | Bản trùng của file QEMU trên | Dùng bản `.gz` ở `v12-security-pocs/qemu/` |

## Cách dùng lại

```bash
# rockyou
gunzip -k wordlists/rockyou.txt.gz

# winpeas
gunzip -k tools/windows/winpeas.exe.gz

# qemu
gunzip -k PoC/v12-security-pocs/qemu/qemu-system-x86_64.gz
```

Các file gốc vẫn còn đầy đủ trên Kali tại `/home/kali/OnThi_2026`.
