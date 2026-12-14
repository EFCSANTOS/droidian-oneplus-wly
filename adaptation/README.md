# adaptation-oneplus-wly

Device configuration package for Droidian on the OnePlus 10 Pro 5G. Files under `sparse/` are
installed into the rootfs as-is. This is a **Phase 3 skeleton**: it is not built by CI yet and has
not been tested. See [../docs/PLAN.md](../docs/PLAN.md).

Planned contents: udev rules for the Android HAL devices, `/etc/ofono/binder.d` modem config,
phosh notch/corner data, Bluetooth board address, audio policy overlay, MTP, perf/thermal service.
