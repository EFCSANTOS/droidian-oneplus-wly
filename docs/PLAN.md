# Porting plan

The goal is Droidian (Phosh) on the OnePlus 10 Pro 5G (NE2213) with a working display, touch,
Wi-Fi, modem and audio, built reproducibly in CI and installable by other owners. A further goal
is that the phone can run **Docker** natively, as a small arm64 server (see
[Docker support](#docker-support)).

## Base choice

Droidian runs Android's vendor partition through Halium. Its newest supported Android base is
**API 33 (Android 13)**. Its rootfs and image recipes accept API levels 28–33.

### What can brick the phone, and what cannot

Anti-rollback (ARB) is a fuse check in the **bootloader chain** (`xbl`, `xbl_config`, `abl`, `tz`,
`hyp`, `devcfg`, `aop` and the other firmware images). In 2026, OnePlus enabled it on some
ColorOS/OxygenOS 16 builds (`16.0.3.500`+). Flashing older firmware images on a fused device
hard-bricks it. Public reports name the OnePlus 13/13T/15 and Ace 5. **None confirm or rule out the
10 Pro.** The NE2213 got OxygenOS 16 in 2026 (EU `16.0.3.520` and later), so a phone updated in
mid-2026 is on a possibly fused build.

Droidian itself never needs older firmware. It flashes `boot`, optionally `vendor_boot`/`dtbo`,
an empty `vbmeta`, and `userdata`, all on an unlocked bootloader. AVB rollback-index errors are
not fatal on an unlocked bootloader. **Rule for this project: never flash firmware (bootloader
chain) images older than what is on the phone.** Downgrading the whole OS through a full
OxygenOS 13 OTA or rollback package does flash those images, so it is off the table until ARB on
the 10 Pro is understood.

### Options

| Option | Firmware | Vendor | Kernel source (`kernel/sources/`) | Status |
|---|---|---|---|---|
| **B: LineageOS 24 (pronze)** | OxygenOS `16.0.3.530` (current, no downgrade) | LineageOS 24 `wly` (Android 17) | `lineage24`: `pronze/android_kernel_oneplus_sm8450` (5.10.276) | **Primary.** No brick risk. pronze maintains the kernel, modules and vendor as one set, so we can rebuild every module ourselves. Risk: Halium API 33 userspace on an Android 17 vendor (HAL versions). |
| A′: OxygenOS 13.1 vendor on OOS16 firmware | current (no downgrade) | stock OOS 13.1 (`super` only) | `oos13`: `OnePlusOSS/…sm8450` @ `sm8450_t_13.1.0_10pro` (5.10.136) | Experimental fallback. Matches Droidian's API exactly, but old vendor on new firmware may break modem, Wi-Fi or DSP. |
| A: full downgrade to OxygenOS 13.1 | 13.1 | stock | `oos13` | **Blocked** by the ARB gate below. |

CI builds both kernel sources, so the decision does not block kernel work.

### Validating option B (first device work)

1. Update to OxygenOS `16.0.3.530`, unlock, and install pronze's LineageOS 24 by the
   [wly install guide](https://pronze.github.io/lineage_wiki/devices/wly/install/). This gives a
   known-good baseline.
2. From Lineage, record the HAL inventory: `lshal` / `service list` / `dumpsys -l`. List which
   graphics composer, radio, audio, power and sensors HALs the vendor provides, and whether each
   is HIDL or AIDL.
3. Compare that list with what Droidian's API 33 stack uses: libhybris hwcomposer (composer HIDL
   2.x), ofono-binder (radio HIDL 1.x or AIDL), pulseaudio-modules-droid (audio HIDL), and the
   gbinder-based sensor/power bridges. Any HAL that exists only as a newer AIDL interface is a gap.

### ⚠️ ARB gate (only for option A)

Before **any** firmware downgrade: identify the exact build, find a documented 10 Pro downgrade from
that same build that did not brick, and preferably read the fuse/rollback state. Without all
three, do not proceed.

## Phases

### Phase 0: Facts and stock images (no flashing)

- [ ] Record the phone's exact build: Settings → About device → Version, or
      `adb shell getprop ro.build.display.id`.
- [ ] Download pronze's LineageOS 24 release images (`boot`, `vendor_boot`, `dtbo`, `vbmeta`, ROM
      zip). Extract `vendor` / `vendor_dlkm` from the zip's `payload.bin` with `payload-dumper`.
      Do the same with the OxygenOS 13.1 full OTA for option A′.
- [ ] Run `unpack_bootimg` on stock `boot` and `vendor_boot`. Record the header version, cmdline,
      OS version/patch level and vendor ramdisk fragments in [DEVICE.md](DEVICE.md).
- [ ] Collect the stock vendor modules (`vendor_boot` ramdisk + `vendor_dlkm/lib/modules`) and their
      `modules.load` lists. These are the inputs to `tools/check-modversions.sh`.
- [ ] Check whether `/proc/config.gz` from stock (or `extract-ikconfig` on stock `boot`) matches
      `gki_defconfig + vendor/waipio_GKI.config`. Note the oplus-specific deltas.

### Phase 1: Kernel package (CI only) ← **in progress**

- [x] Repo, packaging overlay (`kernel/debian`, `kernel/droidian`), pinned source, CI workflow.
- [x] Recreate the upstream build layout: both kernels symlink oplus drivers into a sibling
      modules repo (`SIDE_REPOS` / `KERNEL_PATH` in `kernel/sources/*.env`).
- [x] Docker kernel fragment + `check-config.sh` report in CI (see [Docker support](#docker-support)).
- [x] First green CI build of `linux-bootimage-*-oneplus-wly` for `lineage24`: header v4 `boot.img`
      with the Halium initramfs, and Docker's *Generally Necessary* checks all pass.
- [x] Green `oos13` build (two source fixes in `kernel/patches/oos13/`). Both bases pass Docker's
      *Generally Necessary* checks.
- [ ] Produce `Module.symvers`. `BUILD_SKIP_MODULES = 1` skips modpost, so CI has no symbol CRCs
      yet. Next step: build the in-tree modules (`BUILD_SKIP_MODULES = 0`), which the ABI check
      needs and which `lineage24` needs anyway to ship rebuilt modules.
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

- [ ] Baseline: OxygenOS `16.0.3.530` + LineageOS 24 (option B, steps above). Unlock the
      bootloader and confirm fastboot and fastbootd work.
- [ ] Flash our `boot.img` to the current slot, with a disabled `vbmeta` if required. Keep stock
      `vendor_boot`/`dtbo`.
- [ ] Goal: reach the Halium initramfs and get **RNDIS/telnet** over USB (`192.168.2.15`), or
      read `pstore`/`last_kmsg` after a failed boot.
- [ ] Tune `halium-hooks` so the vendor modules needed for display/touch (`msm_drm`, touch driver,
      `gpi`, `spi-msm-geni`) load from `/vendor/lib/modules` (or `vendor_dlkm`).
- [ ] Install the generic Droidian API 33 rootfs (`userdata` LVM image) and reach SSH over USB.
      Droidian brings its own Halium system image. Only LineageOS's `vendor`/`odm` (in `super`) are
      used, so they must stay installed.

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

## Docker support

Goal: `apt install docker.io` (or Docker's own repo) works on the phone, with the default
`overlay2` storage driver, bridge networking with NAT, and `--memory` / `--cpus` / `--pids-limit`
limits, running arm64 images natively. This is not proot emulation.

| Step | Phase | Done when |
|---|---|---|
| Kernel options in [`kernel/droidian/docker.config`](../kernel/droidian/docker.config), merged after `wly.config` | 1 | ✅ fragment added |
| CI runs Docker's `check-config.sh` on every built `.config` (artifact `docker-check-config.txt`, job summary) | 1 | no "missing" in the *Generally Necessary* section for either base |
| ABI: for `oos13`, Docker options pass `tools/check-modversions.sh`. For `lineage24`, rebuild the vendor modules with the same config if needed. | 1 | stock/rebuilt modules load |
| Runtime: `docker run --rm hello-world`, a bridge-networked service reachable from the LAN, `docker run --memory 256m` enforced | 3 | all three pass on the phone |
| Coexistence with Halium's LXC Android container: firewall backend (`iptables-nft` vs `-legacy`), cgroup layout (v1/hybrid, which Waydroid also needs) | 3 | Android container, Docker and NetworkManager all running after reboot |
| Server mode: suspend inhibited (wakelock / `systemd-inhibit`), containers restart after reboot | 4 | 24 h uptime test with a container under load |

Notes:
- Only arm64 images run. `qemu-user-static` + binfmt can run amd64 images slowly, as an option.
- Images and volumes live on the `userdata` LVM volume. Plan the rootfs size so `/var/lib/docker` has room.
- `CONFIG_BLK_DEV_THROTTLING` stays off (inherited from the marble config). Docker only needs it for
  `--device-read-bps`-style limits.

## Known risks

| Risk | Impact | Mitigation |
|---|---|---|
| ARB on OxygenOS 16 | Bricked device on firmware downgrade | Never flash older bootloader-chain images; option B needs none |
| Halium API 33 vs newer vendor | HALs missing or wrong version | HAL inventory first (option B validation), option A′ fallback |
| Vendor module CRC mismatch | No display/touch/Wi-Fi | ABI check in Phase 1, rebuild modules |
| `CONFIG_VT` / console with GKI | Black screen, no Phosh VT | `console=tty0` cmdline, `CONFIG_VT=y` checked for ABI impact |
| Qualcomm thermal / perf daemons | Cores offline, throttling | Copy marble's `droidian-perf` approach |
| Camera (oplus HALs) | Likely unsupported | Out of scope until everything else works |
| Docker options change vendor ABI | Vendor modules fail to load | Separate `docker.config` fragment that can be turned off; CRC check; rebuild modules (lineage24) |
| Docker vs Android container firewall rules | Broken networking in one of them | Pick one iptables backend; test both together (Docker step 5) |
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
