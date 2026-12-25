"""Scan the working tree, including untracked files."""
from pathlib import Path
import os
import re
import sys

patterns = {
    "home": r"/(?:users|home)/|[a-z]:\\users\\",
    "address": r"\b(?:\d{1,3}\.){3}\d{1,3}\b|(?:[a-f0-9]{1,4}:){5,}|[:]:1\b",
    "device": r"(?:[a-f0-9]{2}[:-]){5}[a-f0-9]{2}|\b[a-f0-9]{8}-[a-f0-9-]{27,}|\b[a-f0-9]{24,}",
    "contact": r"[\w.+-]+@[\w.-]+\.\w+|\+?\d[ ()-]*(?:\d[ ()-]*){9,14}\d",
    "credential": r"[a-z0-9_+=-]{40,}|BEGIN[ ].*PRIVATE KEY|(?:password|(?:token)|serial|(?:udid))\s*[:=]\s*\S+",
    "identity": r"(?:user(?:name)?|owner)\s*[:=]\s*\w+|github\.com/[\w-]+/|local\.[a-z]+\d+\.",
    "internal": r"(?:hand|codex|local-codex)[_-](?:cloud|control|bridge|mcp)",
}
names = os.getenv("PRIVATE_NAMES", "").split()
remote = os.getenv("GITHUB_REPOSITORY", "").partition("/")[0]
if remote:
    names.append(remote)
if names:
    patterns["private name"] = "|".join(map(re.escape, names))

failed = False
files = sorted(p for p in Path(".").rglob("*") if ".git" not in p.parts and (p.is_symlink() or not p.is_dir()))
for path in files:
    try:
        if path.is_symlink():
            raise ValueError
        data = path.read_bytes().decode()
        if any(ord(c) < 32 and c not in "\n\r\t" for c in data):
            raise ValueError
    except ValueError:
        print(path, "binary or symlink")
        failed = True
        continue
    for n, line in enumerate([str(path)] + data.splitlines(), 0):
        for kind, regex in patterns.items():
            if re.search(regex, line, re.I if kind != "private name" else 0):
                print(path, n, kind)
                failed = True
print(f"{len(files)} files scanned, result {'FAIL' if failed else 'PASS'}")
sys.exit(int(failed))
