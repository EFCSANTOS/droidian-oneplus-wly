#!/usr/bin/env bash
# Assemble a pinned kernel workspace and overlay the Droidian packaging.
#
# Usage: kernel/prepare-tree.sh <source> <workspace-dir>
#   <source> is a file name in kernel/sources/ without .env (oos13, lineage24).
#
# Both upstream kernels are not self-contained: oplus drivers (kernel/oplus_cpu,
# drivers/soc/oplus/*, touchscreen, ...) are relative symlinks into a sibling
# "modules" repo. The source file therefore lists the kernel path inside the
# workspace (KERNEL_PATH) and the sibling repos (SIDE_REPOS), so the original
# build layout is recreated and every symlink resolves.
#
# Prints the kernel directory on the last line ("KERNEL_DIR=<path>").
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
usage="usage: $0 <$(cd "$here/sources" && ls *.env | sed 's/\.env$//' | paste -sd'|')> <workspace-dir>"
source_name="${1:?$usage}"
workspace="${2:?$usage}"
env_file="$here/sources/$source_name.env"
[ -f "$env_file" ] || { echo "$usage" >&2; exit 2; }

# shellcheck source=kernel/sources/oos13.env
. "$env_file"

# fetch_pinned <dir> <repo-url> <commit>: shallow checkout of one commit.
fetch_pinned() {
    local dir="$1" repo="$2" commit="$3"
    mkdir -p "$dir"
    if [ ! -e "$dir/.git" ]; then
        git -C "$dir" init -q
        git -C "$dir" remote add origin "$repo"
    fi
    git -C "$dir" remote set-url origin "$repo"
    if [ "$(git -C "$dir" rev-parse -q --verify HEAD 2>/dev/null || true)" != "$commit" ]; then
        echo "Fetching $repo @ $commit -> $dir"
        git -C "$dir" fetch -q --depth 1 origin "$commit"
        git -C "$dir" checkout -q --force FETCH_HEAD
    fi
}

mkdir -p "$workspace"
workspace="$(cd "$workspace" && pwd)"

# Sibling repos first: one of them may be the workspace root itself (".").
for entry in $SIDE_REPOS; do
    IFS='|' read -r rel repo commit <<< "$entry"
    fetch_pinned "$workspace/$rel" "$repo" "$commit"
done

kernel_dir="$workspace/$KERNEL_PATH"
fetch_pinned "$kernel_dir" "$KERNEL_REPO" "$KERNEL_COMMIT"

# Port-specific fixes for this source: kernel/patches/<source>/*.patch, in order.
# Reset tracked files first so a reused workspace is patched exactly once.
git -C "$kernel_dir" reset -q --hard
if [ -d "$here/patches/$source_name" ]; then
    for patch in "$here/patches/$source_name"/*.patch; do
        [ -e "$patch" ] || continue
        echo "Applying $(basename "$patch")"
        git -C "$kernel_dir" apply --whitespace=nowarn "$patch"
    done
fi

# Report symlinks that still dangle in the parts Kconfig reads.
dangling="$(cd "$kernel_dir" && find kernel drivers include -xtype l 2>/dev/null || true)"
if [ -n "$dangling" ]; then
    echo "WARNING: dangling symlinks in the kernel tree:" >&2
    echo "$dangling" | sed 's/^/  /' >&2
fi

echo "Applying Droidian overlay"
rm -rf "$kernel_dir/debian" "$kernel_dir/droidian"
cp -r "$here/debian" "$kernel_dir/debian"
cp -r "$here/droidian" "$kernel_dir/droidian"
chmod +x "$kernel_dir/debian/rules" "$kernel_dir/debian/initramfs-overlay/scripts/halium-hooks"

# Platform fragment = the vendor's own config fragments, concatenated in order.
# The snippet merges droidian/waipio.config before droidian/wly.config.
: > "$kernel_dir/droidian/waipio.config"
for fragment in $PLATFORM_FRAGMENTS; do
    { echo "# --- $fragment"; cat "$kernel_dir/arch/arm64/configs/$fragment"; echo; } >> "$kernel_dir/droidian/waipio.config"
done

# Boot image OS version for this base.
sed -i "s/^KERNEL_BOOTIMAGE_OS_VERSION = .*/KERNEL_BOOTIMAGE_OS_VERSION = $KERNEL_OS_VERSION/" "$kernel_dir/debian/kernel-info.mk"
if [ -n "${KERNEL_PATCH_LEVEL:-}" ]; then
    sed -i "s/^# KERNEL_BOOTIMAGE_PATCH_LEVEL = .*/KERNEL_BOOTIMAGE_PATCH_LEVEL = $KERNEL_PATCH_LEVEL/" "$kernel_dir/debian/kernel-info.mk"
fi
echo "$source_name" > "$kernel_dir/droidian/BASE"

# Kernel scripts call `python`; point it at the Android prebuilt Python 2.7
# (installed by android-platform-prebuilts-python-linux-x86-2.7.5).
mkdir -p "$kernel_dir/debian/path-override"
for name in python python2 python2.7; do
    ln -sfn /opt/android/prebuilts/python/2.7.5/bin/python "$kernel_dir/debian/path-override/$name"
done

echo "Kernel tree ready ($(make -s -C "$kernel_dir" kernelversion 2>/dev/null || echo '?'))"
echo "KERNEL_DIR=$kernel_dir"
