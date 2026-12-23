#!/usr/bin/env python3
import sys
from pykeepass import PyKeePass

if len(sys.argv) < 3:
    print(f"Usage: {sys.argv[0]} <file.kdbx> <password>")
    sys.exit(1)

path, pw = sys.argv[1], sys.argv[2]
kp = PyKeePass(path, password=pw)
print(f"[+] Opened {path} ({len(kp.entries)} entries)")
for e in kp.entries:
    print("=" * 60)
    print(f"Title:    {e.title}")
    print(f"Username: {e.username}")
    print(f"Password: {e.password}")
    print(f"URL:      {e.url}")
    print(f"Notes:    {e.notes}")
