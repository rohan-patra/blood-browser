#!/usr/bin/env python3
"""Every workflow that downloads Blood's installer checks it against the digest install.sh pins, so the two can't
drift apart: install.sh is the one that ./install.sh build uses and the one checked against the download.

    python3 tools/upstream/pins_test.py [ROOT]    default: the checkout this file is in
"""
import pathlib
import re
import sys
import tempfile

INSTALLER = 'tools/install/install.sh'
DIGEST = re.compile(r'\b[0-9a-f]{64}\b')


def pinned(install_sh):
    found = re.findall(r"echo '([0-9a-f]{64})  install' >digest", install_sh)
    if len(found) != 1:
        raise SystemExit(f'install.sh should pin exactly one installer digest, it has {len(found)}')
    return found[0]


def problems(root):
    root = pathlib.Path(root)
    want = pinned((root / 'install.sh').read_text())
    found = []
    for path in sorted((root / '.github/workflows').glob('*.yml')):
        text = path.read_text()
        if INSTALLER not in text:
            continue
        digests = [(n, d) for n, line in enumerate(text.splitlines(), 1) if 'sha256sum' in line for d in DIGEST.findall(line)]
        if not digests:
            found.append(f'{path.name}: downloads Blood\'s installer without checking its digest')
        for n, digest in digests:
            if digest != want:
                found.append(f'{path.name}:{n}: Blood\'s installer digest {digest[:8]}... is not the {want[:8]}... install.sh pins')
    return found


def self_test():
    good, bad = 'a' * 64, 'b' * 64
    with tempfile.TemporaryDirectory() as tmp:
        p = pathlib.Path(tmp)
        (p / '.github/workflows').mkdir(parents=True)
        (p / 'install.sh').write_text(f"echo '{good}  install' >digest\n")
        (p / '.github/workflows/a.yml').write_text(f'curl -o i "https://x/{INSTALLER}"\necho "{good}  i" | sha256sum -c -\n')
        assert problems(p) == [], problems(p)
        (p / '.github/workflows/b.yml').write_text(f'curl -o i "https://x/{INSTALLER}"\necho "{bad}  i" | sha256sum -c -\n')
        (p / '.github/workflows/c.yml').write_text(f'curl -o i "https://x/{INSTALLER}"\nsh i\n')
        got = problems(p)
        assert len(got) == 2 and got[0].startswith('b.yml:2') and got[1].startswith('c.yml'), got


if __name__ == '__main__':
    self_test()
    bad = problems(sys.argv[1] if len(sys.argv) > 1 else pathlib.Path(__file__).resolve().parents[2])
    for line in bad:
        print(line)
    if bad:
        sys.exit(1)
    print('installer pins ok')
