#!/bin/sh
# Writes pkg/profile/table.blood, and the table of what's unsupported in docs/PROFILES.md, from
# third_party/tls-client. `./install.sh build` runs this when Go is there;
# without Go the table in the repository is used, which was made the same way.
#
#   tools/profiles/generate.sh           write them
#   tools/profiles/generate.sh --check   fail when they aren't what the submodule gives (CI)
set -eu
cd "$(dirname "$0")"
root=$PWD/../..
command -v go >/dev/null || { echo 'Missing Go. Fix: https://go.dev/dl/ (1.27 or later)' >&2; exit 1; }
test -f "$root/third_party/tls-client/go.mod" ||
    { echo 'third_party/tls-client is empty. Fix: git submodule update --init third_party/tls-client' >&2; exit 1; }
new=$(mktemp "${TMPDIR:-/tmp}/profiles.XXXXXXXX")
doc=$(mktemp "${TMPDIR:-/tmp}/profiles.XXXXXXXX")
trap 'rm -f "$new" "$doc"' EXIT
cat "$root/docs/PROFILES.md" >"$doc"
go run . "$new" "$doc"
if cmp -s "$new" "$root/pkg/profile/table.blood" && cmp -s "$doc" "$root/docs/PROFILES.md"; then
    echo 'pkg/profile/table.blood and docs/PROFILES.md are current.'
    exit
fi
if test "${1:-}" = --check; then
    echo 'pkg/profile/table.blood or docs/PROFILES.md is out of date. Fix: tools/profiles/generate.sh' >&2
    exit 1
fi
cat "$new" >"$root/pkg/profile/table.blood"
cat "$doc" >"$root/docs/PROFILES.md"
echo "Wrote pkg/profile/table.blood: $(grep -c '^priv fn .*-> Profile' "$new") profiles."
