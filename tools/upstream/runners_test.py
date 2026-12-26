#!/usr/bin/env python3
"""Forks have no Jog runners: a job that names one must run only in context-dot-dev/blood-browser, either through
its own `if:` or one of the jobs it needs, or by choosing the runner with the same test. Also checks that nothing
still calls the Jog access check, whose answer no job reads any more.

    python3 tools/upstream/runners_test.py [WORKFLOW_DIR]    default: .github/workflows
"""
import pathlib
import re
import sys

ORIGINAL = "github.repository == 'context-dot-dev/blood-browser'"


def jobs(text):
    """{name: {'lines': [...], 'if': str, 'needs': [...]}} from the `jobs:` mapping, by indentation."""
    out, name, in_jobs, cond = {}, None, False, None
    for line in text.splitlines():
        if re.match(r'^jobs:\s*$', line):
            in_jobs = True
            continue
        if in_jobs and re.match(r'^\S', line):
            in_jobs = False
        if not in_jobs:
            continue
        m = re.match(r'^  ([A-Za-z0-9_-]+):\s*$', line)
        if m:
            name = m.group(1)
            out[name] = {'lines': [], 'if': '', 'needs': []}
            cond = None
            continue
        if name is None:
            continue
        job = out[name]
        job['lines'].append(line)
        m = re.match(r'^    if:\s*(.*)$', line)
        if m:
            job['if'] = m.group(1)
            cond = m.group(1) in ('>-', '>', '|', '|-')
            continue
        if cond and re.match(r'^      ', line):
            job['if'] += ' ' + line.strip()
            continue
        cond = None
        m = re.match(r'^    needs:\s*(.*)$', line)
        if m:
            job['needs'] = [n.strip() for n in m.group(1).strip('[] ').split(',') if n.strip()]
    return out


def problems(directory):
    found = []
    for path in sorted(pathlib.Path(directory).glob('*.yml')):
        text = path.read_text()
        if 'jog-access' in text:
            found.append(f'{path.name}: still runs the Jog access check')
        all_jobs = jobs(text)

        def original_only(name, seen=()):
            job = all_jobs.get(name)
            if job is None or name in seen:
                return False
            return ORIGINAL in job['if'] or any(original_only(n, seen + (name,)) for n in job['needs'])

        for name, job in all_jobs.items():
            if original_only(name):
                continue
            for line in job['lines']:
                if 'jog-' in line and 'jog-access' not in line and ORIGINAL not in line:
                    found.append(f'{path.name}: job {name} needs a Jog runner on forks: {line.strip()}')
    return found


def test(directory):
    # The check itself: what it has to catch, and what it has to let through.
    import tempfile
    with tempfile.TemporaryDirectory() as tmp:
        p = pathlib.Path(tmp)
        (p / 'a.yml').write_text("jobs:\n  a:\n    runs-on: jog-4vcpu\n")
        (p / 'b.yml').write_text(
            "jobs:\n  plan:\n    if: " + ORIGINAL + "\n    runs-on: jog-4vcpu\n"
            "  pack:\n    needs: [plan]\n    runs-on: jog-4vcpu\n"
            "  pick:\n    runs-on: ${{ " + ORIGINAL + " && 'jog-4vcpu' || 'ubuntu-24.04' }}\n"
            "  late:\n    if: >-\n      !cancelled() &&\n      " + ORIGINAL + "\n    runs-on: jog-4vcpu\n")
        (p / 'c.yml').write_text("jobs:\n  x:\n    uses: ./.github/workflows/jog-access.yml\n")
        got = problems(p)
        assert len(got) == 2 and got[0].startswith('a.yml: job a') and got[1].startswith('c.yml'), got
    bad = problems(directory)
    for line in bad:
        print(line)
    if bad:
        sys.exit(1)
    print('runners ok')


if __name__ == '__main__':
    test(sys.argv[1] if len(sys.argv) > 1 else '.github/workflows')
