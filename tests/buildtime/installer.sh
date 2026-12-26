#!/bin/sh
# Local preflight and cache selection only. Never fetch tools or install outside the scratch directory.
set -eu
test "$(uname -s)" = Linux || exit 0
dir=$(mktemp -d)
trap 'rm -rf "$dir"' EXIT
cp install.sh workspace.blood "$dir"
cd "$dir"
export HOME=$dir PREFIX="$dir/bin space"
bin="$HOME/.blood/bin"
mkdir -p "$bin"
cat >"$bin/blood" <<'STUB'
#!/bin/sh
set -eu
case "$1" in
    --version) echo "blood 0.0.23 (mode test)" ;;
    pkg) test "$2" = fetch ;;
    build)
        test "$2" = app.main; test "$3" = -o
        printf '#!/bin/sh\nprintf "%%s\\n" "%s"\n' "${BLOOD_QUERY_V2_COLD:-unset}" >"$4" ;;
    *) exit 88 ;;
esac
STUB
printf '%s\n' '#!/bin/sh' 'exit 1' >"$bin/curl"
printf '%s\n' '#!/bin/sh' 'echo "$CPUS"' >"$bin/nproc"
chmod +x "$bin"/*
unset BLOOD_QUERY_V2_COLD BLOOD_OBJ_CACHE BLOOD_DB BLOOD_CACHE_DIR
export XDG_CACHE_HOME="$dir/cache home"
mode() {
    ./install.sh build >/dev/null || return 1
    "$PREFIX/bin/blood-browser"
}
export CPUS=4
test "$(mode)" = unset
test "$(BLOOD_QUERY_V2_COLD=1 mode)" = 1
CPUS=8
test "$(mode)" = 1
test "$(BLOOD_QUERY_V2_COLD=0 mode)" = 0
test "$(BLOOD_OBJ_CACHE=/tmp mode)" = unset
test "$(BLOOD_DB=/tmp mode)" = unset
# The retired checkout-local store must not be mistaken for a warm one.
mkdir -p .blood/store-main/k2-objects
test "$(mode)" = 1
cache="$XDG_CACHE_HOME/blood"
ws="$cache/v1/ws/workspace-key"
store="$ws/f36"
mkdir -p "$store/k2-objects" "$store/k2-cache"
printf '%s\n' '{"slot":null}' >"$ws/origin"
printf '%s\n' '/another/worktree' >"$store/k2-cache/checkout-root.main"
test "$(mode)" = 1
printf '%s\n' "$(pwd -P)" >"$store/k2-cache/checkout-root.main"
printf '%s\n' '{"slot":"other"}' >"$ws/origin"
test "$(mode)" = 1
printf '%s\n' '{"slot":null}' >"$ws/origin"
test "$(mode)" = unset
test "$(BLOOD_CACHE_DIR="$dir/empty" mode)" = 1
test "$(BLOOD_CACHE_DIR="$cache" XDG_CACHE_HOME="$dir/empty" mode)" = unset
test "$(BLOOD_QUERY_V2_COLD=1 mode)" = 1
echo 'installer modes ok'
