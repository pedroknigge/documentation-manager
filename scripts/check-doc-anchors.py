#!/usr/bin/env python3
"""Check Markdown fragment links (#anchor) against headings and explicit <a id>."""
import os
import re
import subprocess
import sys
from urllib.parse import unquote

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
os.chdir(ROOT)


def slug(text: str) -> str:
    text = re.sub(r"<[^>]+>", "", text.strip().lower())
    text = re.sub(r"[^\w\- ]", "", text, flags=re.UNICODE)
    return text.replace(" ", "-")


def anchors(path: str) -> set:
    found = set()
    with open(path, encoding="utf-8", errors="ignore") as fh:
        for line in fh:
            for match in re.finditer(r'<a\s+id="([^"]+)"', line):
                found.add(match.group(1))
            heading = re.match(r"^(#{1,6})\s+(.*)$", line)
            if heading:
                found.add(slug(heading.group(2)))
    return found


tracked = subprocess.run(
    ["git", "ls-files", "--cached", "--others", "--exclude-standard", "*.md"],
    capture_output=True, text=True, check=True,
).stdout.splitlines()

cache = {}
broken = []
links = 0
for path in tracked:
    if path.startswith("scripts/fixtures/"):
        continue
    with open(path, encoding="utf-8", errors="ignore") as fh:
        text = fh.read()
    for match in re.finditer(r"\]\(([^)\s]+)#([^)]+)\)", text):
        target, fragment = match.group(1), unquote(match.group(2))
        if target.startswith(("http://", "https://", "mailto:")):
            continue
        target_path = os.path.normpath(os.path.join(os.path.dirname(path), target))
        if not os.path.exists(target_path):
            continue  # broken paths are the link checker's job
        links += 1
        if target_path not in cache:
            cache[target_path] = anchors(target_path)
        if fragment not in cache[target_path]:
            broken.append((path, f"{target}#{fragment}"))

if broken:
    print(f"FAIL: {len(broken)} broken fragment link(s):", file=sys.stderr)
    for path, target in broken:
        print(f"  - {path} → {target}", file=sys.stderr)
    sys.exit(1)

print(f"✓ doc anchors: {links} fragment links resolve")
