#!/usr/bin/env python3
"""Add the newest builds in the Chrome for Testing index to chrome-versions.json, the snapshot that the
generator reads. Only update.sh runs this: nothing else looks at the index."""
import json, os, re, urllib.request

URL = os.environ.get("CHROME_INDEX_URL",
                     "https://googlechromelabs.github.io/chrome-for-testing/latest-versions-per-milestone.json")
FILE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "chrome-versions.json")

with urllib.request.urlopen(URL, timeout=30) as r:
    index = {k: v["version"] for k, v in json.load(r)["milestones"].items()}
assert index, "the index lists no version"
for k, v in index.items():
    assert re.fullmatch(rf"\d+", k) and re.fullmatch(rf"{k}(\.\d+){{3}}", v), f"the index says {v!r} for Chrome {k}"
with open(FILE) as f:
    old = json.load(f)
# What the index has dropped stays.
new = {**old, **index}
with open(FILE, "w") as f:
    f.write(json.dumps({k: new[k] for k in sorted(new, key=int)}, indent=1) + "\n")
