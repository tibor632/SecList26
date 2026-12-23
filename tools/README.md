# TOOLS - /home/kali/OnThi_2026/tools

## Ligolo-ng (`tools/ligolo/`)

- `ligolo-proxy` (Linux amd64) - chạy trên Kali
- `agent-linux` - agent cho target Linux
- `agent.exe` - agent cho target Windows

```bash
sudo ip tuntap add user kali mode tun ligolo
sudo ip link set ligolo up
./ligolo-proxy -selfcert -laddr 0.0.0.0:11601
```

## Chisel (`tools/chisel/`)

- `chisel` (Linux amd64)
- `chisel.exe` (Windows amd64)

```bash
./chisel server -p 8000 --reverse --socks5
# pivot:
./chisel client <KALI>:8000 R:socks
```

## Linux (`tools/linux/`)

- `linpeas.sh` - enum Linux toàn diện

## Windows (`tools/windows/`)

| File | Công dụng |
|---|---|
| `winpeas.exe` | Enum Windows |
| `PowerUp.ps1` | PowerShell privesc checks |
| `accesschk64.exe` | Kiểm tra ACL service/file |
| `PsExec64.exe` | Lateral movement / SYSTEM |
| `procdump64.exe` | Dump LSASS |
| `nc64.exe` | Netcat Windows |
| `GodPotato-NET4.exe` | SeImpersonate -> SYSTEM |
| `PrintSpoofer64.exe` | SeImpersonate -> SYSTEM |
| `JuicyPotato.exe` | SeImpersonate (OS cũ) |
| `RoguePotato.zip` | SeImpersonate (outbound) |
| `SigmaPotato.exe` | SeImpersonate |
| `mimikatz_trunk.zip` | Credential dump (giải nén trước) |
| `Rubeus.exe` | Kerberos abuse (BadSuccessor cần) |
| `Certify.exe` | ADCS enumeration |
| `Seatbelt.exe` | Host enum |
| `SharpHound.zip` | BloodHound collector (Windows) |

## Web (`tools/web/`)

- `ysoserial-all.jar` - Java deserialization payloads
- `joomscan/` - quét Joomla (wrapper `tools/bin/joomscan`)
- `droopescan` - quét Drupal/WordPress/Joomla (cài user-level, wrapper `tools/bin/droopescan`)

```bash
java -jar ysoserial-all.jar CommonsCollections1 'command' > payload.ser
joomscan -u http://<IP>
droopescan scan drupal -u http://<IP>
```

## Bin (`tools/bin/`)

- `sshpass` - SSH password tự động
- `sshuttle` - VPN qua SSH
- `kdbx_dump.py` - đọc file KeePass (.kdbx) bằng pykeepass
- `faketime` - chạy lệnh với thời gian giả (hỗ trợ Kerberos khi lệch giờ)
- `steghide` - giấu/đọc dữ liệu trong ảnh/audio
- `joomscan`, `droopescan` - quét Joomla/Drupal

```bash
source /home/kali/OnThi_2026/env.sh
sshpass -p 'pass' ssh user@<IP>
sshuttle -r user@<IP> 10.10.10.0/24
python3 kdbx_dump.py db.kdbx 'password'
faketime '+1 hour' date
steghide extract -sf image.jpg
joomscan -u http://<IP>
droopescan scan drupal -u http://<IP>
```

## Android (`tools/android/platform-tools/`)

- `adb` - kết nối Android (port 5555)

```bash
adb connect <IP>:5555
adb shell
```

## Ghi chú

- Giải nén `mimikatz_trunk.zip`, `RoguePotato.zip`, `SharpHound.zip` trước khi dùng.
- Kiểm tra kiến trúc: `file <file>` (PE32+ x86-64).
- Khi chuyển sang Windows, dùng `evil-winrm upload` hoặc `python3 -m http.server` + `certutil`.
