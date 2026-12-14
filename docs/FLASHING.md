# Flashing (draft, untested)

> [!CAUTION]
> These steps have **not** been tested on a device. They are the expected procedure for Phase 2
> and will change. Unlocking wipes the phone.

## Before you start

1. **Anti-rollback.** Never flash firmware (bootloader chain) images older than what your phone runs,
   and never sideload an OxygenOS 13/14/15 full OTA or rollback package on OxygenOS 16. See
   [PLAN.md](PLAN.md#what-can-brick-the-phone-and-what-cannot).
2. Back up everything, including the `persist` and `modemst*` (EFS/IMEI) partitions, using a
   tool you trust. A lost EFS means a lost IMEI.
3. Install a current `platform-tools` (adb/fastboot).

## Expected procedure (Phase 2)

```sh
# 1. On OxygenOS 16.0.3.530: unlock (wipes), then install pronze's LineageOS 24
fastboot flashing unlock

# 2. Our kernel (keep stock vendor_boot and dtbo for now)
fastboot flash boot boot.img
fastboot --disable-verity --disable-verification flash vbmeta vbmeta.img   # if needed

# 3. Droidian rootfs (Phase 2+): userdata image from the rootfs build
fastboot flash userdata userdata.img
fastboot reboot
```

If it does not boot, reflash the LineageOS `boot.img` for the same build to recover.
