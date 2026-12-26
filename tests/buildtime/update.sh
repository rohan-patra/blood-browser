#!/bin/sh
# `./install.sh build update` builds what it pulled: the profile table from the tls-client commit the pulled tree
# records, not the one checked out before, and says so when that is an older one. Local changes in the submodule,
# a moved submodule or a branch with commits of its own stop it before anything changes. A clone without
# the submodule builds from the tables in the repository. Local only: made-up repositories, stand-ins for Blood,
# Go and the generator.
set -eu
test "$(uname -s)" = Linux || exit 0
src=$(pwd)
dir=$(mktemp -d)
trap 'rm -rf "$dir"' EXIT
export HOME=$dir PREFIX="$dir/prefix" BUILD_ANYWAY=1 XDG_CACHE_HOME="$dir/cache"
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.test GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@example.test
export GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null
# Submodules from local paths.
export GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=protocol.file.allow GIT_CONFIG_VALUE_0=always
unset BLOOD_QUERY_V2_COLD BLOOD_OBJ_CACHE BLOOD_DB BLOOD_CACHE_DIR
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
printf '%s\n' '#!/bin/sh' 'exit 1' >"$bin/curl"
printf '%s\n' '#!/bin/sh' 'exit 0' >"$bin/go"
chmod +x "$bin"/*
export PATH="$bin:$PATH"
q() { git "$@" >/dev/null 2>&1; }

# tls-client with two commits.
q init -q -b main "$dir/lib"
echo 'module lib' >"$dir/lib/go.mod"
q -C "$dir/lib" add go.mod && q -C "$dir/lib" commit -m one
old=$(git -C "$dir/lib" rev-parse HEAD)
echo 'module lib // two' >"$dir/lib/go.mod"
q -C "$dir/lib" commit -am two
new=$(git -C "$dir/lib" rev-parse HEAD)

# The repository, at the old commit. Its generator writes down the commit it was given.
up=$dir/up
q init -q -b main "$up"
cp "$src/install.sh" "$src/workspace.blood" "$up/"
mkdir -p "$up/tools/profiles"
printf '%s\n' '#!/bin/sh' 'cd "$(dirname "$0")/../.."' 'git -C third_party/tls-client rev-parse HEAD >"$HOME/generated"' \
    >"$up/tools/profiles/generate.sh"
chmod +x "$up/tools/profiles/generate.sh"
q -C "$dir/lib" checkout -q "$old"
q -C "$up" submodule add "$dir/lib" third_party/tls-client
q -C "$up" add -A && q -C "$up" commit -m first
q clone -q --recurse-submodules "$up" "$dir/mine"
q clone -q "$up" "$dir/bare"
q -C "$up/third_party/tls-client" checkout -q "$new"
q -C "$up" commit -qam 'newer profiles'

update() { (cd "$1" && ./install.sh build update) >"$dir/out" 2>&1; }

# A clone with the submodule: the pulled commit, both for the generator and in the checkout.
update "$dir/mine" || { cat "$dir/out"; exit 1; }
test "$(cat "$HOME/generated")" = "$new" || { echo "generated from $(cat "$HOME/generated"), not $new"; exit 1; }
test "$(git -C "$dir/mine/third_party/tls-client" rev-parse HEAD)" = "$new"
test -z "$(git -C "$dir/mine" status --porcelain)"
"$PREFIX/bin/blood-browser" >/dev/null

# Local changes in the submodule: nothing pulled, nothing lost, and a message saying why.
q -C "$up/third_party/tls-client" checkout -q "$old"
q -C "$up" commit -qam 'back again'
echo 'local' >>"$dir/mine/third_party/tls-client/go.mod"
rm "$HOME/generated"
if update "$dir/mine"; then echo 'built over local changes in the submodule'; exit 1; fi
grep -q 'third_party/tls-client has changes' "$dir/out" || { cat "$dir/out"; exit 1; }
grep -q local "$dir/mine/third_party/tls-client/go.mod"
test "$(git -C "$dir/mine" rev-parse HEAD)" != "$(git -C "$up" rev-parse HEAD)"
test ! -e "$HOME/generated"
# A submodule moved without committing it (as tools/profiles/update.sh leaves it) stops it as well.
q -C "$dir/mine/third_party/tls-client" checkout -q -- go.mod
q -C "$dir/mine/third_party/tls-client" checkout -q "$old"
if update "$dir/mine"; then echo 'built over a moved submodule'; exit 1; fi
grep -q 'third_party/tls-client is at .*git submodule update' "$dir/out" || { cat "$dir/out"; exit 1; }
test "$(git -C "$dir/mine/third_party/tls-client" rev-parse HEAD)" = "$old"
# An untracked file in the submodule stops it too.
q -C "$dir/mine" submodule update third_party/tls-client
echo stray >"$dir/mine/third_party/tls-client/stray"
if update "$dir/mine"; then echo 'built over an untracked file in the submodule'; exit 1; fi
grep -q 'third_party/tls-client has changes' "$dir/out" || { cat "$dir/out"; exit 1; }
test -e "$dir/mine/third_party/tls-client/stray"
test "$(git -C "$dir/mine/third_party/tls-client" rev-parse HEAD)" = "$new"
rm "$dir/mine/third_party/tls-client/stray"

# The pulled tree records an older tls-client: it follows, and says so.
update "$dir/mine" || { cat "$dir/out"; exit 1; }
short_old=$(git -C "$dir/lib" rev-parse --short "$old")
short_new=$(git -C "$dir/lib" rev-parse --short "$new")
grep -q "tls-client goes back from $short_new to $short_old" "$dir/out" || { echo 'went back without saying so'; cat "$dir/out"; exit 1; }
test "$(git -C "$dir/mine/third_party/tls-client" rev-parse HEAD)" = "$old"
test "$(cat "$HOME/generated")" = "$old"
rm "$HOME/generated"

# A branch with commits of its own: refused before anything changes.
echo mine >"$dir/mine/local"
q -C "$dir/mine" add local && q -C "$dir/mine" commit -m local
here=$(git -C "$dir/mine" rev-parse HEAD)
q -C "$up/third_party/tls-client" checkout -q "$new"
q -C "$up" commit -qam 'forward again'
if update "$dir/mine"; then echo 'built a branch that diverged'; exit 1; fi
grep -q 'update only fast-forwards, so nothing was changed' "$dir/out" || { cat "$dir/out"; exit 1; }
test "$(git -C "$dir/mine" rev-parse HEAD)" = "$here"
test "$(git -C "$dir/mine/third_party/tls-client" rev-parse HEAD)" = "$old"
test ! -e "$HOME/generated"

# A clone without the submodule: the tables in the repository, and no submodule fetched.
update "$dir/bare" || { cat "$dir/out"; exit 1; }
grep -q 'Using the browser profiles in the repository' "$dir/out" || { cat "$dir/out"; exit 1; }
test ! -e "$dir/bare/third_party/tls-client/go.mod"
test ! -e "$HOME/generated"

# The pulled tree records a tls-client commit that can't be fetched, and fetch doesn't recurse into submodules:
# nothing changes, in either checkout.
q clone -q --recurse-submodules "$up" "$dir/third"
q -C "$dir/third" config fetch.recurseSubmodules false
q clone -q "$dir/lib" "$dir/elsewhere"
echo 'module lib // never pushed' >"$dir/elsewhere/go.mod"
q -C "$dir/elsewhere" commit -am ghost
ghost=$(git -C "$dir/elsewhere" rev-parse HEAD)
q -C "$up" update-index --cacheinfo "160000,$ghost,third_party/tls-client"
q -C "$up" commit -qm 'a commit nobody has'
here=$(git -C "$dir/third" rev-parse HEAD)
there=$(git -C "$dir/third/third_party/tls-client" rev-parse HEAD)
if update "$dir/third"; then echo 'built without the recorded tls-client commit'; exit 1; fi
grep -q "has no commit $ghost" "$dir/out" || { cat "$dir/out"; exit 1; }
test "$(git -C "$dir/third" rev-parse HEAD)" = "$here" || { echo 'the branch moved without its tls-client commit'; exit 1; }
test "$(git -C "$dir/third/third_party/tls-client" rev-parse HEAD)" = "$there"
test -z "$(git -C "$dir/third" status --porcelain)"
test ! -e "$HOME/generated"

# A file the submodule ignores where the recorded commit tracks one: refused before anything changes, and kept.
q -C "$dir/lib" checkout -q main
echo notes >"$dir/lib/notes.txt"
q -C "$dir/lib" add notes.txt && q -C "$dir/lib" commit -m notes
notes=$(git -C "$dir/lib" rev-parse HEAD)
q -C "$up" update-index --cacheinfo "160000,$new,third_party/tls-client"
q -C "$up" commit -qm 'the new commit again'
q clone -q --recurse-submodules "$up" "$dir/fourth"
q -C "$up" update-index --cacheinfo "160000,$notes,third_party/tls-client"
q -C "$up" commit -qm 'notes'
echo mine >"$dir/fourth/third_party/tls-client/notes.txt"
echo notes.txt >>"$(git -C "$dir/fourth/third_party/tls-client" rev-parse --absolute-git-dir)/info/exclude"
here=$(git -C "$dir/fourth" rev-parse HEAD)
if update "$dir/fourth"; then echo 'built over an ignored file in the submodule'; exit 1; fi
grep -q 'ignores where .* notes.txt' "$dir/out" || { cat "$dir/out"; exit 1; }
test "$(cat "$dir/fourth/third_party/tls-client/notes.txt")" = mine
test "$(git -C "$dir/fourth" rev-parse HEAD)" = "$here"
test "$(git -C "$dir/fourth/third_party/tls-client" rev-parse HEAD)" = "$new"
# The same with names that Git quotes: a directory where the commit has a file.
rm "$dir/fourth/third_party/tls-client/notes.txt"
mkdir "$dir/fourth/third_party/tls-client/notes.txt"
for name in 'é' 'two words' 'a"b'; do
    echo mine >"$dir/fourth/third_party/tls-client/notes.txt/$name"
    if update "$dir/fourth"; then echo "built over an ignored directory with $name in it"; exit 1; fi
    test "$(cat "$dir/fourth/third_party/tls-client/notes.txt/$name")" = mine
    test "$(git -C "$dir/fourth" rev-parse HEAD)" = "$here"
    rm "$dir/fourth/third_party/tls-client/notes.txt/$name"
done
echo 'installer update ok'
