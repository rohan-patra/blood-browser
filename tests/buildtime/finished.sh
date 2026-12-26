#!/bin/sh
# `./install.sh --from DIR`, the finished program: it installs NOTICES.txt beside it, checked against SHA256SUMS like
# the program, and uninstall removes both. A release without the notices, or with notices that don't match, installs
# nothing. Local only: a stand-in program in a made-up release directory.
set -eu
case "$(uname -s) $(uname -m)" in
    'Linux x86_64') asset=blood-browser-linux-x64.gz; grep -qw avx2 /proc/cpuinfo || exit 0 ;;
    'Linux aarch64'|'Linux arm64') asset=blood-browser-linux-arm64.gz; grep -qw asimddp /proc/cpuinfo || exit 0 ;;
    *) exit 0 ;;
esac
src=$(pwd)
dir=$(mktemp -d)
trap 'rm -rf "$dir"' EXIT
export HOME=$dir PREFIX="$dir/pre fix"
rel=$dir/release
mkdir -p "$rel"
printf '%s\n' '#!/bin/sh' 'echo "blood-browser 0.0.0"' | gzip >"$rel/$asset"
printf 'The notices\n' >"$rel/NOTICES.txt"
(cd "$rel" && sha256sum "$asset" NOTICES.txt >SHA256SUMS)
install() { sh "$src/install.sh" --from "$1" >"$dir/out" 2>&1; }
notices=$PREFIX/share/doc/blood-browser/NOTICES.txt

install "$rel" || { cat "$dir/out"; exit 1; }
test "$("$PREFIX/bin/blood-browser" version)" = 'blood-browser 0.0.0'
cmp "$rel/NOTICES.txt" "$notices" || { echo 'NOTICES.txt was not installed'; cat "$dir/out"; exit 1; }
grep -qF "$notices" "$dir/out" || { echo 'the installer did not say where the notices are'; cat "$dir/out"; exit 1; }
sh "$src/install.sh" uninstall >"$dir/out" 2>&1
test ! -e "$PREFIX/bin/blood-browser" && test ! -e "$notices" || { echo 'uninstall left files'; exit 1; }

# Notices that don't match their sum: nothing installed.
printf 'Other notices\n' >"$rel/NOTICES.txt"
if install "$rel"; then echo 'installed notices that do not match'; exit 1; fi
grep -q "NOTICES.txt doesn't match its SHA-256" "$dir/out" || { cat "$dir/out"; exit 1; }
test ! -e "$PREFIX/bin/blood-browser" && test ! -e "$notices"

# No notices at all: nothing installed.
rm "$rel/NOTICES.txt"
if install "$rel"; then echo 'installed without notices'; exit 1; fi
test ! -e "$PREFIX/bin/blood-browser" && test ! -e "$notices"
echo 'installer notices ok'
