#!/usr/bin/env bash
# Check whether prebuilt (stock) vendor kernel modules will load on our kernel.
#
# Stock modules are built with CONFIG_MODVERSIONS: each one records the CRC of
# every kernel symbol it imports. The kernel refuses a module when a CRC
# differs from its own. This script compares those CRCs with our build's
# Module.symvers and lists every mismatch, so Droidian config changes that break
# the vendor ABI show up before anything is flashed.
#
# Usage: tools/check-modversions.sh <Module.symvers> <dir-with-stock-.ko-files>
# Needs: modprobe (kmod), awk, find. Exit status: 0 = all CRCs match, 1 = mismatches.
set -euo pipefail

symvers="${1:?usage: $0 <Module.symvers> <modules-dir>}"
modules_dir="${2:?usage: $0 <Module.symvers> <modules-dir>}"

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

# Imports: "<module>\t<crc>\t<symbol>"
find "$modules_dir" -name '*.ko' -print0 | sort -z | while IFS= read -r -d '' ko; do
    name="$(basename "$ko" .ko)"
    modprobe --dump-modversions "$ko" 2>/dev/null \
        | awk -v m="$name" '{ printf "%s\t%s\t%s\n", m, $1, $2 }'
done > "$tmp/imports"

if [ ! -s "$tmp/imports" ]; then
    echo "No modversions found under $modules_dir (no .ko files, or built without CONFIG_MODVERSIONS?)" >&2
    exit 2
fi

awk -F'\t' '
    # Compare CRCs as normalised hex strings: awk turns "0x..." into 0.
    function norm(h) { h = tolower(h); sub(/^0x/, "", h); sub(/^0+/, "", h); return h }
    FNR == NR { crc[$2] = $1; next }              # Module.symvers: crc, symbol, module, export, ns
    {
        mod = $1; want = $2; sym = $3
        total++
        if (!(sym in crc)) { missing[sym] = missing[sym] " " mod; next }
        if (norm(crc[sym]) != norm(want)) {
            bad[sym] = bad[sym] " " mod; badcrc[sym] = want " vs ours " crc[sym]
        }
    }
    END {
        nb = 0; for (s in bad) nb++
        nm = 0; for (s in missing) nm++
        printf "checked %d imports; %d symbols with CRC mismatch; %d symbols not exported by vmlinux\n", total, nb, nm
        if (nb) { print "\n== CRC mismatches (these modules will NOT load):"; for (s in bad) printf "%s  [stock %s]  used by:%s\n", s, badcrc[s], bad[s] }
        if (nm) { print "\n== Not in vmlinux (fine if another vendor module exports them):"; for (s in missing) printf "%s  used by:%s\n", s, missing[s] }
        exit (nb ? 1 : 0)
    }
' "$symvers" "$tmp/imports"
