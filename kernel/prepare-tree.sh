#!/usr/bin/env bash
# Clone the pinned kernel source and overlay the Droidian packaging.
# Usage: kernel/prepare-tree.sh <source> <output-dir>
#   <source> is a file name in kernel/sources/ without .env (oos13, lineage24).
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
usage="usage: $0 <$(cd "$here/sources" && ls *.env | sed 's/\.env$//' | paste -sd'|')> <output-dir>"
source_name="${1:?$usage}"
out="${2:?$usage}"
env_file="$here/sources/$source_name.env"
[ -f "$env_file" ] || { echo "$usage" >&2; exit 2; }

# shellcheck source=kernel/sources/oos13.env
. "$env_file"

if [ -e "$out/.git" ]; then
    echo "Reusing existing tree in $out"
else
    mkdir -p "$out"
    git -C "$out" init -q
    git -C "$out" remote add origin "$KERNEL_REPO"
fi
git -C "$out" remote set-url origin "$KERNEL_REPO"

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

# Platform fragment = the vendor's own config fragments, concatenated in order.
# The snippet merges droidian/waipio.config before droidian/wly.config.
: > "$out/droidian/waipio.config"
for fragment in $PLATFORM_FRAGMENTS; do
    { echo "# --- $fragment"; cat "$out/arch/arm64/configs/$fragment"; echo; } >> "$out/droidian/waipio.config"
done

# Boot image OS version for this base.
sed -i "s/^KERNEL_BOOTIMAGE_OS_VERSION = .*/KERNEL_BOOTIMAGE_OS_VERSION = $KERNEL_OS_VERSION/" "$out/debian/kernel-info.mk"
echo "$source_name" > "$out/droidian/BASE"

# Kernel scripts call `python`; point it at the Android prebuilt Python 2.7
# (installed by android-platform-prebuilts-python-linux-x86-2.7.5).
mkdir -p "$out/debian/path-override"
for name in python python2 python2.7; do
    ln -sfn /opt/android/prebuilts/python/2.7.5/bin/python "$out/debian/path-override/$name"
done

echo "Kernel tree ready: $out ($(make -s -C "$out" kernelversion))"
