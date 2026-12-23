#!/bin/bash
# Kiểm tra nhanh môi trường trước khi thi
BASE=/home/kali/OnThi_2026
export PATH="$BASE/tools/bin:$BASE/tools/android/platform-tools:$PATH"
echo "[*] Network:"
ip -brief a 2>/dev/null | head -5
ip route | head -3
echo
echo "[*] Tools:"
for t in nmap netexec nxc impacket-ntlmrelayx impacket-secretsdump impacket-psexec impacket-GetUserSPNs impacket-GetNPUsers bloodhound-python certipy-ad evil-winrm proxychains4 socat hydra gobuster ffuf feroxbuster wpscan sqlmap smbclient rpcclient ldapsearch msfvenom msfconsole gcc x86_64-w64-mingw32-gcc searchsploit john hashcat sshpass sshuttle adb joomscan droopescan faketime steghide; do
  command -v "$t" >/dev/null 2>&1 && printf "  OK   %s\n" "$t" || printf "  MISS %s\n" "$t"
done
echo
echo "[*] Wordlists:"
[ -f /usr/share/wordlists/rockyou.txt ] && echo "  OK   /usr/share/wordlists/rockyou.txt" || true
[ -f "$BASE/wordlists/rockyou.txt" ] && echo "  OK   $BASE/wordlists/rockyou.txt" || echo "  MISS rockyou.txt"
[ -f "$BASE/wordlists/top1k.txt" ] && echo "  OK   $BASE/wordlists/top1k.txt"
[ -f /usr/share/dirb/wordlists/common.txt ] && echo "  OK   dirb common.txt"
[ -f "$BASE/wordlists/seclists/raft-small-words.txt" ] && echo "  OK   seclists raft-small-words.txt"
echo
echo "[*] OnThi_2026:"
for p in "$BASE/tools/ligolo/ligolo-proxy" "$BASE/tools/ligolo/agent-linux" "$BASE/tools/ligolo/agent.exe" "$BASE/tools/chisel/chisel" "$BASE/tools/chisel/chisel.exe" "$BASE/tools/linux/linpeas.sh" "$BASE/tools/windows/winpeas.exe" "$BASE/PoC/copy-fail-CVE-2026-31431/copy_fail_exp.py" "$BASE/PoC/dirtyfrag/exp.c" "$BASE/PoC/RoguePlanet/RoguePlanet.exe"; do
  [ -e "$p" ] && echo "  OK   $p" || echo "  MISS $p"
done
for p in "$BASE/PoC/cve_exps" "$BASE/PoC/linux-lpe-2026" "$BASE/PoC/CVE-2026-PoCs/2026" "$BASE/PoC/copy-fail-c/exploit"; do
  [ -e "$p" ] && echo "  OK   $p" || echo "  MISS $p"
done
echo
echo "[*] Docs:"
ls "$BASE/docs" 2>/dev/null | wc -l | xargs echo "  So file docs:"
echo "[*] PoC dirs:"
ls -d "$BASE"/PoC/*/ 2>/dev/null | wc -l | xargs echo "  So thu muc PoC:"
