#!/usr/bin/env python3
"""Hold the ClientHello of every profile against the one tls-client itself sends.

Usage: compare.py PROBE [NAME...]    (PROBE: blood build tls12.probe.main -o PROBE)

Needs Go and the submodule. What is random is reduced to its shape: GREASE values, keys, and the
order of extensions where the browser shuffles them (tls-client itself keeps one order). For what a profile picks at random (the length
and cipher of the made-up ECH), several hellos are taken and every one of ours must be one of theirs.
"""
import os, re, socket, subprocess, sys, tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
ROUNDS = 12
SAMPLES = 60


def grease(v):
    return "GREASE" if v & 0x0F0F == 0x0A0A and v >> 8 == v & 0xFF else f"{v:04x}"


def u16(b, i):
    return b[i] << 8 | b[i + 1]


def codes(b):
    return [grease(u16(b, i)) for i in range(0, len(b), 2)]


def parse(rec):
    """The hello as (fixed part, [extension]), with the random parts reduced."""
    assert rec[0] == 22 and u16(rec, 3) == len(rec) - 5, "not one whole record"
    assert rec[5] == 1 and int.from_bytes(rec[6:9], "big") == len(rec) - 9, "not one whole hello"
    at = 9 + 2 + 32
    session = rec[at]
    at += 1 + session
    n = u16(rec, at)
    suites = codes(rec[at + 2 : at + 2 + n])
    at += 2 + n
    methods = rec[at + 1 : at + 1 + rec[at]].hex()
    at += 1 + rec[at]
    assert u16(rec, at) == len(rec) - at - 2, "extensions don't fill the hello"
    at += 2
    exts, seen, group = [], set(), None
    while at < len(rec):
        raw, n = u16(rec, at), u16(rec, at + 2)
        body = rec[at + 4 : at + 4 + n]
        at += 4 + n
        assert raw not in seen, f"extension {raw} twice"
        seen.add(raw)
        code = grease(raw)
        if raw == 10:
            shape = codes(body[2:])
            group = next((u16(body, i) for i in range(2, n, 2) if grease(u16(body, i)) == "GREASE"), None)
        elif raw in (13, 34):
            shape = codes(body[2:])
        elif raw == 43:
            shape = codes(body[1:])
        elif raw == 51:
            shape, i = [], 2
            while i < n:
                size = u16(body, i + 2)
                shape.append((grease(u16(body, i)), size))
                if grease(u16(body, i)) == "GREASE":
                    assert group in (None, u16(body, i)), "the GREASE share isn't the GREASE group"
                i += 4 + size
        elif raw == 0xFE0D:
            enc = u16(body, 6)
            shape = [body[:5].hex(), enc, u16(body, 8 + enc)]
        elif raw == 41:
            continue
        elif raw == 21:
            assert not any(body), "padding isn't zero"
            shape = "padding"
        elif raw == 0xCA34:
            # Up to Chrome 153 the order is drawn per process.
            shape, i = [], 2
            while i < n:
                shape.append(body[i + 1 : i + 1 + body[i]].hex())
                i += 1 + body[i]
            shape = [u16(body, 0), sorted(shape)]
        elif raw == 16:
            # tls-client's chrome_133 names h3 here and in ALPS. Chrome doesn't over TCP, so neither do we.
            shape = body[2:].replace(b"\x02h3", b"").hex()
        elif raw in (0x4469, 0x44CD):
            shape = body[2:].replace(b"\x02h3", b"").hex()
        else:
            shape = body.hex()
        exts.append((code, shape))
    return (rec[1:3].hex(), rec[9:11].hex(), session, suites, methods), exts, len(rec)


def ours(probe, name):
    with socket.socket() as s:
        s.bind(("127.0.0.1", 0))
        s.listen(1)
        s.settimeout(20)
        p = subprocess.Popen([probe, "localhost", str(s.getsockname()[1]), "--connect", "127.0.0.1", "--insecure",
                              "--alpn", "h2,http/1.1", "--profile", name], stdout=subprocess.DEVNULL)
        c, _ = s.accept()
        with c, c.makefile("rb") as f:
            head = f.read(5)
            rec = head + f.read(u16(head, 3))
        p.wait(20)
    return rec


def main():
    probe = os.path.abspath(sys.argv[1])
    table = open(f"{HERE}/../../pkg/profile/table.blood").read()
    names = sys.argv[2:] or re.findall(r'^ {8}"(\w+)"$', table, re.M)
    # What main.go takes from another release is held against that one.
    same = dict(re.findall(r'^\t"(\w+)": +"(chrome_\w+)",$', open(f"{HERE}/main.go").read(), re.M))
    # Some of what tls-client draws it draws once per process.
    with tempfile.TemporaryDirectory() as d:
        subprocess.run(["go", "build", "-o", d + "/hello", "./hello"], cwd=HERE, check=True)
        lines = [l for _ in range(SAMPLES) for l in subprocess.run([d + "/hello", *{same.get(n, n) for n in names}], check=True, capture_output=True,
                                                                   text=True).stdout.split("\n")]
    theirs = {}
    for line in filter(None, lines):
        name, hexed = line.split()
        theirs.setdefault(name, []).append(parse(bytes.fromhex(hexed)))
    for name in names:
        theirs[name] = theirs[same.get(name, name)]
    bad = 0
    for name in names:
        body = table.split(f"priv fn {name}() ")[1].split("priv fn ")[0]
        shuffles = "shuffle: true" in body
        mine = [parse(ours(probe, name)) for _ in range(ROUNDS)]
        mixed = len({str([c for c, _ in e]) for _, e, _ in mine}) > 1
        why = [] if shuffles == mixed else [f"order: ours {'varies' if mixed else 'is fixed'}, the profile says otherwise"]
        # Where a shuffle leaves things alone.
        still = lambda e: [c if c in ("GREASE", "0015") or not shuffles else "" for c, _ in e]
        want = [t[0] for t in theirs[name]]
        for fixed, exts, size in mine:
            if fixed not in want:
                why.append(f"ours {fixed}\n      theirs {want[0]}")
            others = [t[1] for t in theirs[name]]
            if still(exts) not in [still(o) for o in others]:
                why.append(f"order: ours {still(exts)}\n      theirs {still(others[0])}")
            count = lambda e: sorted(c for c, _ in e)
            if count(exts) not in [count(o) for o in others]:
                why.append(f"extensions: ours {count(exts)}\n      theirs {count(others[0])}")
            for code, shape in exts:
                all_ = [s for o in others for c, s in o if c == code]
                if shape not in all_ and code != "fe0d":
                    why.append(f"{code}: ours {shape}\n      theirs {all_[:1]}")
                if code == "fe0d":
                    # Cipher and length are drawn apart, so look at each alone.
                    for i, part in enumerate(shape):
                        if part not in [s[i] for s in all_]:
                            why.append(f"{code}[{i}]: ours {part}\n      theirs {sorted({s[i] for s in all_})}")
        sizes = sorted({m[2] for m in mine}), sorted({t[2] for t in theirs[name]})
        print(("ok   " if not why else "DIFF ") + f"{name}  bytes: ours {sizes[0]} theirs {sizes[1]}")
        for w in dict.fromkeys(why):
            print("     ", w)
        bad += bool(why)
    print(f"{len(names) - bad} of {len(names)} match")
    sys.exit(bad > 0)


main()
