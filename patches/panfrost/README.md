# Experimental Panfrost + Mesa3D + minigbm + drm_hwcomposer Patches (LineageOS 19.1)

This branch (`lineage-19.1-panfrost`) preserves the experimental open-source Mali-T820
Panfrost stack tested on ZTE Blade L9 (`P731F21`, Unisoc SC7731E).

## Required Branches & Patches

1. **Kernel** (`plushie-neko/android_kernel_zte_P731F21`, branch `lineage-19.1-panfrost`):
   - Switches `CONFIG_MALI_MIDGARD` to `CONFIG_DRM_PANFROST=y`
   - Adds `sprd,mali-midgard` probe, Unisoc `top_force_shutdown` power-domain & pike2 clock
     init, optional regulator / devfreq bypass, and uppercase `GPU`/`MMU`/`JOB` IRQ fallbacks
   - Enables `sprd_drm` PRIME DMA-BUF export/mmap for `kmsro` + `minigbm`

2. **Device tree** (`plushie-neko/android_device_zte_P731F21`, branch `lineage-19.1-panfrost`):
   - `BoardConfig.mk`: `BOARD_GPU_DRIVERS := panfrost kmsro`
   - `device.mk`: adds `external/mesa3d` namespace and `libGLES_mesa`, `gralloc.minigbm`,
     `hwcomposer.drm_minigbm`, `libdrm.vendor`
   - `rootdir/etc/init/init.md.rc`: switches EGL/Gralloc/HWC properties and overrides
     `vendor.hwcomposer-2-1` with `CAP_SYS_ADMIN`
   - `sepolicy/vendor/`: SP-HAL labels, `hal_graphics_composer_default` uevent/`sys_admin`
     rules, and `/dev/dri` directory `gpu_device` label

3. **Out-of-tree userspace patches** (apply in `lineage-19.1` build tree):
   - `git -C external/mesa3d apply ../../device/zte/P731F21/patches/panfrost/external_mesa3d-sprd-kmsro.patch`
   - `git -C external/minigbm apply ../../device/zte/P731F21/patches/panfrost/external_minigbm-sprd-dumb.patch`

## Status & Known Blockers

- **Working under permissive SELinux** (`boot_panfrost.img` + `vendor_panfrost.img`): Mesa `20.3.4`
  Panfrost probes Mali-T820 (`GL_MAX_TEXTURE_SIZE = 4096`) and renders OpenGL ES 3.0.
- **SELinux `/dev/dri` dir label (fixed in Commit 2, unbuilt)**: added `/dev/dri` -> `gpu_device`
  in `sepolicy/vendor/file_contexts`.
- **Unresolved blocker (`card1` DRM master contention)**: `vendor.gralloc-2-0` holds DRM master on
  `/dev/dri/card1`, causing `hwcomposer.drm_minigbm` `drmSetMaster()` to fail with `-EINVAL`
  on Linux 5.4 (`DRM/KMS master access required`). Next step would be dropping master in
  `minigbm`/`sprd` allocator paths or opening `renderD*`/non-master for buffer allocation.
