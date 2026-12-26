"""Where Chrome 159 differs from the IDL in ways that are generated: the order it defines members in, which
scripts read from `Object.getOwnPropertyNames`, and arguments it insists on. Both only apply under a
Chrome profile.

`chrome_order.txt` was read from retail Chrome, one interface a line and `Name.` for its static members.
A member Chrome doesn't have stays after the one it followed here.
"""
from pathlib import Path

ORDER = {}
for line in Path(__file__).with_name('chrome_order.txt').read_text().splitlines():
    key, *names = line.split(' ')
    ORDER[key] = {n: i for i, n in enumerate(names)}

PAIRS = ('keys', 'values', 'entries', 'forEach')

# Arguments the standard lets a caller leave out and Chrome doesn't.
REQUIRED = {'ElementInternals.setValidity': 1}


def table(area, order):
    return 'pub const CHROME_ORDER_%s: [u16; %d] = [%s]\n' % (area.upper(), len(order), ', '.join(map(str, order)))


def sort(interface, rows, static_bit, pairs_kind):
    """`rows` are member table rows: name, kind, length, flags, getter, setter."""
    own, statics = ORDER.get(interface, {}), ORDER.get(interface + '.', {})
    ranked, last = [], {False: -1.0, True: -1.0}
    for i, row in enumerate(rows):
        static = bool(row[3] & static_bit)
        known = statics if static else own
        at = [known[n] for n in (PAIRS if row[1] == pairs_kind else (row[0],)) if n in known]
        if at:
            last[static] = float(min(at))
        ranked.append((last[static], i, row))
    return [row for _, _, row in sorted(ranked, key=lambda r: r[:2])]
