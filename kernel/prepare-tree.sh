#!/usr/bin/env bash
# Clone the pinned kernel source and overlay the Droidian packaging.
# Usage: kernel/prepare-tree.sh <output-dir>
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
out="${1:?usage: $0 <output-dir>}"

# shellcheck source=kernel/source.env
. "$here/source.env"

if [ -e "$out/.git" ]; then
    echo "Reusing existing tree in $out"
else
    mkdir -p "$out"
    git -C "$out" init -q
    git -C "$out" remote add origin "$KERNEL_REPO"
fi

if [ "$(git -C "$out" rev-parse -q --verify HEAD 2>/dev/null)" != "$KERNEL_COMMIT" ]; then
    echo "Fetching $KERNEL_REPO @ $KERNEL_COMMIT ($KERNEL_BRANCH)"
    git -C "$out" fetch -q --depth 1 origin "$KERNEL_COMMIT"
    git -C "$out" checkout -q --force FETCH_HEAD
fi

echo "Applying Droidian overlay"
rm -rf "$out/debian" "$out/droidian"
cp -r "$here/debian" "$out/debian"
cp -r "$here/droidian" "$out/droidian"
chmod +x "$out/debian/rules" "$out/debian/initramfs-overlay/scripts/halium-hooks"

# Platform fragment = stock vendor config (merged before droidian/wly.config).
cp "$out/arch/arm64/configs/vendor/waipio_GKI.config" "$out/droidian/waipio.config"

# Kernel scripts call `python`; point it at the Android prebuilt Python 2.7
# (installed by android-platform-prebuilts-python-linux-x86-2.7.5).
mkdir -p "$out/debian/path-override"
for name in python python2 python2.7; do
    ln -sfn /opt/android/prebuilts/python/2.7.5/bin/python "$out/debian/path-override/$name"
done

echo "Kernel tree ready: $out ($(make -s -C "$out" kernelversion))"
