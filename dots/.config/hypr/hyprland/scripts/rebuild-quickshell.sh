#!/usr/bin/env bash
# Build the same revision as the distribution package, without a root hook.
set -euo pipefail
repo=${FLASH_IMPULSE_REPO:-"$HOME/Flash-Impulse"}
pkg="$repo/sdata/dist-arch/flash-impulse-quickshell-git"
base="$HOME/.local/lib/flash-impulse"
export PATH="$base:$PATH"
cache="${XDG_CACHE_HOME:-$HOME/.cache}/flash-impulse/build"
mkdir -p "$cache" "$base" "$HOME/.local/bin"
exec 9>"$cache/lock"
flock -n 9 || exit 0
revision=$(sed -n "s/^_commit='\\([0-9a-f]*\\)'$/\\1/p" "$pkg/PKGBUILD")
[[ $revision =~ ^[0-9a-f]{40}$ ]]
if [[ ${1:-} == --install-built ]]; then
    binary=$2
else
    # Snapshot the pinned tree. Never compile a dirty local checkout as a side
    # effect of installing a Qt update.
    mirror="$pkg/quickshell"
    if ! git -C "$mirror" cat-file -e "$revision^{commit}" 2>/dev/null; then
        mirror="$cache/upstream"
        git init --bare -q "$mirror"
        git -C "$mirror" fetch --depth=1 https://git.outfoxxed.me/quickshell/quickshell.git "$revision"
    fi
    src=$(mktemp -d "$cache/src.XXXXXX")
    trap 'rm -rf -- "$src"' EXIT
    # Keep git revision detection working with a detached checkout.
    git clone -q --no-checkout --local "$mirror" "$src/.checkout"
    git -C "$src/.checkout" checkout -q --detach "$revision"
    git -C "$src/.checkout" apply "$pkg/lock-zero-size.patch" "$pkg/lock-render.patch"
    cmake -S "$src/.checkout" -B "$src/build" -G Ninja \
        -DCMAKE_BUILD_TYPE=Release -DCMAKE_CXX_FLAGS_RELEASE="-O2 -DNDEBUG" \
        -DDISTRIBUTOR="Flash-Impulse (local rebuild)" -DDISTRIBUTOR_DEBUGINFO_AVAILABLE=NO
    nice -n 12 cmake --build "$src/build" --parallel "${FLASH_BUILD_JOBS:-4}"
    binary="$src/build/src/quickshell"
fi
"$binary" --private-check-compat
grep -Fq "$revision" <<<"$("$binary" --version 2>&1)"
for name in qs quickshell; do
    dest="$HOME/.local/bin/$name"
    if [[ -e "$dest" || -L "$dest" ]] && [[ $(readlink "$dest" || :) != "$base/quickshell" ]]; then
        echo "Not replacing $dest" >&2
        exit 1
    fi
done
install -m 755 "$binary" "$base/quickshell.new"
mv -f "$base/quickshell.new" "$base/quickshell"
for name in qs quickshell; do
    ln -sfn "$base/quickshell" "$HOME/.local/bin/$name"
done
