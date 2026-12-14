########################################################################
# OnePlus 10 Pro 5G (wly), SM8450 (waipio), GKI 5.10, boot header v4.
# Field reference: /usr/share/linux-packaging-snippets/kernel-info.mk.example
# Reference GKI port: droidian-marble/linux-droidian-marble-gki
########################################################################

VARIANT = android
KERNEL_BASE_VERSION := $(shell make -s kernelversion)

# Empty: the cmdline comes from CONFIG_CMDLINE (droidian/wly.config, with
# CONFIG_CMDLINE_EXTEND) plus the stock vendor_boot cmdline.
KERNEL_BOOTIMAGE_CMDLINE =

DEVICE_VENDOR = oneplus
DEVICE_MODEL = wly
# droidian/waipio.config is the stock vendor/waipio_GKI.config, copied in by
# prepare-tree.sh. It is merged before droidian/wly.config, so wly.config wins.
DEVICE_PLATFORM = waipio
DEVICE_FULL_NAME = OnePlus 10 Pro 5G
DEVICE_HAS_INIT_BOOT = 0

KERNEL_CONFIG_USE_FRAGMENTS = 1
# Extra fragments under droidian/, merged after droidian/wly.config.
KERNEL_CONFIG_EXTRA_FRAGMENTS = docker.config
KERNEL_CONFIG_USE_DIFFCONFIG = 0
KERNEL_DEFCONFIG = gki_defconfig

# GKI: the DTB lives in the stock vendor_boot and the DTBO in the stock dtbo.
KERNEL_IMAGE_WITH_DTB = 0
KERNEL_IMAGE_WITH_DTB_OVERLAY = 0
KERNEL_IMAGE_WITH_DTB_OVERLAY_IN_KERNEL = 0

KERNEL_BOOTIMAGE_PAGE_SIZE = 4096
KERNEL_BOOTIMAGE_BASE_OFFSET =
KERNEL_BOOTIMAGE_KERNEL_OFFSET =
KERNEL_BOOTIMAGE_INITRAMFS_OFFSET =
KERNEL_BOOTIMAGE_SECONDIMAGE_OFFSET =
KERNEL_BOOTIMAGE_TAGS_OFFSET =
KERNEL_BOOTIMAGE_DTB_OFFSET =
# TODO(phase 0): copy os_version / os_patch_level from the stock boot.img
# (unpack_bootimg). The patch level must not be older than the stock one.
KERNEL_BOOTIMAGE_OS_VERSION = 13.0.0
# KERNEL_BOOTIMAGE_PATCH_LEVEL = YYYY-MM
KERNEL_BOOTIMAGE_VERSION = 4
KERNEL_INITRAMFS_COMPRESSION = lz4

# Phase 1 keeps the stock vendor_boot (DTB + first-stage vendor modules).
# Switch to 1 with droidian/modules.load if vendor modules must be rebuilt.
KERNEL_BOOTIMAGE_GENERATE_VENDOR_BOOT = 0
KERNEL_BOOTIMAGE_VENDOR_CMDLINE =

DEVICE_VBMETA_REQUIRED = 1
DEVICE_VBMETA_IS_SAMSUNG = 0
KERNEL_BOOTIMAGE_PARTITION_SIZE =

# Automatic flashing on package upgrade stays off until a boot is confirmed.
FLASH_ENABLED = 0
FLASH_IS_AONLY = 0
FLASH_IS_LEGACY_DEVICE = 0
FLASH_IS_EXYNOS = 0
FLASH_USE_TELNET = 0
FLASH_INFO_MANUFACTURER = OnePlus
# TODO(phase 0): confirm against `fastboot getvar product` / getprop.
FLASH_INFO_MODEL = NE2213
FLASH_INFO_DEVICE_IDS = NE2213

BUILD_CROSS = 1
BUILD_TRIPLET = aarch64-linux-gnu-
BUILD_CLANG_TRIPLET = aarch64-linux-gnu-
BUILD_CC = clang
BUILD_LLVM = 1
# Phase 1 relies on the stock vendor modules (see docs/PLAN.md, ABI check).
BUILD_SKIP_MODULES = 1
# android12-5.10 KMI toolchain
CLANG_VERSION = 12.0-r416183b
CLANG_CUSTOM = 0
BUILD_PATH = /usr/lib/llvm-android-$(CLANG_VERSION)/bin
DEB_TOOLCHAIN = linux-initramfs-halium-generic:arm64, binutils-aarch64-linux-gnu, clang-android-12.0-r416183b, gcc-4.9-aarch64-linux-android, g++-4.9-aarch64-linux-android, libgcc-4.9-dev-aarch64-linux-android-cross, android-platform-prebuilts-python-linux-x86-2.7.5 [amd64], lz4
DEB_BUILD_ON = amd64
DEB_BUILD_FOR = arm64
KERNEL_ARCH = arm64
KERNEL_BUILD_TARGET = Image
