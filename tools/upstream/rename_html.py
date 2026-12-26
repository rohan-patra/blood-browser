#!/usr/bin/env python3
"""Reapply the fork's parser namespace after merging from upstream."""
import argparse
from pathlib import Path
import re
import subprocess

ROOT = Path(__file__).resolve().parents[2]
TOKEN = re.compile(r'//[^\n]*|/\*|(?:br|r)(?P<hashes>\#*)"|"""|"|\'(?:\\.|[^\'\\\n])*\'|[A-Za-z_][A-Za-z_0-9]*|[^\s]')
EXPORT = re.compile(r'^pub\s+(?:fn|struct|enum|type|const|trait)\s+([A-Za-z_][A-Za-z_0-9]*)', re.M)
DECL = re.compile(r'^(?:(?:pub|priv)\s+)?(?:fn|test|struct|enum|type|const|trait|impl)\b', re.M)


def tokens(source):
    """Keep source offsets; comments and literals are opaque except ${code}."""
    pos = 0

    def quoted(delim):
        nonlocal pos
        special = re.compile(r'\\.|\$\{|' + re.escape(delim), re.S)
        while match := special.search(source, pos):
            pos = match.end()
            if match[0] == delim:
                return
            if match[0] == '${':
                yield '{', match.start() + 1
                yield from code(interpolation=True)
        pos = len(source)

    def code(interpolation=False):
        nonlocal pos
        depth = 0
        while match := TOKEN.search(source, pos):
            pos = match.end()
            token = match[0]
            if token.startswith('//'):
                continue
            if token == '/*':
                end = source.find('*/', pos)
                pos = len(source) if end < 0 else end + 2
                continue
            if match['hashes'] is not None:
                delim = '"' + match['hashes']
                end = source.find(delim, pos)
                pos = len(source) if end < 0 else end + len(delim)
                continue
            if token in ('"', '"""'):
                start = match.start()
                yield from quoted(token)
                if source[start:pos] == '"html"':
                    yield '"html"', start
                continue
            yield token, match.start()
            if token == '{':
                depth += 1
            elif token == '}':
                if interpolation and depth == 0:
                    return
                depth -= 1

    yield from code()


def rename(source, path, exports):
    if source.startswith(('// Generated ', '/// Generated ')) or 'html' not in source:
        return source
    lex = list(tokens(source))
    words = [word for word, _ in lex]
    changes = []
    if path.name == 'package.blood':
        blocks = []
        for i, word in enumerate(words):
            if word == '{':
                blocks.append((words[i - 1], {}))
            elif blocks and word in ('name', 'source') and words[i + 1:i + 2] == [':']:
                blocks[-1][1][word] = i + 2
            elif word == '}':
                kind, fields = blocks.pop()
                name, origin = fields.get('name'), fields.get('source')
                if name is None or words[name] != '"html"':
                    continue
                local = origin is None or words[origin:origin + 2] == ['.', 'Workspace']
                if (kind == 'Dep' and local) or (kind == 'Package' and path == Path('pkg/html/package.blood')):
                    changes.append(lex[name][1] + 1)
    else:
        # A local html binding makes a matching member in that declaration ambiguous.
        # Leave it alone rather than treating the local receiver as a package.
        start = 0
        binding = False
        refs = []
        for i, (word, offset) in enumerate(lex):
            if DECL.match(source, offset) and offset > start:
                if not binding:
                    changes.extend(refs)
                start, binding, refs = offset, False, []
            if word != 'html':
                continue
            prev = words[i - 1] if i else ''
            tail = words[i + 1:i + 3]
            if prev == 'namespace' and re.match(r'^[ \t]*namespace[ \t]+$', source[source.rfind('\n', 0, offset) + 1:offset]):
                changes.append(offset)
            elif prev != '.' and len(tail) == 2 and tail[0] == '.' and tail[1] in exports:
                refs.append(offset)
            elif prev != '.' and tail[:1] != ['.']:
                binding = True
        if not binding:
            changes.extend(refs)
    for offset in sorted(changes, reverse=True):
        source = source[:offset] + 'webhtml' + source[offset + 4:]
    return source


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check', action='store_true', help='report remaining old references without editing')
    args = parser.parse_args()
    files = subprocess.check_output(['git', 'ls-files', '-z', '--', '*.blood'], cwd=ROOT).split(b'\0')
    exports = set()
    for path in (ROOT / 'pkg/html').glob('*.blood'):
        exports.update(EXPORT.findall(path.read_text(encoding='utf-8')))
    changed = []
    for filename in filter(None, files):
        path = Path(filename.decode())
        source = (ROOT / path).read_bytes().decode('utf-8')
        updated = rename(source, path, exports)
        if updated != source:
            changed.append(path)
            if not args.check:
                (ROOT / path).write_bytes(updated.encode('utf-8'))
    if changed and args.check:
        parser.exit(1, 'Run tools/upstream/rename_html.py for:\n' + '\n'.join(map(str, changed)) + '\n')
    print(f'Parser namespace: {len(changed)} file(s) renamed')


if __name__ == '__main__':
    main()
