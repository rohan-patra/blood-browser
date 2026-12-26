#!/bin/sh
# Writes pkg/profile/table.blood from third_party/tls-client. `./install.sh build` runs this when Go is there;
# without Go the table in the repository is used, which was made the same way.
#
#   tools/profiles/generate.sh           write it
#   tools/profiles/generate.sh --check   fail when it isn't what the submodule gives (CI)
set -eu
cd "$(dirname "$0")"
root=$PWD/../..
command -v go >/dev/null || { echo 'Missing Go. Fix: https://go.dev/dl/ (1.27 or later)' >&2; exit 1; }
test -f "$root/third_party/tls-client/go.mod" ||
    { echo 'third_party/tls-client is empty. Fix: git submodule update --init third_party/tls-client' >&2; exit 1; }
new=$(mktemp "${TMPDIR:-/tmp}/profiles.XXXXXXXX")
trap 'rm -f "$new"' EXIT
go run . "$new"
if cmp -s "$new" "$root/pkg/profile/table.blood"; then echo 'pkg/profile/table.blood is current.'; exit; fi
if test "${1:-}" = --check; then echo 'pkg/profile/table.blood is out of date. Fix: tools/profiles/generate.sh' >&2; exit 1; fi
cat "$new" >"$root/pkg/profile/table.blood"
echo "Wrote pkg/profile/table.blood: $(grep -c '^priv fn .*-> Profile' "$new") profiles."
