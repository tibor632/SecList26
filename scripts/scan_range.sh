#!/bin/bash
# Scan nhanh toàn subnet: host discovery + full TCP + service scan
# Usage: ./scan_range.sh <CIDR> [OUTDIR]
set -u
CIDR=${1:?Usage: $0 <CIDR> [OUTDIR]}
OUT=${2:-/home/kali/OnThi_2026/notes/scan_$(echo "$CIDR" | tr '/.' '__')}
mkdir -p "$OUT"
echo "[*] CIDR=$CIDR OUT=$OUT"
nmap -sn "$CIDR" -oG "$OUT/hosts.gnmap"
hosts=$(grep "Status: Up" "$OUT/hosts.gnmap" | awk '{print $2}')
echo "[*] Hosts up:"
echo "$hosts"
for h in $hosts; do
  echo "[*] Scanning $h ..."
  nmap -Pn -n -p- --min-rate 3000 -T4 -oA "$OUT/${h}_tcp" "$h" >/dev/null 2>&1
  ports=$(grep -oP '\d+(?=/open)' "$OUT/${h}_tcp.nmap" | sort -n | paste -sd,)
  if [ -n "$ports" ]; then
    nmap -Pn -n -p"$ports" -sCV -O --version-all --script default,vuln -oA "$OUT/${h}_svc" "$h" >/dev/null 2>&1
  fi
  echo "    open: $ports"
done
echo "[+] Done. Results in $OUT"
