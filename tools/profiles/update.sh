#!/bin/sh
# Takes the newest browser profiles from tls-client: moves the submodule, writes the tables, tests them and says
# what changed. Commits nothing.
#
#   tools/profiles/update.sh          the newest commit of tls-client
#   tools/profiles/update.sh v1.18.1  a tag or commit
set -eu
cd "$(dirname "$0")/../.."
table=pkg/profile/table.blood
paths="third_party/tls-client tools/profiles/go.mod tools/profiles/go.sum $table pkg/profile/versions.blood"
for tool in git go python3 blood; do
    command -v "$tool" >/dev/null || { echo "Missing $tool. Fix: install it, or put it on PATH." >&2; exit 1; }
done
# shellcheck disable=SC2086
git diff --quiet HEAD -- $paths || { echo "There are changes in: $paths. Fix: commit or undo them first." >&2; exit 1; }
test -e third_party/tls-client/go.mod || git submodule update --init third_party/tls-client

work=$(mktemp -d "${TMPDIR:-/tmp}/profiles.XXXXXXXX")
done=
end() {
    rm -rf "$work"
    test -n "$done" || printf '\nThe update stopped. The changes are still there to look at. To undo them:\n  git checkout HEAD -- %s && git submodule update third_party/tls-client\n' "$(echo "$paths" | cut -d' ' -f2-)" >&2
}
trap end EXIT
cp "$table" "$work/old"

lib=third_party/tls-client
from=$(git -C $lib rev-parse --short HEAD)
git -C $lib fetch --quiet --tags origin
git -C $lib remote set-head origin --auto >/dev/null
git -C $lib checkout --quiet --detach "${1:-origin/HEAD}"
to=$(git -C $lib rev-parse --short HEAD)
echo "tls-client: $from -> $to"
# utls and fhttp in the versions this tls-client asks for.
(cd tools/profiles && go mod tidy)
python3 tools/profiles/versions.py
tools/profiles/generate.sh
echo
python3 tools/profiles/changes.py "$work/old" "$table"
echo
blood test pkg/profile pkg/tls12 pkg/netio
blood build tls12.probe.main -o "$work/probe"
echo 'Holding every hello against tls-client:'
python3 tools/profiles/compare.py "$work/probe"
done=1
printf '\nAll passed. Look at the changes above, then:\n  git add %s\n  git commit -m "Update browser profiles to tls-client %s"\n' "$paths" "$to"
