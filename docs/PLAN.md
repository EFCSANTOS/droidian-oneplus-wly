# Porting plan

The goal is Droidian (Phosh) on the OnePlus 10 Pro 5G (NE2213) with a working display, touch,
Wi-Fi, modem and audio, built reproducibly in CI and installable by other owners.

## Base choice

Droidian runs Android's vendor partition through Halium. Its newest supported Android base is
**API 33 (Android 13)**. Its rootfs and image recipes accept API levels 28–33.

| Option | Vendor | Kernel source | Verdict |
|---|---|---|---|
| **A: OxygenOS 13.1 stock vendor** | stock NE2213 `11.C.xx` | `OnePlusOSS/android_kernel_oneplus_sm8450`, branch `oneplus/sm8450_t_13.1.0_10pro` (5.10.136) | **Chosen.** Matches Droidian's newest supported API. Kernel source and vendor modules come from the same OnePlus release. |
| B: LineageOS 24 (pronze) vendor | Lineage `wly` | `pronze/android_kernel_oneplus_sm8450` (5.10.276) | Fallback. The vendor is far newer than API 33, and Halium compatibility with it is unproven. It requires the OxygenOS 16 firmware. |
| C: OxygenOS 16 stock vendor | stock | `oneplus/sm8450_b_16.0_oneplus_10_pro` | Same API-gap problem as B. |

pronze's trees stay useful under option A as a reference for device-specific kernel fixes,
the module list, partition sizes and DT handling.

### ⚠️ Anti-rollback gate (must pass before Phase 2)

Option A means downgrading the phone from OxygenOS 14/15/16 to 13. In 2026, OnePlus added fuse-based
anti-rollback (ARB) to some ColorOS/OxygenOS 16 builds. On affected devices, flashing older firmware
**hard-bricks** the phone. Public reports name the OnePlus 13/13T/15 and Ace 5, and **none confirm
whether the 10 Pro is affected**.

Before downgrading any phone:

1. Record the exact current build. If it is OxygenOS 16, assume ARB **may** be active.
2. Read the anti-rollback index from the bootloader if possible. Also check the XDA 10 Pro forum for
   reports of successful downgrades from the same build.
3. If any doubt remains, do **not** downgrade. Use option B instead, which needs no downgrade, and
   accept the API-gap risk.

This gate is recorded in [FLASHING.md](FLASHING.md), and CI never touches a device.

## Phases

### Phase 0: Facts and stock images (no flashing)

- [ ] Get the NE2213 OxygenOS 13.1 full OTA (`payload.bin`) and extract `boot`, `vendor_boot`,
      `dtbo`, `vbmeta*`, `vendor`, `vendor_dlkm` and `odm` with `payload-dumper`.
- [ ] Run `unpack_bootimg` on stock `boot` and `vendor_boot`. Record the header version, cmdline,
      OS version/patch level and vendor ramdisk fragments in [DEVICE.md](DEVICE.md).
- [ ] Collect the stock vendor modules (`vendor_boot` ramdisk + `vendor_dlkm/lib/modules`) and their
      `modules.load` lists. These are the inputs to `tools/check-modversions.sh`.
- [ ] Check whether `/proc/config.gz` from stock (or `extract-ikconfig` on stock `boot`) matches
      `gki_defconfig + vendor/waipio_GKI.config`. Note the oplus-specific deltas.
- [ ] Resolve the anti-rollback gate above.

### Phase 1: Kernel package (CI only) ← **in progress**

- [x] Repo, packaging overlay (`kernel/debian`, `kernel/droidian`), pinned source, CI workflow.
- [ ] First green CI build of `linux-bootimage-*-oneplus-wly` (boot.img with Halium initramfs).
- [ ] **ABI check:** stock vendor modules are built with `CONFIG_MODVERSIONS`. Any Droidian config
      option that changes a struct layout (SysV IPC, namespaces, VT…) changes symbol CRCs and makes
      vendor modules fail to load. Run `tools/check-modversions.sh` against the stock modules from
      Phase 0. For each mismatch, choose one of:
      - drop the offending option if Droidian can live without it, or
      - build the vendor modules ourselves (`OnePlusOSS/android_kernel_modules_and_devicetree_oneplus_sm8450`)
        and ship them through a generated `vendor_boot` (`KERNEL_BOOTIMAGE_GENERATE_VENDOR_BOOT`)
        plus a module overlay. This is the heavier path, but it frees the kernel config.
- [ ] Merge the oplus kernel config deltas (from the modules/devicetree repo
      `kernel_platform/oplus/config`) if Phase 0 shows they are needed for boot.

**Exit criterion:** a CI-built `boot.img` whose config passes Droidian's requirements and whose
symbol CRCs match the stock vendor modules (or an explicit list of rebuilt modules).

### Phase 2: First boot (needs a device)

- [ ] Flash stock OxygenOS 13.1 (gate passed). Unlock the bootloader and confirm fastboot and
      fastbootd work.
- [ ] Flash our `boot.img` to the current slot, with a disabled `vbmeta` if required. Keep stock
      `vendor_boot`/`dtbo`.
- [ ] Goal: reach the Halium initramfs and get **RNDIS/telnet** over USB (`192.168.2.15`), or
      read `pstore`/`last_kmsg` after a failed boot.
- [ ] Tune `halium-hooks` so the vendor modules needed for display/touch (`msm_drm`, touch driver,
      `gpi`, `spi-msm-geni`) load from `/vendor/lib/modules` (or `vendor_dlkm`).
- [ ] Install the generic Droidian API 33 rootfs (`userdata` LVM image) and reach SSH over USB.

### Phase 3: Adaptation package

- [ ] Flesh out `adaptation/` (based on `droidian-new-device -v oneplus -n wly -c arm64 -a 33`):
      udev rules, ofono binder config, phosh notch/rounded corners, Bluetooth address, audio policy
      overlay, MTP, hostname.
- [ ] Bring-up order: display (hwcomposer) → touch → Wi-Fi → modem (ofono-binder) → audio →
      sensors → camera (likely last or never) → fingerprint (likely never).
- [ ] Publish an APT repo (GitHub Pages) for `adaptation-oneplus-wly` + kernel packages.

### Phase 4: Images and releases

- [ ] Add `community_devices.yml` / debos recipe (pattern: `droidian-marble/droidian-xiaomi-marble`)
      and a CI job producing a fastboot-flashable image (`boot`, `userdata`, `dtbo`, `vbmeta`).
- [ ] Write install docs for end users, with tested firmware builds per model.
- [ ] Ask about submission to [droidian-devices](https://github.com/droidian-devices) /
      [devices.droidian.org](https://devices.droidian.org) once the port is usable.

## Known risks

| Risk | Impact | Mitigation |
|---|---|---|
| ARB on newer firmware | Bricked device on downgrade | Phase 0 gate, option B fallback |
| Vendor module CRC mismatch | No display/touch/Wi-Fi | ABI check in Phase 1, rebuild modules |
| `CONFIG_VT` / console with GKI | Black screen, no Phosh VT | `console=tty0` cmdline, `CONFIG_VT=y` checked for ABI impact |
| Qualcomm thermal / perf daemons | Cores offline, throttling | Copy marble's `droidian-perf` approach |
| Camera (oplus HALs) | Likely unsupported | Out of scope until everything else works |
| No physical NE2213 in CI | Every boot test is manual | Clear boot-report template for testers |

## Reference repos

- Droidian guide: <https://github.com/droidian/porting-guide>
- Packaging snippets: <https://github.com/droidian/linux-packaging-snippets>
- GKI reference port: <https://github.com/droidian-marble/linux-droidian-marble-gki>,
  <https://github.com/droidian-marble/adaptation-xiaomi-marble>,
  <https://github.com/droidian-marble/droidian-xiaomi-marble>
- LineageOS `wly`: <https://github.com/pronze/android_device_oneplus_wly>,
  <https://github.com/pronze/android_device_oneplus_sm8450-common>,
  <https://github.com/pronze/android_kernel_oneplus_sm8450>,
  <https://github.com/pronze/android_kernel_oneplus_sm8450-modules>,
  <https://github.com/pronze/android_kernel_oneplus_sm8450-devicetrees>
- OnePlus sources: <https://github.com/OnePlusOSS/android_kernel_oneplus_sm8450>,
  <https://github.com/OnePlusOSS/android_kernel_modules_and_devicetree_oneplus_sm8450>
