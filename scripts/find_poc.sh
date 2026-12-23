#!/bin/bash
# Tìm nhanh PoC/tài liệu theo từ khóa (CVE, sản phẩm, tên lỗ hổng)
# Usage: ./find_poc.sh <keyword>
term=${1:?Usage: $0 <keyword>}
echo "[*] Tài liệu khớp '$term':"
grep -Ril -- "$term" /home/kali/OnThi_2026/docs 2>/dev/null | head -20
echo
echo "[*] Thư mục/file PoC khớp tên:"
find /home/kali/OnThi_2026/PoC -maxdepth 4 -iname "*${term}*" 2>/dev/null | head -60
echo
echo "[*] README PoC khớp nội dung:"
grep -Ril --exclude-dir=.git -- "$term" /home/kali/OnThi_2026/PoC --include=README.md --include=*.md 2>/dev/null | head -30
