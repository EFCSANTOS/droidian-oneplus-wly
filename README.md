# Droidian for OnePlus 10 Pro 5G (`wly`)

A community port of [Droidian](https://droidian.org) (Debian-based mobile Linux using
libhybris/Halium) to the **OnePlus 10 Pro 5G**, starting with the European model **NE2213**.

Goals: a daily-usable Phosh phone, and a phone that runs **Docker** natively as a pocket arm64
server.

> [!WARNING]
> **Status: early bring-up. Nothing here has booted on a phone yet.** Do not flash anything
> from this repository on a device you rely on. Read [docs/PLAN.md](docs/PLAN.md) first,
> especially the anti-rollback warning.

## Device

| | |
|---|---|
| Device | OnePlus 10 Pro 5G (`wly`, OTA ids `OP516EL1` / `OP516FL1`) |
| Models | NE2213 (EU, primary target), NE2215 (NA), NE2210 (CN), NE2211 (IN) |
| SoC | Qualcomm Snapdragon 8 Gen 1 (SM8450, `waipio` / `taro`) |
| Kernel | Android GKI 5.10 (`android12-5.10` KMI) |
| Boot | A/B, boot image header v4, `vendor_boot`, `dtbo`, dynamic partitions (`super`) |
| Droidian base | under evaluation, see [plan](docs/PLAN.md#base-choice) |

More hardware and partition details are in [docs/DEVICE.md](docs/DEVICE.md).

## Repository layout

```text
kernel/                 Droidian packaging overlaid on the OnePlus kernel source
  sources/*.env         pinned upstream kernel sources (oos13, lineage24)
  debian/               linux-android-oneplus-wly package (kernel-info.mk, rules, …)
  droidian/             kernel config fragments (wly.config, docker.config)
  prepare-tree.sh       clones the pinned kernel and applies this overlay
adaptation/             adaptation-oneplus-wly Debian package (rootfs device files)
tools/                  helper scripts (vendor module CRC/ABI check)
docs/                   plan, device facts, flashing notes
.github/workflows/      CI: kernel package build
```

The kernel is not forked into this repo. CI clones each upstream source at the commit pinned in
[kernel/sources/](kernel/sources/) and overlays `kernel/debian` and `kernel/droidian`. Two bases are
built until the plan settles on one: `oos13` (OnePlus OxygenOS 13.1 kernel) and `lineage24` (pronze's
LineageOS 24 kernel).

## Building the kernel

The kernel builds in GitHub Actions. Open **Actions → Build kernel → Run workflow**. The workflow
produces `linux-image-*`, `linux-bootimage-*` and `linux-headers-*` `.deb` packages, plus the raw
`boot.img`, the kernel `.config`, `Module.symvers`, and `docker-check-config.txt` (Docker's own
kernel requirement check).

Local build (Linux x86_64 with Docker):

```sh
./kernel/prepare-tree.sh lineage24 build/lineage24   # pinned kernel + sibling repos + overlay
docker run --rm -v "$PWD/build:/buildd" -w /buildd/lineage24/sm8450 \
  quay.io/droidian/build-essential:current-amd64 bash -c '
    apt-get update && apt-get install -y linux-packaging-snippets devscripts equivs &&
    rm -f debian/control && debian/rules debian/control &&
    mk-build-deps --remove --install --tool "apt-get -y --no-install-recommends" debian/control &&
    RELENG_HOST_ARCH=arm64 releng-build-package'
```

## Contributing

Issues and PRs are welcome, especially from NE2210, NE2211 and NE2215 owners. When reporting a
boot attempt, include the exact firmware build (`Settings → About → Version`), what you flashed,
and `/proc/last_kmsg` or `pstore` output if you have it.

## Credits

- [Droidian](https://github.com/droidian) and its [porting guide](https://github.com/droidian/porting-guide).
- [droidian-marble](https://github.com/droidian-marble) (POCO F5, SM7475, GKI 5.10). Its kernel
  packaging is the reference for this port.
- [pronze](https://github.com/pronze) for the LineageOS `wly` device, kernel and module trees.
- [OnePlusOSS](https://github.com/OnePlusOSS) for the kernel source releases.

## License

Files in this repository are MIT-licensed (see [LICENSE](LICENSE)). The Linux kernel built from
them is GPL-2.0, and vendor firmware/blobs remain the property of their owners. None are
redistributed here.
