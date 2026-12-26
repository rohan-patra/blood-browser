#!/usr/bin/env python3
"""Say which profiles differ between two versions of table.blood.  Usage: changes.py OLD NEW"""
import re, sys


def read(path):
    text = open(path).read()
    found = dict(re.findall(r"^priv fn (\w+)\(\) -> Profile \{\n(.*?)^\}", text, re.M | re.S))
    left = dict(re.findall(r"^///   (\w+): (.*)$", text, re.M))
    order = re.findall(r'^ {8}"(\w+)"$', text, re.M)
    family = lambda n: re.match(r"[a-z_]+?(?=_\d)", n)[0]
    return found, left, {family(n): n for n in order}


(old, old_left, old_best), (new, new_left, best) = read(sys.argv[1]), read(sys.argv[2])
rows = [("New", [n for n in new if n not in old]), ("Changed", [n for n in new if n in old and old[n] != new[n]]),
        ("GONE", [n for n in old if n not in new]),
        ("Newest", [f"{f} is now {n}" for f, n in best.items() if old_best.get(f) != n])]
for title, names in rows:
    if names:
        print(f"{title}: {', '.join(names)}")
for n, why in new_left.items():
    if old_left.get(n) != why:
        print(f"LEFT OUT: {n}: {why}")
if old == new and old_left == new_left:
    print("No profile changed.")
