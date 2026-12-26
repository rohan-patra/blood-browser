#!/usr/bin/env python3
"""Bring the Chrome builds in pkg/profile/versions.blood up to date with the Chrome for Testing index."""
import json, os, re, urllib.request

URL = "https://googlechromelabs.github.io/chrome-for-testing/latest-versions-per-milestone.json"
FILE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../pkg/profile/versions.blood")

with urllib.request.urlopen(URL, timeout=30) as r:
    index = {int(k): v["version"] for k, v in json.load(r)["milestones"].items()}
text = open(FILE).read()
line = re.compile(r'^        (\d+) => "([\d.]+)"\n', re.M)
old = {int(k): v for k, v in line.findall(text)}
for k, v in index.items():
    assert re.fullmatch(rf"{k}(\.\d+){{3}}", v), f"the index says {v!r} for Chrome {k}"
# What the index has dropped stays.
new = {**old, **index}
if new == old:
    print("pkg/profile/versions.blood is current.")
else:
    at = line.search(text).start()
    rows = "".join(f'        {k} => "{new[k]}"\n' for k in sorted(new))
    open(FILE, "w").write(text[:at] + rows + line.sub("", text[at:]))
    print("Wrote pkg/profile/versions.blood:", ", ".join(new[k] for k in sorted(new) if old.get(k) != new[k]))
