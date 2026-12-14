# Device facts

Each fact lists its source. Items marked **TODO** must be read from stock images in Phase 0.

## Firmware history (NE2213, EU)

OxygenOS 12.1 at launch → 13 (`NE2213_11.C.19`) → 13.1 → 14 → 15 → 16 (EU from `16.0.3.520`,
2026). pronze's LineageOS 24 requires firmware `16.0.3.530`.

## Identity

| Field | Value | Source |
|---|---|---|
| Codename | `wly` | pronze LineageOS tree |
| OTA assert ids | `OP516EL1`, `OP516FL1` | `TARGET_OTA_ASSERT_DEVICE`, pronze `BoardConfig.mk` |
| Platform | `taro` (board), `waipio` (kernel configs) | pronze `sm8450-common` |
| `ro.product.vendor.manufacturer` | **TODO** (expected `OnePlus`) | stock `getprop` |
| `ro.product.vendor.model` | **TODO** (expected `NE2213`) | stock `getprop` |
| fastboot `product` | **TODO** | `fastboot getvar product` |

## Boot

| Field | Value | Source |
|---|---|---|
| Boot header | v4 | `BOARD_BOOT_HEADER_VERSION`, pronze `sm8450-common` |
| Page size | 4096 | `build.config.msm.waipio` |
| Ramdisk compression | lz4 | `BOARD_RAMDISK_USE_LZ4` |
| DTB | in `vendor_boot` (`BOARD_INCLUDE_DTB_IN_BOOTIMG`, merged qcom DTBs) | pronze |
| DTBO | separate `dtbo` partition | `TARGET_NEEDS_DTBOIMAGE` |
| `init_boot` | none | pronze `BoardConfig.mk` |
| LineageOS 24 `boot` header | v4, OS `17.0.0`, patch `2026-12`, empty cmdline | header of pronze `signed-lineage-24.0-2026-12-09` `boot.img` |
| LineageOS 24 `vendor_boot` header | v4, page 4096, cmdline `nosoftlockup bootconfig` (`androidboot.*` via bootconfig) | same release, `vendor_boot.img` |
| OxygenOS 13.1 boot/vendor_boot | **TODO** | `unpack_bootimg` on stock images |

## Partitions

| Partition | Size (bytes) | Source |
|---|---|---|
| `boot_a/b` | 201326592 | pronze |
| `vendor_boot_a/b` | 201326592 | pronze |
| `dtbo_a/b` | 25165824 | pronze |
| `recovery_a/b` | 104857600 | pronze |
| `super` | 11274289152 | pronze |

A/B partitions: boot, dtbo, recovery, system, system_ext, system_dlkm, vendor, vendor_dlkm,
vendor_boot, odm, product, vbmeta, vbmeta_system, vbmeta_vendor. A metadata partition is present.

## Kernel

| Field | `lineage24` (option B) | `oos13` (option A/A′) |
|---|---|---|
| Upstream | `pronze/android_kernel_oneplus_sm8450` @ `lineage-24.0` | `OnePlusOSS/android_kernel_oneplus_sm8450` @ `oneplus/sm8450_t_13.1.0_10pro` |
| Pinned commit | `119e613ed5478833fac164bed09fe737b48611a2` (5.10.276) | `9b698ccca5064de6cf7b362ff70bdc99442d2fc6` (5.10.136) |
| Fragments | `gki_defconfig` + `vendor/waipio_GKI.config` + `vendor/oplus/waipio_GKI.config` + `vendor/debugfs.config` | `gki_defconfig` + `vendor/waipio_GKI.config` |
| Modules / DT | `pronze/android_kernel_oneplus_sm8450-modules`, `-devicetrees` | `OnePlusOSS/android_kernel_modules_and_devicetree_oneplus_sm8450` |

| Field | Value (OnePlusOSS tree) |
|---|---|
| Stock relevant options | `CONFIG_MODVERSIONS=y`, `CONFIG_LTO_CLANG_FULL=y`, `# CONFIG_VT is not set`, `# CONFIG_FHANDLE is not set` |
| Toolchain | clang `r416183b` (Android 12/13 GKI). Droidian package `clang-android-12.0-r416183b` |
