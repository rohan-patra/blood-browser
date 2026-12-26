#!/bin/sh
# Exercise sync against local branches only, including the union merge driver.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
dir=$(mktemp -d)
trap 'rm -rf "$dir"' EXIT
cd "$dir"
git init -q -b fork
git config user.name 'Sync fixture'
git config user.email 'sync@example.test'
mkdir -p tools/upstream tools/order tools/idl pkg/html
cp "$here/sync.sh" "$here/rename_html.py" tools/upstream/
: >tools/idl/gen.py
order=tools/order/functions.txt
printf '%s\n' 'fork profile' >"$order"
printf '%s\n' 'workspace.blood merge=union' >.gitattributes
workspace() { printf 'Workspace {\n    toolchain: "%s"\n}\n' "$1" >workspace.blood; }
workspace 0.0.21
git add .
git commit -qm base
git branch original
git remote add upstream .
export UPSTREAM_REF=refs/heads/original
sync() { sh tools/upstream/sync.sh "$@" >report 2>&1; }
refused() {
    reason=$1; shift
    if sync "$@"; then echo 'Expected sync to stop' >&2; exit 1; fi
    grep -F "$reason" report
}
sync --check
grep -F 'No conflicts' report
# The dry run must inspect parser references in the current checkout.
printf '%s\n' 'namespace html' >pkg/html/new.blood
git add pkg/html/new.blood
refused 'pkg/html/new.blood' --check
git reset -q HEAD -- pkg/html/new.blood
# Keep the profiled list whether upstream's edit merges cleanly or conflicts.
for version in first second; do
    git checkout -q original
    printf 'original profile %s\n' "$version" >"$order"
    git commit -qam "original profile $version"
    git checkout -q fork
    sync --check
    grep -F 'record it again after merging' report
    if test "$version" = second; then
        grep -Fx "Merging $UPSTREAM_REF conflicts in these files:" report
        grep -F "$order (kept from the fork)" report
    fi
    sync
    grep -F 'record it again after merging' report
    test "$(git show "HEAD:$order")" = 'fork profile'
done
workspace 0.0.23
git commit -qam 'fork pin'
git checkout -q original
workspace 0.0.24
git commit -qam 'original pin'
git checkout -q fork
refused 'exactly one toolchain pin (found 2)' --check
git merge -q --no-ff --no-commit original
refused 'exactly one toolchain pin (found 2)' --continue
# A missing pin also fails clearly.
printf '%s\n' 'Workspace {}' >workspace.blood
refused 'exactly one toolchain pin (found 0)' --continue
echo 'upstream sync checks passed'
