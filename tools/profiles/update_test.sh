#!/bin/sh
# Tests that a failed or interrupted update changes nothing, and that no file is ever written in place. Uses a
# made-up repository and stand-ins for go and blood, so it needs only Git and Python, and no network.
#
#   tools/profiles/update_test.sh [DIR]    DIR holds the scripts under test (default: beside this one)
set -eu
src=$(cd "${1:-$(dirname "$0")}" && pwd)
base=$(mktemp -d "${TMPDIR:-/tmp}/profiles-test.XXXXXXXX")
trap 'rm -rf "$base"' EXIT
mkdir -p "$base/bin" "$base/tmp"
export TMPDIR="$base/tmp" BASE="$base"
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.test GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@example.test
export GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null

# `go mod tidy` and `go run . TABLE DOC VERSIONS`. FAIL says what goes wrong.
cat >"$base/bin/go" <<'END'
#!/bin/sh
case "$1 $2" in
'mod tidy') echo '// tidied' >>go.mod ;;
'run .')
    rev=$(git -C ../../third_party/tls-client rev-parse HEAD)
    printf 'priv fn chrome_150() -> Profile {\n    %s\n}\n' "$rev" >"$3"
    test "${FAIL:-}" != generator || exit 1
    echo "$rev" >"$4"
    test -z "${5:-}" || cat chrome-versions.json >"$5" ;;
esac
END
cat >"$base/bin/blood" <<'END'
#!/bin/sh
if test "$1" = test; then
    case "${FAIL:-}" in
    tests) exit 1 ;;
    interrupt) kill -TERM $PPID ;;
    kill) kill -KILL $PPID ;;
    esac
else
    for out; do :; done
    : >"$out"
fi
END
# Fails, or interrupts the caller, once the second file is in place.
real_mv=$(command -v mv)
cat >"$base/bin/mv" <<END
#!/bin/sh
$real_mv "\$@" || exit
case "\${FAIL:-}" in
replace-*)
    echo >>"$base/moves"
    if test \$(wc -l <"$base/moves") -eq 2; then
        test "\$FAIL" = replace-fails && exit 1
        kill -TERM \$PPID
    fi ;;
esac
END
chmod +x "$base/bin/go" "$base/bin/blood" "$base/bin/mv"
export PATH="$base/bin:$PATH"

# tls-client: an old commit, which the checkout has, and a newer one.
git init -q "$base/upstream"
cd "$base/upstream"
echo 'module lib' >go.mod
git add go.mod && git commit -qm old
old=$(git rev-parse HEAD)
echo '// more' >>go.mod
git commit -qam new
new=$(git rev-parse HEAD)

git init -q "$base/first"
cd "$base/first"
mkdir -p tools/profiles pkg/profile docs
cp "$src"/*.sh "$src"/versions.py "$src"/changes.py tools/profiles/
: >tools/profiles/compare.py
echo 'module tool' >tools/profiles/go.mod
echo sums >tools/profiles/go.sum
printf '{\n "150": "150.0.1.1"\n}\n' >tools/profiles/chrome-versions.json
echo 'old table' >pkg/profile/table.blood
echo 'old versions' >pkg/profile/versions.blood
echo 'old doc' >docs/PROFILES.md
git -c protocol.file.allow=always submodule --quiet add "$base/upstream" third_party/tls-client
git -C third_party/tls-client checkout -q "$old"
git add -A && git commit -qm start
echo '{"milestones": {"150": {"version": "150.0.2.2"}}}' >"$base/index.json"

fresh() {
    cd "$base"
    rm -rf repo moves
    cp -a first repo
    cd repo
    export CHROME_INDEX_URL="file://$base/index.json"
}
unchanged() {
    state=$(git status --porcelain --untracked-files=all)
    test -z "$state" && test "$(git -C third_party/tls-client rev-parse HEAD)" = "$old" || {
        echo "FAIL $1: the checkout changed"
        echo "$state"
        git -C third_party/tls-client log -1 --format='submodule at %s'
        exit 1
    }
    echo "ok   $1"
}
run() { sh tools/profiles/update.sh "$@" >"$base/log" 2>&1; }
wrong() { echo "FAIL $1"; cat "$base/log"; exit 1; }

for fail in generator tests interrupt kill replace-fails replace-interrupted; do
    fresh
    if (export FAIL=$fail; run); then wrong "$fail: the update claims to have passed"; fi
    unchanged "update: $fail"
done

fresh
# A file that was only touched is no change.
sleep 1; touch pkg/profile/table.blood
run || wrong 'update: the update failed'
test "$(git -C third_party/tls-client rev-parse HEAD)" = "$new" || wrong 'update: the submodule did not move'
grep -q "$new" pkg/profile/table.blood && grep -q 150.0.2.2 tools/profiles/chrome-versions.json &&
    grep -q 150.0.2.2 pkg/profile/versions.blood && grep -q tidied tools/profiles/go.mod || wrong 'update: a file is missing'
test -z "$(git ls-files --others --exclude-standard)" || wrong 'update: left files behind'
echo 'ok   update: passes, and moves everything'

fresh
export CHROME_INDEX_URL="file://$base/no-such-file"
run "$new" || wrong 'a given commit: the update asked for the index'
git diff --quiet -- tools/profiles/chrome-versions.json || wrong 'a given commit: the build numbers changed'
echo 'ok   a given commit: the build numbers in the repository are used'

# An older commit than the one checked out: refused, unless --allow-older says so.
fresh
git -C third_party/tls-client checkout -q "$new"
git commit -qam 'at the new commit'
here=$(git rev-parse HEAD)
if run "$old"; then wrong 'an older commit: went back without --allow-older'; fi
grep -q 'allow-older' "$base/log" || wrong 'an older commit: no message'
test -z "$(git status --porcelain --untracked-files=all)" && test "$(git -C third_party/tls-client rev-parse HEAD)" = "$new" ||
    wrong 'an older commit: the checkout changed'
echo 'ok   an older commit: refused'
run --allow-older "$old" || wrong 'an older commit with --allow-older: failed'
test "$(git -C third_party/tls-client rev-parse HEAD)" = "$old" || wrong 'an older commit with --allow-older: the submodule did not move'
grep -q 'goes back from' "$base/log" || wrong 'an older commit with --allow-older: went back without saying so'
test "$(git rev-parse HEAD)" = "$here"
echo 'ok   an older commit with --allow-older: goes back, and says so'

# An untracked file in the submodule: refused, and kept.
fresh
echo stray >third_party/tls-client/stray
if run "$new"; then wrong 'an untracked file in the submodule: the update went on'; fi
grep -q 'third_party/tls-client has files' "$base/log" || wrong 'an untracked file in the submodule: no message'
test -e third_party/tls-client/stray && test "$(git -C third_party/tls-client rev-parse HEAD)" = "$old" ||
    wrong 'an untracked file in the submodule: the checkout changed'
echo 'ok   an untracked file in the submodule: refused'

fresh
run --help && grep -q 'update.sh v1.18.1' "$base/log" && grep -q -- '--allow-older' "$base/log" || wrong '--help: no usage'
unchanged '--help: prints the usage and changes nothing'
fresh
if run --newest; then wrong 'an unknown option: taken as a commit'; fi
grep -q 'Unknown option --newest' "$base/log" || wrong 'an unknown option: no message'
unchanged 'an unknown option: refused'

# Blood where ./install.sh puts it, when PATH has none.
fresh
mkdir -p "$base/home/.blood/bin" "$base/nopath"
ln -sf "$base/bin/blood" "$base/home/.blood/bin/blood"
for tool in git go python3 sh; do ln -sf "$(command -v $tool)" "$base/nopath/$tool"; done
(PATH="$base/nopath:/usr/bin:/bin" HOME="$base/home"; command -v blood >/dev/null && exit 1; export PATH HOME; run "$new") ||
    wrong 'blood in ~/.blood/bin: not found'
echo 'ok   blood in ~/.blood/bin is found'
fresh
(PATH="$base/nopath:/usr/bin:/bin" HOME="$base/nohome"; command -v blood >/dev/null && exit 0; export PATH HOME
    if run "$new"; then exit 1; fi; grep -q 'Missing blood.*install.sh toolchain' "$base/log") || wrong 'no blood: no clear message'
unchanged 'no blood: says where to get it'

for fail in generator replace-fails replace-interrupted; do
    fresh
    if (export FAIL=$fail; sh tools/profiles/generate.sh >"$base/log" 2>&1); then wrong "generate, $fail: passed"; fi
    unchanged "generate: $fail"
done

# A second name for the old file keeps the old text only if the file was replaced and not written over.
fresh
ln pkg/profile/table.blood "$base/repo.table"
sh tools/profiles/generate.sh >"$base/log" 2>&1 || wrong 'generate: failed'
test "$(cat "$base/repo.table")" = 'old table' || wrong 'generate: wrote over the table in place'
rm "$base/repo.table"
echo 'ok   generate: files are renamed into place'

# --keep-edits (./install.sh build): an edit that isn't committed to a file it would change stops it.
fresh
git -C third_party/tls-client checkout -q "$new"
echo '// mine' >>pkg/profile/table.blood
if sh tools/profiles/generate.sh --keep-edits >"$base/log" 2>&1; then wrong 'generate --keep-edits: wrote over a hand edit'; fi
grep -q "edits that aren't committed.*pkg/profile/table.blood" "$base/log" || wrong 'generate --keep-edits: no message'
test "$(cat pkg/profile/table.blood)" = "$(printf 'old table\n// mine')" && test "$(cat docs/PROFILES.md)" = 'old doc' ||
    wrong 'generate --keep-edits: a file changed'
echo 'ok   generate --keep-edits: a hand edit stops it'
# Unedited files are written; files that already are what it gives are left alone.
git checkout -q -- pkg
sh tools/profiles/generate.sh --keep-edits >"$base/log" 2>&1 || wrong 'generate --keep-edits: failed on unedited files'
grep -q "$new" pkg/profile/table.blood || wrong 'generate --keep-edits: the table was not written'
sh tools/profiles/generate.sh --keep-edits >"$base/log" 2>&1 || wrong 'generate --keep-edits: failed on its own output'
grep -q Current "$base/log" || wrong 'generate --keep-edits: wrote its own output again'
echo 'ok   generate --keep-edits: writes unedited files'
if sh tools/profiles/generate.sh --keep >"$base/log" 2>&1; then wrong 'generate: an unknown option was taken'; fi
grep -q -- '--keep-edits' "$base/log" || wrong 'generate: an unknown option gave no usage'
echo 'ok   generate: an unknown option is refused'

# A file the submodule ignores where the new commit tracks one: refused before anything changes, and kept.
cd "$base/upstream"
echo 'notes' >notes.txt
git add notes.txt && git commit -qm notes
notes=$(git rev-parse HEAD)
fresh
echo mine >third_party/tls-client/notes.txt
echo notes.txt >>"$(git -C third_party/tls-client rev-parse --absolute-git-dir)/info/exclude"
if run "$notes"; then wrong 'an ignored file in the way: the update went on'; fi
grep -q 'ignores where tls-client .* notes.txt' "$base/log" || wrong 'an ignored file in the way: no message'
test "$(cat third_party/tls-client/notes.txt)" = mine && test "$(git -C third_party/tls-client rev-parse HEAD)" = "$old" &&
    test -z "$(git status --porcelain --untracked-files=all)" || wrong 'an ignored file in the way: the checkout changed'
echo 'ok   an ignored file in the submodule, in the way: refused'
rm third_party/tls-client/notes.txt
mkdir third_party/tls-client/notes.txt
echo mine >'third_party/tls-client/notes.txt/é'
if run "$notes"; then wrong 'an ignored directory in the way: the update went on'; fi
grep -q 'ignores where tls-client .* notes.txt/é' "$base/log" || wrong 'an ignored directory in the way: no message'
test "$(cat 'third_party/tls-client/notes.txt/é')" = mine && test "$(git -C third_party/tls-client rev-parse HEAD)" = "$old" || wrong 'an ignored directory in the way: the checkout changed'
echo 'ok   an ignored directory in the submodule, with a name Git quotes: refused'
