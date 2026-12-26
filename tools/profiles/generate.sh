#!/bin/sh
# Writes pkg/profile/table.blood, and the table of what's unsupported in docs/PROFILES.md, from
# third_party/tls-client, and pkg/profile/versions.blood from chrome-versions.json. It asks no server.
# `./install.sh build` runs this when Go is there; without Go the files in the repository are used, which were
# made the same way.
#
#   tools/profiles/generate.sh                write them
#   tools/profiles/generate.sh --check        fail when they aren't what the submodule and the snapshot give (CI)
#   tools/profiles/generate.sh --keep-edits   write them, but stop if one that would change has edits that aren't
#                                             committed (./install.sh build), so that hand edits are never lost
set -eu
case ${1:-} in
    ''|--check|--keep-edits) ;;
    *) sed -n '7,10p' "$0" | sed 's/^# \{0,1\}//' >&2; exit 2 ;;
esac
cd "$(dirname "$0")"
root=$(cd ../.. && pwd)
files="pkg/profile/table.blood pkg/profile/versions.blood docs/PROFILES.md"
command -v go >/dev/null || { echo 'Missing Go. Fix: https://go.dev/dl/ (1.27 or later)' >&2; exit 1; }
test -f "$root/third_party/tls-client/go.mod" ||
    { echo 'third_party/tls-client is empty. Fix: git submodule update --init third_party/tls-client' >&2; exit 1; }
stage=$(mktemp -d "${TMPDIR:-/tmp}/profiles.XXXXXXXX")
. ./replace.sh
end() {
    undo_replace
    rm -rf "$stage"
}
trap end EXIT
trap 'exit 129' HUP
trap 'exit 130' INT
trap 'exit 143' TERM
for f in $files; do
    mkdir -p "$stage/$(dirname "$f")"
    cp "$root/$f" "$stage/$f"
done
go run . "$stage/pkg/profile/table.blood" "$stage/docs/PROFILES.md" "$stage/pkg/profile/versions.blood"
count=$(grep -c '^priv fn .*-> Profile' "$stage/pkg/profile/table.blood") ||
    { echo 'The generator wrote a table without profiles. Nothing was changed.' >&2; exit 1; }
changed=
for f in $files; do
    cmp -s "$stage/$f" "$root/$f" || changed="$changed $f"
done
if test -z "$changed"; then
    echo "Current: $files"
    exit
fi
if test "${1:-}" = --check; then
    echo "Out of date:$changed. Fix: tools/profiles/generate.sh" >&2
    exit 1
fi
if test "${1:-}" = --keep-edits && git -C "$root" rev-parse --verify --quiet HEAD >/dev/null 2>&1; then
    edited=
    git -C "$root" update-index -q --refresh >/dev/null 2>&1 || true
    for f in $changed; do
        git -C "$root" diff --quiet HEAD -- "$f" || edited="$edited $f"
    done
    if test -n "$edited"; then
        echo "These generated files have edits that aren't committed, and generating them again would write over them:$edited." >&2
        echo "Nothing was changed. Fix: undo the edits (git checkout --$edited), commit them, or build with the files as they are: KEEP_PROFILES=1 ./install.sh build" >&2
        exit 1
    fi
fi
# shellcheck disable=SC2086
replace_all "$stage" "$root" $changed
replaced=
echo "Wrote$changed: $count profiles."
