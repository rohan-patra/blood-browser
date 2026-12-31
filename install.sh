#!/bin/sh
# Blood Browser in one step: fetches the finished program, checks it and puts it in ~/.local/bin.
#
#   ./install.sh [install|build|doctor|update|uninstall] [--prefix DIR] [--version TAG] [--from DIR] [--update-mode auto|prompt|off]
#
#   install     the finished program for Linux (x86-64, Arm64) or an Apple silicon Mac (default). No checkout, compiler or administrator
#   build       compile it from this checkout: Linux and macOS, about 20 GB of memory, 5 to 20 minutes
#   toolchain   install the pinned verified Blood toolchain and fetch packages
#   doctor      say what building would still need
#   update      install the newest version again; with `build` before it, pull and compile
#   uninstall   remove the program
set -eu
repo=rohan-patra/blood-browser
usage() { sed -n '4,10p' "$0" 2>/dev/null | sed 's/^# \{0,1\}//' >&2 || :; exit 2; }
if test "$(id -u)" = 0; then prefix=${PREFIX:-/usr/local}; else prefix=${PREFIX:-"${HOME:-}/.local"}; fi
action=install release=latest from= mode=
while test $# -gt 0; do
    case $1 in
        install|build|toolchain|doctor|uninstall) action=$1 ;;
        update) if test "$action" = build; then action=update-build; fi ;;
        --prefix|--version|--from|--update-mode) test $# -ge 2 || usage
            case $1 in --prefix) prefix=$2 ;; --version) release=$2 ;; --from) from=${2:?} ;; --update-mode) case $2 in auto|prompt|off) mode=$2 ;; *) usage ;; esac ;; esac; shift ;;
        *) usage ;;
    esac
    shift
done
test -n "$prefix" || usage
case "$prefix" in /*) ;; *) prefix=$PWD/$prefix ;; esac
case "$from" in ''|/*) ;; *) from=$PWD/$from ;; esac
# Pins and local artifacts never follow latest. Building clears the receipt.
if test "$release" != latest || test -n "$from"; then mode=off; fi
dest=$prefix/bin/blood-browser
# The licences and notices of the code in the finished program, as install.ps1 and the npm package carry them.
notices=$prefix/share/doc/blood-browser/NOTICES.txt
work=
stage=
staged_notices=
receipt=$prefix/bin/.blood-browser-installer
receipt_stage=
receipt_digest=
trap 'test -z "$work" || rm -rf "$work"; rm -f ${stage:+"$stage"} ${staged_notices:+"$staged_notices"} ${receipt_stage:+"$receipt_stage"}' EXIT

place() { # FILE [NOTICES]: into the prefix. Both are written beside their places first, so a failure replaces nothing.
    nothing() { echo "$1 Nothing was replaced." >&2; exit 1; }
    mkdir -p "$prefix/bin" || nothing "Can't make $prefix/bin."
    test ! -d "$dest" || nothing "$dest is a directory."
    stage=$(mktemp "$dest.XXXXXXXX") || nothing "Can't write in $prefix/bin."
    { cat "$1" >"$stage" && chmod 755 "$stage"; } || nothing "Can't write $stage."
    "$stage" version >/dev/null || nothing "The program doesn't start on this machine."
    if test -n "${2:-}"; then
        mkdir -p "$(dirname "$notices")" || nothing "Can't make $(dirname "$notices")."
        test ! -d "$notices" || nothing "$notices is a directory."
        staged_notices=$(mktemp "$notices.XXXXXXXX") || nothing "Can't write in $(dirname "$notices")."
        { cat "$2" >"$staged_notices" && chmod 644 "$staged_notices"; } || nothing "Can't write $staged_notices."
    fi
    if test -n "$receipt_digest"; then
        receipt_stage=$(mktemp "$prefix/bin/.blood-browser-installer.XXXXXXXX")
        printf '%s %s\n' "$mode" "$receipt_digest" >"$receipt_stage"
        chmod 644 "$receipt_stage"
        test ! -d "$receipt"
    fi
    if test -n "$staged_notices"; then
        # The notices first: if the program can't follow, the one installed before still runs.
        mv -f "$staged_notices" "$notices" || nothing "Can't replace $notices."
        staged_notices=
    fi
    mv -f "$stage" "$dest" || { echo "Can't replace $dest; the program installed before is still there." >&2; exit 1; }
    if test -n "$receipt_stage"; then
        mv -f "$receipt_stage" "$receipt"
        receipt_stage=
        receipt_digest=
    fi
    stage=
    echo "Installed $("$dest" version): $dest"
    test -z "${2:-}" || echo "Licences and notices: $notices"
}
on_path() { # new terminals find it; this one needs the printed line
    case ":$PATH:" in *":$prefix/bin:"*) return ;; esac
    # Keep the directory literal when the next shell reads the command.
    quoted=$(printf '%s\n' "$prefix/bin" | sed "s/'/'\\\\''/g")
    line="export PATH='$quoted':\"\$PATH\""
    case ${SHELL:-} in */zsh) rc=$HOME/.zshrc ;; */bash) rc=$HOME/.bashrc ;; *) rc= ;; esac
    if test -n "$rc" && test "$prefix" = "$HOME/.local" && ! grep -qsF -e "$prefix/bin" -e "$line" "$rc"; then
        printf '\n# Blood Browser\n%s\n' "$line" >>"$rc"
        echo "Added $prefix/bin to PATH in $rc. For this terminal, run:"
    else
        echo "To find it, run:"
    fi
    printf '  %s\n' "$line"
}

unreleased() { # GitHub sends releases/latest to the newest tag, or to the empty list when there is none
    to=$(curl -sS --proto '=https' --max-time 60 -o /dev/null -w '%{redirect_url}' "https://github.com/$repo/releases/latest") || return 0
    case $to in */releases/tag/*) return 0 ;; esac
    case $0 in *install.sh) test -f "$(dirname "$0")/workspace.blood" && in_checkout=1 ;; esac
    if test -n "${in_checkout:-}"; then how="  $0 build"
    else how="  git clone --recurse-submodules https://github.com/$repo
  cd blood-browser && ./install.sh build"; fi
    printf '%s\n' "$repo has no releases yet, so there is no finished program to download. Nothing was installed." \
        "Build it from source instead (about 20 GB of memory, 5 to 20 minutes):" "$how" >&2
    exit 1
}
finished() {
    no() { echo "There is no finished program for this machine: $1. Source builds for unsupported CPUs have not been verified." >&2; exit 1; }
    case "$(uname -s) $(uname -m)" in
        'Linux x86_64') asset=blood-browser-linux-x64.gz
            grep -qw avx2 /proc/cpuinfo || no 'the processor has no AVX2' ;;
        'Linux aarch64'|'Linux arm64') asset=blood-browser-linux-arm64.gz
            grep -qw asimddp /proc/cpuinfo || no 'the processor has no dot-product instructions (Armv8.2)' ;;
        'Darwin arm64') asset=blood-browser-macos-arm64.gz
            test "$(sw_vers -productVersion | cut -d. -f1)" -ge 15 || no "it needs macOS 15 or later, this is $(sw_vers -productVersion)" ;;
        'Darwin x86_64') no 'the Mac program needs Apple silicon' ;;
        *) no "there are programs for Linux on x86-64 and Arm64 and for macOS on Apple silicon, this is $(uname -s) on $(uname -m)" ;;
    esac
    if test "$(uname -s)" = Linux; then
        glibc=$(getconf GNU_LIBC_VERSION 2>/dev/null | sed 's/glibc //')
        test -n "$glibc" || no 'it needs glibc'
        test "$(printf '%s\n2.28\n' "$glibc" | sort -V | head -1)" = 2.28 ||
            no "it needs glibc 2.28 or later (Ubuntu 20.04, Debian 10, RHEL 8, Amazon Linux 2023), this is $glibc"
    fi
    work=$(mktemp -d "${TMPDIR:-/tmp}/blood-browser.XXXXXXXX")
    if test -n "$from"; then
        cp "$from/$asset" "$from/SHA256SUMS" "$from/NOTICES.txt" "$work/"
    else
        command -v curl >/dev/null || { echo 'Missing curl.' >&2; exit 1; }
        case $release in latest) at=latest/download ;; *) at=download/$release ;; esac
        for name in SHA256SUMS "$asset" NOTICES.txt; do
            curl -qfsSL --proto '=https' --proto-redir '=https' --retry 2 --max-time 300 -o "$work/$name" \
                "https://github.com/$repo/releases/$at/$name" || { test "$name" != SHA256SUMS || unreleased; echo "Can't download $name." >&2; exit 1; }
        done
    fi
    if command -v sha256sum >/dev/null; then sum=sha256sum; else sum='shasum -a 256'; fi
    digest() { $sum <"$1" | awk '{print $1}'; }
    for name in "$asset" NOTICES.txt; do
        hash=$(digest "$work/$name")
        test "${#hash}" = 64 && grep -Fx "$hash  $name" "$work/SHA256SUMS" >/dev/null ||
            { echo "$name doesn't match its SHA-256. Nothing was installed." >&2; exit 1; }
    done
    gunzip -c "$work/$asset" >"$work/blood-browser"
    receipt_digest=$(digest "$work/blood-browser")
    test "${#receipt_digest}" = 64
    if test -z "$mode"; then
        mode=prompt
        if test -f "$receipt" && test ! -L "$receipt" && test -f "$dest" && test ! -L "$dest"; then
            previous=$(cat "$receipt")
            case $previous in
                'off '*) mode=off ;;
                'auto '*) if test "$previous" = "auto $(digest "$dest")"; then mode=auto; fi ;;
            esac
        fi
    fi
    place "$work/blood-browser" "$work/NOTICES.txt"
    on_path
    if test "$(uname -s)" = Linux && test -z "$(find /usr/share/fonts /usr/local/share/fonts "${HOME:-/nonexistent}/.fonts" "${HOME:-/nonexistent}/.local/share/fonts" \
        -type f \( -iname '*.ttf' -o -iname '*.otf' -o -iname '*.ttc' \) -print 2>/dev/null | head -1)"; then
        echo "No system fonts found: text uses the one built in. Better, on Debian and Ubuntu: apt-get install fonts-liberation fonts-noto-color-emoji"
    fi
}

case $action in
    uninstall)
        rm -f "$dest" "$notices" "$receipt" "$receipt.check" "$receipt.check.lock"
        rmdir "$(dirname "$notices")" 2>/dev/null || :
        echo "Removed $dest and its notices; Blood and user data were not touched."
        exit ;;
    install) finished; exit ;;
esac
# From here on: building from a checkout. Never run as root just to install in ~/.local.
cd "$(dirname "$0")"
test -f workspace.blood || { echo 'Building needs a checkout of the repository.' >&2; exit 1; }
if test "$action" = update-build; then
    # lines: names that end in NUL, one on each line. Without -z Git quotes names that aren't plain ASCII.
    lines() { LC_ALL=C tr '\n\000' '\001\n'; }
    # in_way LIB COMMIT: files Git ignores in LIB that checking out COMMIT would write over (Git replaces them silently).
    in_way() {
        { git -C "$1" ls-tree -r -z --name-only "$2" | lines | LC_ALL=C sed 's/^/T /'; git -C "$1" ls-files -z --others --ignored --exclude-standard | lines | LC_ALL=C sed 's/^/I /'; } |
            LC_ALL=C awk '$1 == "T" { p = substr($0, 3); t[p] = 1; while ((i = match(p, /\/[^\/]*$/)) > 0) { p = substr(p, 1, i - 1); d[p] = 1 }; next }
                { p = substr($0, 3); sub(/\/$/, "", p); hit = (p in t) || (p in d); q = p
                  while (!hit && (i = match(q, /\/[^\/]*$/)) > 0) { q = substr(q, 1, i - 1); hit = q in t }
                  if (hit) print p }'
    }
    # Re-read the installer and pins after advancing the checked-out branch. The profile table is made from the
    # tls-client submodule, so it has to move to the commit the pulled tree records, but never over local work.
    # Both checkouts are checked before either changes, and a submodule that goes back says so.
    lib=third_party/tls-client
    git fetch --quiet || { echo "Fetching failed, so nothing was changed." >&2; exit 1; }
    up=$(git rev-parse --verify --quiet '@{u}') ||
        { echo "This branch follows no remote branch, so there is nothing to update from. Nothing was changed." >&2; exit 1; }
    if ! git merge-base --is-ancestor HEAD "$up"; then
        echo "This branch has commits that $(git rev-parse --abbrev-ref '@{u}') doesn't, and update only fast-forwards, so nothing was changed. Fix: merge or rebase it yourself, then run ./install.sh build." >&2
        exit 1
    fi
    move=
    if test -e "$lib/.git"; then
        if test -n "$(git -C "$lib" status --porcelain --untracked-files=normal)"; then
            echo "$lib has changes that aren't committed in this checkout, so nothing was pulled. Fix: commit or undo them, then run this again." >&2
            exit 1
        fi
        cur=$(git -C "$lib" rev-parse HEAD)
        if ! git diff --quiet HEAD -- "$lib"; then
            echo "$lib is at $(git -C "$lib" rev-parse --short HEAD), not at $(git rev-parse --short HEAD:"$lib"), the commit this checkout records, so nothing was pulled. Fix: git submodule update $lib to go back to the recorded commit, or commit it to keep yours, then run this again." >&2
            exit 1
        fi
        next=$(git rev-parse --verify --quiet "$up:$lib") || next=$cur
        if test "$next" != "$cur"; then
            # The commit has to be here before the branch moves: git fetch may not fetch submodules
            # (fetch.recurseSubmodules=false), and the pulled tree may name another URL.
            have() { git -C "$lib" cat-file -e "$next^{commit}" 2>/dev/null; }
            have || git -C "$lib" fetch --quiet origin 2>/dev/null || :
            have || git -C "$lib" fetch --quiet origin "$next" 2>/dev/null || :
            url=$(git config --blob "$up:.gitmodules" "submodule.$lib.url" 2>/dev/null) || url=
            case $url in /*|*://*) have || git -C "$lib" fetch --quiet "$url" "$next" 2>/dev/null || : ;; esac
            if ! have; then
                echo "$lib has no commit $next, which the pulled tree records, and it couldn't be fetched, so nothing was changed. Fix: check the network and the submodule's remote (git -C $lib remote -v), then run this again." >&2
                exit 1
            fi
            from=$(git -C "$lib" rev-parse --short "$cur")
            to=$(git -C "$lib" rev-parse --short "$next" 2>/dev/null || echo "$next")
            way=$(in_way "$lib" "$next")
            if test -n "$way"; then
                echo "$lib has files that Git ignores where $to, the commit the pulled tree records, has files of its own, so they would be written over: $(echo $way). Nothing was changed. Fix: move them away, then run this again." >&2
                exit 1
            fi
            if git -C "$lib" merge-base --is-ancestor "$cur" "$next" 2>/dev/null; then :
            elif git -C "$lib" merge-base --is-ancestor "$next" "$cur" 2>/dev/null; then
                move="$lib goes back from $from to $to, the commit the pulled tree records and was tested with."
            else
                move="$lib moves from $from to $to, which doesn't descend from it: the commit the pulled tree records."
            fi
        fi
    fi
    git merge --ff-only --quiet "$up" || { echo "Git couldn't fast-forward (see above), so nothing was changed." >&2; exit 1; }
    test -z "$move" || echo "$move"
    if test -e "$lib/.git"; then git submodule sync --quiet -- "$lib" && git submodule update --quiet -- "$lib"; fi
    exec ./install.sh build --prefix "$prefix"
fi
version=$(sed -n 's/.*toolchain: "\([0-9.]*\)".*/\1/p' workspace.blood)
test "$version" = 0.0.23 || { echo "update the pinned installer digest for Blood $version" >&2; exit 1; }
export PATH="$HOME/.blood/bin:$PATH"

# GNU timeout is not installed on stock macOS.
bounded() {
    seconds=$1; shift
    if command -v timeout >/dev/null; then timeout "$seconds" "$@"
    elif command -v gtimeout >/dev/null; then gtimeout "$seconds" "$@"
    else "$@"
    fi
}
missing=0
need() { echo "Missing $1. Fix: $2" >&2; missing=1; }
os=$(uname -s)
case "$os $(uname -m)" in
    'Darwin arm64')
        test "$(sw_vers -productVersion | cut -d. -f1)" -ge 15 || need 'macOS 15+' 'sudo softwareupdate --install --all'
        build_fix='xcode-select --install'
        font_fix='open -a "Font Book"  # Settings > Advanced > Reset Fonts'
        cert_fix='sudo softwareupdate --install --all'
        set -- /System/Library/Fonts /Library/Fonts "$HOME/Library/Fonts"
        test -s /System/Library/Keychains/SystemRootCertificates.keychain || need 'root Keychain' "$cert_fix" ;;
    'Linux x86_64'|'Linux aarch64')
        build_fix='sudo apt-get install clang-18 lld-18 curl git ca-certificates'
        font_fix='sudo apt-get install fonts-liberation'
        cert_fix='sudo apt-get install --reinstall ca-certificates'
        if test -f /etc/fedora-release; then
            build_fix='sudo dnf install clang lld curl git ca-certificates tar gzip findutils'
            font_fix='sudo dnf install liberation-fonts-all'
            cert_fix='sudo dnf reinstall ca-certificates'
        elif grep -qs '^VERSION_ID="12"$' /etc/os-release; then
            build_fix='sudo apt-get install clang-16 lld-16 curl git ca-certificates'
        elif grep -qs '^VERSION_ID="22.04"$' /etc/os-release; then
            build_fix='sudo apt-get install curl git ca-certificates && sudo sh packaging/jammy-llvm.sh'
        fi
        set -- /usr/share/fonts /usr/local/share/fonts "$HOME/.fonts" "${XDG_DATA_HOME:-$HOME/.local/share}/fonts"
        test -s /etc/ssl/certs/ca-certificates.crt || test -s /etc/pki/tls/certs/ca-bundle.crt ||
            test -s /etc/pki/ca-trust/extracted/pem/tls-ca-bundle.pem || test -s /etc/ssl/cert.pem ||
            need 'CA certificates' "$cert_fix" ;;
    *) echo "Unsupported platform: $(uname -sm)" >&2; exit 1 ;;
esac
for tool in git curl tar gzip; do command -v "$tool" >/dev/null || need "$tool" "$build_fix"; done
# Debian ships versioned tools without an unversioned clang.
compiler=
for cc in ${BLOOD_CC:+"$BLOOD_CC"} clang clang-22 clang-21 clang-20 clang-19 clang-18 clang-17 clang-16; do
    if command -v "$cc" >/dev/null; then
        major=$("$cc" --version 2>/dev/null | sed -n 's/.*clang version \([0-9]*\).*/\1/p' | head -1)
        if test "${major:-0}" -ge 16; then compiler=$(command -v "$cc"); break; fi
    fi
    test -z "${BLOOD_CC:-}" || break
done
if test -n "$compiler"; then
    export BLOOD_CC="$compiler"
    echo "Clang $major: $BLOOD_CC"
    # Links what ordinary use calls together: a page process maps far less of the program (tools/order).
    if test "$(uname -s)" = Linux && test -x tools/order/clang; then
        "$BLOOD_CC" -fuse-ld=lld -Wl,--version >/dev/null 2>&1 ||
            echo "Without lld the browser works the same but each page process takes more memory. To get it: install the package lld."
        export ORDER_CLANG="$BLOOD_CC" BLOOD_CC="$PWD/tools/order/clang" BLOOD_DIRECT_LD=0
    fi
else
    need 'Clang 16+' "$build_fix"
fi
# Fonts aren't required for a build (e.g. the build stage of a container).
fonts=$(find "$@" -type f \( -iname '*.ttf' -o -iname '*.otf' -o -iname '*.ttc' -o -iname '*.otc' -o -iname '*.dfont' \) -print 2>/dev/null | head -1)
if test -z "$fonts"; then
    echo "No system fonts found. Fix: $font_fix" >&2
    if test "$action" = doctor; then missing=1; fi
elif test "$action" = doctor && test "$os" = Linux && ! find "$@" -iname 'LiberationSans-Regular.*' -print 2>/dev/null | grep -q .; then
    # Pages render with any font, but four text layout tests measure this one.
    need 'the Liberation fonts (the tests need them)' "$font_fix"
fi
if test "$action" = doctor; then
    if ! blood --version 2>/dev/null | grep -Fq "blood $version "; then echo "Blood $version will be installed by ./install.sh build"; fi
    if test "$missing" = 0; then echo "Build prerequisites, system fonts and certificate store found."; fi
    exit "$missing"
fi
test "$missing" = 0 || exit 1

work=$(mktemp -d "${TMPDIR:-/tmp}/blood-browser.XXXXXXXX")
if ! blood --version 2>/dev/null | grep -Fq "blood $version "; then
    curl -qfsSL --proto '=https' --proto-redir '=https' --retry 3 --max-time 60 -o "$work/install" \
        "https://raw.githubusercontent.com/anomalyco/blood/v$version/tools/install/install.sh"
    (
        cd "$work"
        echo 'efcfc001edd1fe2ca77705a0efbed7b780ce7efc7516ed6d64ec13699e1c6fc3  install' >digest
        if command -v sha256sum >/dev/null; then sha256sum -c digest; else shasum -a 256 -c digest; fi
    )
    bounded 600 sh "$work/install" --version "$version"
fi
blood --version | grep -F "blood $version "
bounded 300 blood pkg fetch
if test "$action" = toolchain; then
    exit 0
fi
warm_blood_store() {
    cache=$HOME/.cache/blood
    case ${XDG_CACHE_HOME:-} in /*) cache=$XDG_CACHE_HOME/blood ;; esac
    case ${BLOOD_CACHE_DIR:-} in /*) cache=$BLOOD_CACHE_DIR ;; esac
    root=$(pwd -P)
    # Blood 0.0.23 names its default workspace store by a hash. Use its
    # checkout marker instead of reproducing the hash or guessing a slot.
    for ws in "$cache"/v1/ws/*; do
        store=$ws/f36
        test -d "$store/k2-objects" && test -f "$store/k2-cache/checkout-root.main" &&
            test -f "$ws/origin" || continue
        grep -Fxq -- "$root" "$store/k2-cache/checkout-root.main" 2>/dev/null || continue
        if grep -Fq '"slot":null' "$ws/origin" 2>/dev/null; then return 0; fi
    done
    return 1
}
# The disposable recipe helps a fresh Linux build with at least eight CPUs.
# Let Blood reuse a warmed default store and respect explicit cache choices.
if test -z "${BLOOD_QUERY_V2_COLD+x}" && test -z "${BLOOD_OBJ_CACHE+x}" &&
    test -z "${BLOOD_DB+x}" && test "$os" = Linux &&
    test "$(nproc 2>/dev/null || echo 1)" -ge 8 && ! warm_blood_store; then
    export BLOOD_QUERY_V2_COLD=1
fi
# The compiler's own peak is about 17 GB, however many threads it has, and the system needs some too. Say so now, not after
# ten minutes, when the kernel ends the build.
if test "$os" = Linux && test -r /proc/meminfo && test -z "${BUILD_ANYWAY:-}"; then
    have=$(awk '/^(MemTotal|SwapTotal):/ { n += $2 } END { print int(n / 1048576 + 0.5) }' /proc/meminfo)
    if test "$have" -lt 20; then
        echo "Building takes about 17 GB, so memory and swap together should be 20 GB or more; this machine has $have GB." >&2
        echo "Add swap, for example: sudo fallocate -l 16G /swapfile && sudo chmod 600 /swapfile && sudo mkswap /swapfile && sudo swapon /swapfile" >&2
        echo "BUILD_ANYWAY=1 builds all the same." >&2
        exit 1
    fi
fi
# Browser profiles come from the tls-client submodule. The table in the repository was made the same way, so a
# checkout without the submodule, or a machine without Go, builds the same program.
# Hand edits to them that aren't committed stop the build instead of being written over.
if test -n "${KEEP_PROFILES:-}"; then echo 'Using the browser profiles as they are (KEEP_PROFILES).'
elif command -v go >/dev/null && test -f third_party/tls-client/go.mod; then bounded 300 tools/profiles/generate.sh --keep-edits
else echo 'Using the browser profiles in the repository (no Go, or no third_party/tls-client).'
fi
bounded 1800 blood build app.main -o "$work/blood-browser"
rm -f "$receipt"
place "$work/blood-browser"
on_path
