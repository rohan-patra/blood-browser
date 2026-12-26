#!/bin/sh
# `./install.sh build` makes the browser profiles again, but never writes over edits to them that aren't
# committed: it stops and says why, and KEEP_PROFILES=1 builds with them as they are. Files that are
# committed, or that already are what the generator gives, build as before. Local only: a made-up
# repository, stand-ins for Blood and Go, and the real tools/profiles/generate.sh.
set -eu
test "$(uname -s)" = Linux || exit 0
src=$(pwd)
dir=$(mktemp -d)
trap 'rm -rf "$dir"' EXIT
export HOME=$dir PREFIX="$dir/prefix" BUILD_ANYWAY=1 XDG_CACHE_HOME="$dir/cache"
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.test GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@example.test
export GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null
export GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=protocol.file.allow GIT_CONFIG_VALUE_0=always
unset BLOOD_QUERY_V2_COLD BLOOD_OBJ_CACHE BLOOD_DB BLOOD_CACHE_DIR KEEP_PROFILES
bin="$HOME/.blood/bin"
mkdir -p "$bin"
cat >"$bin/blood" <<'STUB'
#!/bin/sh
set -eu
case "$1" in
    --version) echo "blood 0.0.23 (mode test)" ;;
    pkg) test "$2" = fetch ;;
    build) printf '#!/bin/sh\necho "blood-browser 0.0.0"\n' >"$4" ;;
    *) exit 88 ;;
esac
STUB
# `go run . TABLE DOC VERSIONS`: a table that names the tls-client commit.
cat >"$bin/go" <<'STUB'
#!/bin/sh
test "$1 $2" = 'run .' || exit 0
rev=$(git -C ../../third_party/tls-client rev-parse HEAD)
printf 'priv fn chrome_150() -> Profile {\n    %s\n}\n' "$rev" >"$3"
echo "$rev" >"$4"
echo "$rev" >"$5"
STUB
printf '%s\n' '#!/bin/sh' 'exit 1' >"$bin/curl"
chmod +x "$bin"/*
export PATH="$bin:$PATH"
q() { git "$@" >/dev/null 2>&1; }

q init -q -b main "$dir/lib"
echo 'module lib' >"$dir/lib/go.mod"
q -C "$dir/lib" add go.mod && q -C "$dir/lib" commit -m one
old=$(git -C "$dir/lib" rev-parse HEAD)
echo 'module lib // two' >"$dir/lib/go.mod"
q -C "$dir/lib" commit -am two
new=$(git -C "$dir/lib" rev-parse HEAD)

repo=$dir/repo
q init -q -b main "$repo"
cp "$src/install.sh" "$src/workspace.blood" "$repo/"
mkdir -p "$repo/tools/profiles" "$repo/pkg/profile" "$repo/docs"
cp "$src/tools/profiles/generate.sh" "$src/tools/profiles/replace.sh" "$repo/tools/profiles/"
q -C "$dir/lib" checkout -q "$old"
q -C "$repo" submodule add "$dir/lib" third_party/tls-client
: >"$repo/pkg/profile/table.blood"; : >"$repo/pkg/profile/versions.blood"; : >"$repo/docs/PROFILES.md"
(cd "$repo" && tools/profiles/generate.sh >/dev/null)
q -C "$repo" add -A && q -C "$repo" commit -m first
table=$repo/pkg/profile/table.blood
build() { (cd "$repo" && ./install.sh build) >"$dir/out" 2>&1; }

# Unedited files and a moved submodule: made again.
q -C "$repo/third_party/tls-client" checkout -q "$new"
build || { cat "$dir/out"; exit 1; }
grep -q "$new" "$table" || { echo 'the table was not made again'; exit 1; }
"$PREFIX/bin/blood-browser" >/dev/null

# The same files, not committed: they already are what the generator gives, so the build goes on.
build || { cat "$dir/out"; exit 1; }

# A hand edit that isn't committed: kept, and the build stops and says how to go on.
q -C "$repo" checkout -- pkg docs
echo '// mine' >>"$table"
rm "$PREFIX/bin/blood-browser"
if build; then echo 'built over a hand edit to the table'; exit 1; fi
grep -q "edits that aren't committed.*pkg/profile/table.blood" "$dir/out" || { cat "$dir/out"; exit 1; }
grep -q 'KEEP_PROFILES=1' "$dir/out" || { cat "$dir/out"; exit 1; }
grep -q '// mine' "$table" || { echo 'the hand edit was lost'; exit 1; }
grep -q "$old" "$table" || { echo 'the table changed'; exit 1; }
test ! -e "$PREFIX/bin/blood-browser"

# KEEP_PROFILES=1: built with the edit as it is.
(cd "$repo" && KEEP_PROFILES=1 ./install.sh build) >"$dir/out" 2>&1 || { cat "$dir/out"; exit 1; }
grep -q '// mine' "$table" && grep -q "$old" "$table" || { echo 'KEEP_PROFILES changed the table'; exit 1; }
"$PREFIX/bin/blood-browser" >/dev/null

# The edit committed: made again, as Git still has it.
q -C "$repo" commit -qam 'edit the table'
build || { cat "$dir/out"; exit 1; }
grep -q "$new" "$table" || { echo 'the committed table was not made again'; exit 1; }
echo 'installer profiles ok'
