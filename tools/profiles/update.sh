#!/bin/sh
# Takes the newest browser profiles from tls-client: writes and tests them in a copy of the checkout, and only
# when all of that passes moves the submodule here and replaces the files. Commits nothing. If it fails or is
# interrupted, the submodule and the tables are as they were.
#
#   tools/profiles/update.sh          the newest commit of tls-client, and Chrome's newest build numbers
#   tools/profiles/update.sh v1.18.1  a tag or commit, with the build numbers in the repository
#   tools/profiles/update.sh --help
#
# Blood comes from PATH, or else from ~/.blood/bin, where ./install.sh toolchain puts the pinned version.
set -eu
usage() { sed -n '6,10p' "$0" | sed 's/^# \{0,1\}//'; }
case ${1:-} in
    -h|--help) usage; exit 0 ;;
    -*) echo "Unknown option $1." >&2; usage >&2; exit 2 ;;
esac
test $# -le 1 || { usage >&2; exit 2; }
cd "$(dirname "$0")/../.."
root=$PWD
lib=third_party/tls-client
table=pkg/profile/table.blood
snapshot=tools/profiles/chrome-versions.json
files="tools/profiles/go.mod tools/profiles/go.sum $snapshot $table pkg/profile/versions.blood docs/PROFILES.md"
paths="$lib $files"
command -v blood >/dev/null || PATH="${HOME:-}/.blood/bin:$PATH"
command -v blood >/dev/null || { echo 'Missing blood, on PATH and in ~/.blood/bin. Fix: ./install.sh toolchain' >&2; exit 1; }
for tool in git go python3; do
    command -v "$tool" >/dev/null || { echo "Missing $tool. Fix: install it, or put it on PATH." >&2; exit 1; }
done
clean() {
    # Else a file that only has a new time can count as changed.
    git update-index -q --refresh >/dev/null || true
    # shellcheck disable=SC2086
    git diff --quiet HEAD -- $paths || { echo "There are changes in: $paths. Fix: commit or undo them first." >&2; exit 1; }
}
clean
test -e $lib/go.mod || git submodule update --init $lib

work=$(mktemp -d "${TMPDIR:-/tmp}/profiles.XXXXXXXX")
stage=$work/stage
. tools/profiles/replace.sh
was=
done=
end() {
    if test -n "$done"; then
        rm -rf "$work"
        return
    fi
    undo_replace
    test -z "$was" || git -C "$root/$lib" checkout --quiet "$was"
    printf '\nThe update stopped; the submodule and the tables are as they were.\nWhat it had made so far is in %s (delete it when done).\n' "$stage" >&2
}
trap end EXIT
trap 'exit 129' HUP
trap 'exit 130' INT
trap 'exit 143' TERM

from=$(git -C $lib rev-parse --short HEAD)
git -C $lib fetch --quiet --tags origin
git -C $lib remote set-head origin --auto >/dev/null
to=$(git -C $lib rev-parse --verify --quiet "${1:-origin/HEAD}^{commit}") ||
    { echo "tls-client has no commit ${1:-origin/HEAD}." >&2; exit 1; }
short=$(git -C $lib rev-parse --short "$to")
echo "tls-client: $from -> $short"

# The copy: what Git knows or would add, and the submodule at the new commit.
mkdir -p "$stage"
{ echo $lib; git ls-files --deleted; } >"$work/skip"
git -c core.quotePath=false ls-files --cached --others --exclude-standard | grep -vxF -f "$work/skip" >"$work/list"
tar -cf "$work/src.tar" --no-recursion -T "$work/list"
tar -xf "$work/src.tar" -C "$stage"
rm "$work/src.tar"
git clone --quiet --no-checkout $lib "$stage/$lib"
git -C "$stage/$lib" checkout --quiet --detach "$to"

cd "$stage"
# utls and fhttp in the versions this tls-client asks for.
(cd tools/profiles && go mod tidy)
test $# -gt 0 || python3 tools/profiles/versions.py
tools/profiles/generate.sh
echo
python3 tools/profiles/changes.py "$root/$table" $table
echo "Chrome builds ($snapshot):"
diff "$root/$snapshot" $snapshot || true
echo
blood test pkg/profile pkg/tls12 pkg/netio
blood build tls12.probe.main -o "$work/probe"
echo 'Holding every hello against tls-client:'
python3 tools/profiles/compare.py "$work/probe"

cd "$root"
clean
was=$(git -C $lib symbolic-ref --quiet --short HEAD || git -C $lib rev-parse HEAD)
git -C $lib checkout --quiet --detach "$to"
changed=
for f in $files; do
    cmp -s "$stage/$f" "$f" || changed="$changed $f"
done
# shellcheck disable=SC2086
test -z "$changed" || replace_all "$stage" "$root" $changed
done=1
printf '\nAll passed. Look at the changes above, then:\n  git add %s\n  git commit -m "Update browser profiles to tls-client %s"\n' "$paths" "$short"
