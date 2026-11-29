# ZTE Blade L9 (`P731F21`) Open-Source HAL Migration & 1 GB RAM Optimization Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace ~22 prebuilt AOSP wrapper HALs and Unisoc's `combined@1.0` / `power` HALs with source-built AOSP, Pixel, and `plushie-neko/android_hardware_sprd` HALs, purge ~120 dead vendor blobs and broken init leftovers, and apply verified 1 GB RAM + CPU/zRAM/PSI-LMKD optimizations in SELinux Enforcing.

**Architecture:** Three independently flashable, live-verified waves on `b25c1cf9`: Wave 1 swaps AOSP wrapper HALs + purges dead blobs; Wave 2 introduces `plushie-neko/android_hardware_sprd` (`light`, `vibrator`, `memtrack`, adapted `power-libperfmgr`) + reporting-only `thermal@2.0-service.pixel`; Wave 3 enables `init`-domain VM/zRAM/I/O tuning + PSI LMKD + init/ueventd cleanup, followed by benchmarking, final `mka bacon`, archiving, and whole-branch code review.

**Tech Stack:** LineageOS 18.1 (Android 11 / API 30 / VNDK 30), Soong (`Android.bp`) & Make (`Android.mk`), C++17 AIDL V1 (`libbinder_ndk` `-V1-ndk_platform`) & HIDL, Linux Input Force-Feedback (`FF_RUMBLE`), `libperfmgr` JSON hints, SELinux Enforcing 30.0, ServerHive RBE (`AUTO_PATTERN_INITIALIZE=true`).

**Spec:** [`docs/superpowers/specs/2026-11-29-oss-hals-and-perf-design.md`](../specs/2026-11-29-oss-hals-and-perf-design.md)

## Global Constraints

- **Base OS & Kernel:** LineageOS 18.1 Go (`armeabi-v7a`, VNDK 30, AIDL V1 `-V1-ndk_platform`) + inline monolithic `4.14.193+` BakaSU (`android_kernel_zte_P731F21` @ `f702add5d` unmodified).
- **SELinux Enforcing Always:** Zero `permissive` directives, zero broad wildcards (`*`, `~`), zero `bootlog.sh` / temporary debug hooks.
- **Safety Rules:** Never touch, wipe, or flash `miscdata` or `vbmeta_a`; never wipe `/data` on in-place test flashes; never disassemble baseband or TEE binaries.
- **Keep Proprietary Core Drivers & `wpa_supplicant`/`hostapd`:** Preserve `camera.sp7731e.so`, `gralloc`/`hwcomposer`/`dpu`/`gsp`/`libGLES_mali.so`, `audio.primary.sp7731e.so`, `sensors.sp7731e.so`, `urild`/`modem_control`/`cp_diskserver`, Trusty Keymaster/Gatekeeper, `gnss@2.1`/`gpsd`, `bluetooth@1.1-service.unisoc`, `vendor.sprd.hardware.boot@1.1-service`, `android.hardware.wifi@1.0-service-lazy`, and `vendor/bin/hw/{wpa_supplicant,hostapd}`.
- **Preserve Proprietary `DT_NEEDED` Stubs:** Keep `libpowerhal_cli.so`, `vendor.unisoc.hardware.power-V1-ndk_platform.so`, and `vendor.sprd.hardware.thermal@1.0.so` in vendor so `hwcomposer.sp7731e.so`, `camera.sp7731e.so`, `libaudiomiscctl.so`, and `libimpl-ril.so` resolve cleanly.
- **Single Thermal-Throttling Authority:** `thermal@2.0-service.pixel` MUST use `SendPowerHint: false`, and `powerhint.json` MUST NOT write `scaling_max_freq` or `cluster0_core_max_limit` (owned by `thermald` + kernel IPA).
- **Build Server:** ServerHive RBE requires `export AUTO_PATTERN_INITIALIZE=true` and `export TMPDIR=$HOME/tmp` before every `mka`.

## Review Focus

1. **Duplicate VINTF / `init_rc` collisions when swapping AOSP wrapper HALs:** Building `health@2.1`, `clearkey@1.3`, `cas@1.2`, `power.stats@1.0`, `rebootescrow`, `audio`, `sensors@1.0`, `graphics.{allocator,composer}`, and `omx` from source installs Soong `init_rc` and `vintf_fragments` automatically; stale duplicates in `rootdir/etc/init/` or `DEVICE_MANIFEST_FILE` will fail `checkvintf` or create duplicate init service errors (pinned in Task 1 verification).
2. **`bluetooth.audio@2.0-impl` + `audio.bluetooth.default` matched pair:** Replacing stock Unisoc BT audio wrappers with AOSP `audio.bluetooth.default` + `android.hardware.bluetooth.audio@2.0-impl` must drop `libbluetooth_audio_session_unisoc.so` cleanly and keep Bluetooth A2DP/Audio HAL registration error-free (pinned in Task 1 live verification).
3. **`power-libperfmgr` `INTERACTION` boost without Pixel `idle_state`:** On SC7731E (`sprd-drm`), `InteractionHandler` must NOT stay uninitialized; sending `Boost::INTERACTION` and `Mode::LAUNCH` must measurably update `/sys/devices/system/cpu/cpu0/cpufreq/interactive/boost`, `cluster0_core_min_limit`, and `scene_boost_dfs` in SELinux Enforcing without ever touching `scaling_max_freq` (pinned in Task 3 live verification).
4. **Lockscreen swipe / `composer@2.1-service` + `thermald` + `libimpl-ril` after retiring `combined@1.0-service` and `vendor.unisoc.hardware.power-service`:** Swiping/unlocking, opening Camera, and maintaining `Tele2 RU (HSPA)` cellular + `thermald` running must show 0 crashes, 0 restarting services, and 0 `libpowerhal_cli` / `IExtThermal` aborts (pinned in Task 3 live verification).
5. **`system_ext` VM sysctl application & LMKD PSI activation:** `/proc/sys/vm/{swappiness,page-cluster,dirty_bytes,dirty_background_bytes,watermark_scale_factor}` and `/sys/block/mmcblk0/queue/read_ahead_kb` must actually hold target values post-boot with 0 `vendor_init` / `init` AVCs (pinned in Task 4 live verification).

---

## File Structure Map

### Repo 1: `plushie-neko/android_hardware_sprd` (new, `/Users/milk/spd/hardware_sprd`, synced to `hardware/sprd`)
- `Android.bp` — top-level `soong_namespace {}`
- `light/Android.bp`, `light/{BacklightDevice,Devices,LedDevice,Lights,RgbLedDevice,Utils}.{h,cpp}`, `light/service.cpp`, `light/android.hardware.light-service.sprd.{rc,xml}` — AIDL V1 Lights HAL for `sprd_backlight` + `sc27xx:{red,green,blue}`
- `vibrator/Android.bp`, `vibrator/{Vibrator.h,Vibrator.cpp,service.cpp}`, `vibrator/android.hardware.vibrator-service.sprd.{rc,xml}` — AIDL V1 Vibrator HAL for `sc27xx:vibrator` Linux Input `FF_RUMBLE`
- `memtrack/Android.bp`, `memtrack/memtrack_sprd.c` — clean OSS `memtrack.sp7731e` libhardware module
- `power-libperfmgr/Android.bp`, `power-libperfmgr/aidl/{Power.h,Power.cpp,PowerExt.h,PowerExt.cpp,service.cpp,android.hardware.power-service.sprd-libperfmgr.rc,android.hardware.power-service.sprd-libperfmgr.xml}`, `power-libperfmgr/disp-power/{InteractionHandler.h,InteractionHandler.cpp}` — AIDL V1 `libperfmgr` Power HAL with timer-based `INTERACTION` fallback

### Repo 2: `plushie-neko/android_device_zte_P731F21` (`/Users/milk/spd/lineage_device_zte_P731F21`)
- Modify: `BoardConfig.mk`, `device.mk`, `system.prop`, `proprietary-files.txt`
- Modify: `rootdir/Android.bp`, `rootdir/Android.mk`, `rootdir/etc/init/init.md.rc`, `rootdir/etc/hw/init.vendor.rc`, `rootdir/etc/hw/init.ram.rc`, `rootdir/etc/ueventd.sp7731e_1h10.rc`
- Remove superseded `.rc` files in `rootdir/etc/init/` and superseded VINTF fragments in `vintf/manifest/`
- Create: `configs/powerhint.json`, `configs/thermal_info_config.json`, `rootdir/etc/init.P731F21.perf.rc` (installed to `system_ext/etc/init/`)
- Modify/Create SEPolicy in `sepolicy/vendor/`: `file_contexts`, `genfs_contexts`, `hwservice_contexts`, `hal_light_default.te`, `hal_vibrator_default.te`, `hal_memtrack_default.te`, `hal_thermal_default.te`, `hal_power_default.te` (remove `hal_combined_default.te`)

### Repo 3: `plushie-neko/proprietary_vendor_zte_P731F21` (`/Users/milk/spd/lineage_vendor_zte_P731F21`)
- Modify: `P731F21-vendor.mk` & delete replaced prebuilt HALs + 116 dead charger PNGs + dead VTS/factory/engpc libs from `proprietary/`

---

### Task 1 (Wave 1): Source-Build AOSP Wrapper HALs & Purge Dead Vendor Blobs

**Files:**
- Modify: `device/zte/P731F21/device.mk`, `BoardConfig.mk`, `proprietary-files.txt`, `rootdir/Android.bp`, `rootdir/Android.mk`
- Delete (superseded by Soong `init_rc` / `vintf_fragments`):
  - `rootdir/etc/init/android.hardware.audio.service.rc`
  - `rootdir/etc/init/android.hardware.drm@1.3-service-lazy.clearkey.rc`
  - `rootdir/etc/init/android.hardware.graphics.allocator@2.0-service.rc`
  - `rootdir/etc/init/android.hardware.graphics.composer@2.1-service.rc`
  - `rootdir/etc/init/android.hardware.health@2.1-service.rc`
  - `rootdir/etc/init/android.hardware.media.omx@1.0-service.rc` (keep `unisoc.media.omx@1.0-service.rc` `override`!)
  - `rootdir/etc/init/android.hardware.power.stats@1.0-service.rc`
  - `rootdir/etc/init/android.hardware.sensors@1.0-service.rc`
  - `rootdir/etc/init/rebootescrow-default.rc`
  - `vintf/manifest/android.hardware.health@2.1.xml`, `manifest_android.hardware.drm@1.3-service.clearkey.xml`, `android.hardware.power.stats@1.0-service-mock.xml`, `rebootescrow-default.xml`
- Modify: `vendor/zte/P731F21/P731F21-vendor.mk` and remove replaced prebuilts + 116 legacy `vendor/etc/res/images/*` + `libvtswidevine.so` + `lib_factorytest_ft2.so` + `libengpc_adapt.so` + `libengpcctl.so` + `libbluetooth_audio_session_unisoc.so`

**Interfaces:**
- Produces: Source-built `health@2.1`, `clearkey@1.3-lazy`, `cas@1.2-lazy`, `power.stats@1.0-mock`, `rebootescrow`, `renderscript@1.0`, `audio` service + `@6.0-impl` + `usb`/`r_submix`/`primary`/`bluetooth` + `bluetooth.audio@2.0-impl`, `sensors@1.0`, `graphics.{allocator@2.0,mapper@2.1,composer@2.1}`, `media.omx@1.0` in `/vendor`.

- [ ] **Step 1: Add source-built AOSP HAL packages to `device.mk` and clean superseded VINTF/init entries**
  - Add to `PRODUCT_PACKAGES` in `device.mk`:
    - `android.hardware.health@2.1-service`, `android.hardware.health@2.1-impl`, `android.hardware.health@2.1-impl.recovery`
    - `android.hardware.drm@1.3-service-lazy.clearkey`, `android.hardware.cas@1.2-service-lazy`
    - `android.hardware.power.stats@1.0-service.mock`, `android.hardware.rebootescrow-service.default`, `android.hardware.renderscript@1.0-impl`
    - `android.hardware.audio.service`, `android.hardware.audio@6.0-impl`, `android.hardware.audio.effect@6.0-impl`, `audio.primary.default`, `audio.r_submix.default`, `audio.usb.default`, `audio.bluetooth.default`, `android.hardware.bluetooth.audio@2.0-impl`
    - `android.hardware.sensors@1.0-service`, `android.hardware.sensors@1.0-impl`
    - `android.hardware.graphics.allocator@2.0-service`, `android.hardware.graphics.allocator@2.0-impl`, `android.hardware.graphics.mapper@2.0-impl-2.1`, `android.hardware.graphics.composer@2.1-service`
    - `android.hardware.media.omx@1.0-service`
  - Remove the 9 superseded `.rc` files from `rootdir/etc/init/`, `rootdir/Android.bp`, and `rootdir/Android.mk` (keeping `unisoc.media.omx@1.0-service.rc` so its `override` applies cleanly on top of AOSP's `android.hardware.media.omx@1.0-service.rc`).
  - Remove the 4 VINTF fragments now installed automatically by Soong (`android.hardware.health@2.1.xml`, `manifest_android.hardware.drm@1.3-service.clearkey.xml`, `android.hardware.power.stats@1.0-service-mock.xml`, `rebootescrow-default.xml`) from `BoardConfig.mk` `DEVICE_MANIFEST_FILE` and `vintf/manifest/`.

- [ ] **Step 2: Purge replaced prebuilts and dead blobs from `proprietary-files.txt` and `proprietary_vendor_zte_P731F21`**
  - Verify via `readelf -d` / `grep` that zero remaining proprietary blobs reference any file being removed.
  - Remove the ~22 replaced AOSP HAL binaries/libs + `libbluetooth_audio_session_unisoc.so` + 116 `vendor/etc/res/images/*` + `libvtswidevine.so` + `lib_factorytest_ft2.so` + `libengpc_adapt.so` + `libengpcctl.so` from `proprietary-files.txt`, `P731F21-vendor.mk`, and `proprietary/`.
  - Verify exact 1:1 parity between `proprietary-files.txt`, `P731F21-vendor.mk`, and `find proprietary -type f`.

- [ ] **Step 3: Commit & push Wave 1 changes, sync ServerHive, and build `mka bootimage vendorimage`**
  - Clean stale prebuilt files from `out/target/product/P731F21/vendor/` that were removed from `P731F21-vendor.mk` (`rm -rf out/target/product/P731F21/vendor/etc/res out/target/product/P731F21/vendor/etc/vintf/manifest` and removed `.so`/binaries) before building so `vendor.img` reflects exact clean state.
  - Run `mka selinux_policy bootimage vendorimage checkvintf` with `AUTO_PATTERN_INITIALIZE=true`.
  - Expected: `build completed successfully`, `checkvintf` PASS, zero duplicate VINTF fragments or init_rc collisions.

- [ ] **Step 4: Gate 1 Live Flash & Enforcing Verification on `b25c1cf9`**
  - Download `vendor.img` (+ `boot.img`), SHA-256 verify, reboot `b25c1cf9` to `fastbootd`, flash `vendor_a` + `boot_a` (preserving `/data`), reboot.
  - Verify live on `b25c1cf9`: `getenforce=Enforcing`, `boot_completed=1`, 0 restarting services, wake+swipe lockscreen with unchanged `composer@2.1-service` PID, Audio 4 ALSA cards + `vbc_eq`, Bluetooth `ON` (`0` crashes, `bluetooth.audio@2.0` registered), Camera 2 devices, Sensors (`ST MC3XXX` + `TP Proximity`), Wi-Fi connected, Cellular `Tele2 RU / HSPA`, Health 2.1 (`dumpsys battery`), and 0 new functional AVCs.

---

### Task 2 (Wave 2a): Create `plushie-neko/android_hardware_sprd` Open-Source HAL Repo

**Files:**
- Create repo `/Users/milk/spd/hardware_sprd` (pushed to `https://github.com/plushie-neko/android_hardware_sprd`, branch `lineage-18.1`):
  - `Android.bp` (`soong_namespace {}`)
  - `light/`: `Android.bp`, `BacklightDevice.{h,cpp}`, `Devices.{h,cpp}`, `LedDevice.{h,cpp}`, `Lights.{h,cpp}`, `RgbLedDevice.{h,cpp}`, `Utils.{h,cpp}`, `service.cpp`, `android.hardware.light-service.sprd.{rc,xml}`
  - `vibrator/`: `Android.bp`, `Vibrator.{h,cpp}`, `service.cpp`, `android.hardware.vibrator-service.sprd.{rc,xml}`
  - `memtrack/`: `Android.bp`, `memtrack_sprd.c`
  - `power-libperfmgr/`: `Android.bp`, `aidl/{Power.h,Power.cpp,PowerExt.h,PowerExt.cpp,service.cpp,android.hardware.power-service.sprd-libperfmgr.rc,android.hardware.power-service.sprd-libperfmgr.xml}`, `disp-power/{InteractionHandler.h,InteractionHandler.cpp}`

**Interfaces:**
- Produces:
  - `android.hardware.light-service.sprd` serving `android.hardware.light.ILights/default` (AIDL V1)
  - `android.hardware.vibrator-service.sprd` serving `android.hardware.vibrator.IVibrator/default` (AIDL V1)
  - `memtrack.sp7731e` (`struct memtrack_module HAL_MODULE_INFO_SYM`) consumed by AOSP `android.hardware.memtrack@1.0-impl`
  - `android.hardware.power-service.sprd-libperfmgr` serving `android.hardware.power.IPower/default` (AIDL V1) using `/vendor/etc/powerhint.json` with timer-based `INTERACTION` fallback

- [ ] **Step 1: Implement `hardware/sprd/light` (AIDL V1 for Android 11)**
  - Port `sprd-oss-devs/android_hardware_sprd/light` to Android 11 AIDL V1 (`android.hardware.light-V1-ndk_platform`):
    - Include `sprd_backlight` in `kBacklightDevices[]`.
    - Include `{"sc27xx:red", "sc27xx:green", "sc27xx:blue", ""}` in `kRgbLedDevices[][]` (solid brightness + software/pattern blink support using `/sys/class/leds/sc27xx:{red,green,blue}/{brightness,max_brightness,trigger}`).
    - `android.hardware.light-service.sprd.rc` runs as `user system`, `group system`, `class hal`, `shutdown critical`, chowns `sprd_backlight` and `sc27xx:{red,green,blue}` nodes on `early-boot`.
    - `android.hardware.light-service.sprd.xml` declares `<hal format="aidl"><name>android.hardware.light</name><fqname>ILights/default</fqname></hal>` (no `<version>2</version>` — Android 11 VINTF AIDL V1 omits version or uses `1`).

- [ ] **Step 2: Implement `hardware/sprd/vibrator` (AIDL V1 Linux Input `FF_RUMBLE`)**
  - `Vibrator` discovers `/dev/input/event*` where `ioctl(fd, EVIOCGNAME(...))` matches `"sc27xx:vibrator"`, uploads `struct ff_effect` (`FF_RUMBLE`, `replay.length = timeoutMs`, `u.rumble.strong_magnitude`) via `EVIOCSFF`, plays via `EV_FF` write, stops via `EV_FF` value `0` + `EVIOCRMFF`.
  - Implements `on(timeoutMs, callback)`, `off()`, `perform(Effect, EffectStrength, callback)` for `CLICK` (25ms), `DOUBLE_CLICK` (30ms), `TICK` (15ms), `THUD` (35ms), `POP` (20ms), `HEAVY_CLICK` (45ms), `getCapabilities` (`CAP_ON_CALLBACK | CAP_PERFORM_CALLBACK`), `getSupportedEffects`, and returns `EX_UNSUPPORTED_OPERATION` cleanly for unsupported optional V1 methods (`setAmplitude`, `compose`, `setExternalControl`).
  - `android.hardware.vibrator-service.sprd.rc` runs as `user system`, `group system input`, `class hal`.

- [ ] **Step 3: Implement `hardware/sprd/memtrack`**
  - Clean `memtrack.sp7731e.so` (`vendor: true`, `relative_install_path: "hw"`) implementing `memtrack_init` and `memtrack_get_memory` (returning `0` / `-EINVAL` cleanly for `MEMTRACK_TYPE_GL` / `MEMTRACK_TYPE_GRAPHICS` without crashing or touching denied debugfs).

- [ ] **Step 4: Implement `hardware/sprd/power-libperfmgr` (AIDL V1 with timer-based `INTERACTION` fallback)**
  - Copy & adapt `hardware/google/pixel/power-libperfmgr` (`aidl/` + `disp-power/InteractionHandler.{h,cpp}`) to `android.hardware.power-service.sprd-libperfmgr` (linking `android.hardware.power-ndk_platform`, `libperfmgr`, `libbase`, `libcutils`, `liblog`, `libutils`, `libbinder_ndk`; drop Pixel-only `DisplayLowPower` and `pixel-power-ext` since `thermal@2.0-service.pixel` is reporting-only!).
  - In `InteractionHandler::Init()`: if neither `/sys/class/drm/card0/device/idle_state` nor `/sys/class/graphics/fb0/idle_state` exists, initialize in **timer-only fallback mode** (`mIdleStateFd = -1`, `mState = INTERACTION_STATE_IDLE`) so `Acquire(duration_ms)` calls `HintManager::GetInstance()->DoHint("INTERACTION", std::chrono::milliseconds(duration_ms))` directly instead of silently returning!
  - `android.hardware.power-service.sprd-libperfmgr.rc` runs as `user root` (or `system` with chown'd cpufreq/cpuhotplug/devfreq nodes — use `user system`, `group system` and chown `/sys/devices/system/cpu/cpuhotplug/passion_mode` + `/sys/devices/system/cpu/cpu0/cpufreq/interactive/boost` + `/sys/class/devfreq/scene-frequency/sprd-governor/scene_boost_dfs` cleanly on `init`/`boot`!).

- [ ] **Step 5: Push `plushie-neko/android_hardware_sprd` and sync onto ServerHive**
  - Create GitHub repo `plushie-neko/android_hardware_sprd` (public) via `gh repo create` (or push if pre-created), push `lineage-18.1`, and add it to ServerHive `.repo/local_manifests/P731F21.xml` (`hardware/sprd`) + `git clone` / `repo sync`.

---

### Task 3 (Wave 2b): Integrate `hardware/sprd` + `thermal@2.0-service.pixel`, Retire `combined@1.0` & `power-service`, Gate 2 Verify

**Files:**
- Create: `device/zte/P731F21/configs/powerhint.json`, `device/zte/P731F21/configs/thermal_info_config.json`
- Modify: `device/zte/P731F21/device.mk`, `BoardConfig.mk`, `proprietary-files.txt`, `vintf/device_framework_matrix.xml`, `rootdir/Android.{bp,mk}`
- Delete: `vintf/manifest/combinedservice.xml`, `vintf/manifest/vendor-power-default.xml`, `rootdir/etc/init/vendor.sprd.hardware.combined@1.0-service.rc`, `rootdir/etc/init/vendor-power-default.rc`, `sepolicy/vendor/hal_combined_default.te`
- Create/Modify SEPolicy in `sepolicy/vendor/`: `file_contexts`, `genfs_contexts`, `hwservice_contexts`, `hal_light_default.te`, `hal_vibrator_default.te`, `hal_memtrack_default.te`, `hal_thermal_default.te`, `hal_power_default.te`
- Modify: `vendor/zte/P731F21/P731F21-vendor.mk` & delete `vendor.sprd.hardware.combined@1.0-service`, `vendor.unisoc.hardware.power-service`, `vibrator.sp7731e.so`, `memtrack.sp7731e.so`, `vendor.sprd.hardware.thermal@2.0-impl.so`, `vendor.sprd.hardware.thermal@2.0.so` (if unused by any remaining ELF), `power_resource_file_info.xml`, `power_scene_config.xml`, `power_scene_id_define.txt`

**Interfaces:**
- Consumes: All 4 `hardware/sprd` modules from Task 2 + in-tree `android.hardware.memtrack@1.0-{service,impl}` + `android.hardware.thermal@2.0-service.pixel`.
- Produces: Complete OSS Light, Vibrator, Memtrack, Power (`libperfmgr`), and Thermal 2.0 stack in SELinux Enforcing.

- [ ] **Step 1: Author `configs/powerhint.json` and `configs/thermal_info_config.json`**
  - `powerhint.json`:
    - Nodes:
      - `CPUMinFreq`: `/sys/devices/system/cpu/cpu0/cpufreq/scaling_min_freq` (`["768000", "1000000", "1200000", "1300000"]`, `DefaultIndex: 0`, `ResetOnInit: true`)
      - `InteractiveBoost`: `/sys/devices/system/cpu/cpu0/cpufreq/interactive/boost` (`["0", "1"]`, `DefaultIndex: 0`, `ResetOnInit: true`)
      - `InteractiveHispeed`: `/sys/devices/system/cpu/cpu0/cpufreq/interactive/hispeed_freq` (`["1300000", "1100000", "768000"]`, `DefaultIndex: 0`, `ResetOnInit: true`)
      - `InteractiveIoIsBusy`: `/sys/devices/system/cpu/cpu0/cpufreq/interactive/io_is_busy` (`["0", "1"]`, `DefaultIndex: 0`, `ResetOnInit: true`)
      - `CoreMinLimit`: `/sys/devices/system/cpu/cpuhotplug/cluster0_core_min_limit` (`["1", "2", "4"]`, `DefaultIndex: 0`, `ResetOnInit: true`)
      - `PassionMode`: `/sys/devices/system/cpu/cpuhotplug/passion_mode` (`["0", "1"]`, `DefaultIndex: 0`, `ResetOnInit: true`)
      - `DDRBoost`: `/sys/class/devfreq/scene-frequency/sprd-governor/scene_boost_dfs` (`["", "max"]`, `DefaultIndex: 0`, `ResetOnInit: false`) — note verify empty write vs exit behavior on live device! (Actually `scene_boost_dfs` accepts `"max"` / `"0"` or `"min"` — inspect live `cat /sys/class/devfreq/scene-frequency/sprd-governor/scene_boost_dfs` before finalizing!)
    - Actions: `INTERACTION` (`InteractiveBoost=1`, `InteractiveIoIsBusy=1`, `CoreMinLimit=4`), `LAUNCH` (`CPUMinFreq=1300000`, `InteractiveBoost=1`, `CoreMinLimit=4`, `DDRBoost=max`), `EXPENSIVE_RENDERING` (`CPUMinFreq=1200000`, `CoreMinLimit=4`), `FIXED_PERFORMANCE` (`CPUMinFreq=1300000`, `InteractiveBoost=1`, `CoreMinLimit=4`, `DDRBoost=max`), `LOW_POWER` (`InteractiveHispeed=768000`, `PassionMode=1`), `DISPLAY_INACTIVE` (`InteractiveHispeed=768000`, `PassionMode=1`, `CoreMinLimit=1`). **Never touches `scaling_max_freq` or `cluster0_core_max_limit`.**
  - `thermal_info_config.json`:
    - Reporting-only (`SendPowerHint: false`, `SendCallback: true`, `PollingDelay: 5000`, `PassiveDelay: 10000`):
      - `cpu-thmzone` (`Type: CPU`, `Multiplier: 0.001`, thresholds `[70, 78, 85, 92, 100, 105, 110]`)
      - `board-thmzone` (`Type: SKIN`, `Multiplier: 0.001`, thresholds `[38, 42, 46, 50, 54, 58, 62]`)
      - `battery` (`Type: BATTERY`, reading `battery` power_supply / thermal or `Multiplier: 0.001` — verify pixel thermal `thermal-helper.cpp` expects `/sys/class/thermal/thermal_zone*` names!)

- [ ] **Step 2: Wire packages, namespaces, VINTF, and SEPolicy**
  - Add `hardware/sprd` to `PRODUCT_SOONG_NAMESPACES` in `device.mk`.
  - Add `android.hardware.light-service.sprd`, `android.hardware.vibrator-service.sprd`, `android.hardware.memtrack@1.0-service`, `android.hardware.memtrack@1.0-impl`, `memtrack.sp7731e`, `android.hardware.power-service.sprd-libperfmgr`, `android.hardware.thermal@2.0-service.pixel`, plus `PRODUCT_COPY_FILES` for `powerhint.json` and `thermal_info_config.json` to `device.mk`.
  - Remove `combinedservice.xml` and `vendor-power-default.xml` from `BoardConfig.mk` `DEVICE_MANIFEST_FILE`, remove `vendor.sprd.hardware.thermal` from `vintf/device_framework_matrix.xml`, remove superseded `.rc` files from `rootdir/Android.{bp,mk}`.
  - Update `sepolicy/vendor/file_contexts` to map the new `/vendor/bin/hw/android.hardware.{light-service.sprd,vibrator-service.sprd,power-service.sprd-libperfmgr,thermal@2.0-service.pixel}` binaries to standard `hal_{light,vibrator,power,thermal}_default_exec`, remove `hal_combined_default.te`, and add minimal scoped allow rules in `hal_light_default.te`, `hal_vibrator_default.te`, `hal_memtrack_default.te`, `hal_thermal_default.te`, and `hal_power_default.te` (plus `genfs_contexts` for `cpuhotplug` if needed).
  - Remove retired prebuilts from `proprietary-files.txt` and `proprietary_vendor_zte_P731F21`.

- [ ] **Step 3: Build `mka selinux_policy vendorimage checkvintf` on ServerHive**
  - Clean retired files from `out/target/product/P731F21/vendor/` first.
  - Expected: `build completed successfully`, `checkvintf` PASS, all `sepolicy_tests` + `treble_sepolicy_tests` PASS.

- [ ] **Step 4: Gate 2 Live Flash & Enforcing Verification on `b25c1cf9`**
  - Flash `vendor_a` via `fastbootd`, reboot, verify:
    - `getenforce=Enforcing`, `boot_completed=1`, **0 restarting services** (`thermald`, `vendor.ril-daemon`, `vendor.modem_control`, `vendor.cp_diskserver`, all 5 new OSS HAL services `running`).
    - **Light:** Toggle backlight via `settings put system screen_brightness` and verify `/sys/class/backlight/sprd_backlight/brightness` changes; verify `sc27xx:{red,green,blue}` accessible to `hal_light_default`.
    - **Vibrator:** Run `cmd vibrator vibrate 100` — verify zero errors/AVCs and `sc27xx:vibrator` `FF_RUMBLE` succeeds.
    - **Power (`libperfmgr`):** Run `dumpsys android.hardware.power.IPower/default` and trigger wake+swipe — verify `INTERACTION` and `LAUNCH` hints are initialized (`NOT` uninitialized!) and actively toggle `interactive/boost` / `cluster0_core_min_limit` while `scaling_max_freq` stays untouched.
    - **Thermal:** Run `dumpsys thermalservice` — verify real live Celsius readings for `cpu-thmzone` and `board-thmzone`, `SendPowerHint=false`, and `thermald` running with 0 crashes.
    - **Memtrack:** Run `dumpsys meminfo` — verify zero memtrack errors/AVCs.
    - **Regression check:** Lockscreen swipe (`composer@2.1-service` unchanged PID), Camera (2 devices), Audio, Wi-Fi, BT, Cellular `Tele2 RU / HSPA`, zero new functional AVCs.

---

### Task 4 (Wave 3a): 1 GB RAM & Performance Optimizations + Init/Ueventd Cleanup

**Files:**
- Create: `device/zte/P731F21/rootdir/etc/init.P731F21.perf.rc` (installed via `prebuilt_etc` `system_ext_specific: true` to `/system_ext/etc/init/init.P731F21.perf.rc`)
- Modify: `device/zte/P731F21/rootdir/Android.bp`, `device.mk`, `system.prop`
- Modify: `device/zte/P731F21/rootdir/etc/init/init.md.rc`, `rootdir/etc/hw/init.vendor.rc`, `rootdir/etc/hw/init.ram.rc`, `rootdir/etc/ueventd.sp7731e_1h10.rc`

**Interfaces:**
- Produces: Active `vm.swappiness=100`, `vm.page-cluster=0`, `vm.dirty_background_bytes=8388608`, `vm.dirty_bytes=25165824`, `vm.watermark_scale_factor=125`, `mmcblk0` `read_ahead_kb=128`, tuned PSI LMKD props, clean init/ueventd parse with 0 warnings.

- [ ] **Step 1: Add `init.P731F21.perf.rc` in `system_ext/etc/init/` and tune `system.prop`**
  - Create `rootdir/etc/init.P731F21.perf.rc` (`on property:sys.boot_completed=1`):
    - `write /proc/sys/vm/swappiness 100`
    - `write /proc/sys/vm/page-cluster 0`
    - `write /proc/sys/vm/dirty_background_bytes 8388608`
    - `write /proc/sys/vm/dirty_bytes 25165824`
    - `write /proc/sys/vm/watermark_scale_factor 125`
    - `write /sys/block/mmcblk0/queue/read_ahead_kb 128`
  - Register `init.P731F21.perf.rc` in `rootdir/Android.bp` (`system_ext_specific: true`, `sub_dir: "init"`) and add to `PRODUCT_PACKAGES` in `device.mk`.
  - Update `system.prop`:
    - `ro.lmk.psi_partial_stall_ms=70`
    - `ro.lmk.thrashing_limit=50`
    - `ro.lmk.thrashing_limit_decay=25`
    - Tuned HWUI low-RAM caches (`ro.hwui.texture_cache_size=24`, `ro.hwui.layer_cache_size=16`, `ro.hwui.path_cache_size=4`, `ro.hwui.r_buffer_cache_size=2`, `ro.hwui.drop_shadow_cache_size=2`).

- [ ] **Step 2: Clean broken/dead blocks in `init.md.rc`, `init.vendor.rc`, `init.ram.rc`, and `ueventd.sp7731e_1h10.rc`**
  - `init.md.rc`: Remove broken `persist.sys.thermal.ipa` triggers (lines 180–185), conflicting `go.rc` `dalvik.vm.heapgrowthlimit 128m` block, dead `vendor.ylog_lite` / `bugreport` / legacy `p2p_supplicant` blocks, and blocked `/proc/sys/vm/*` writes that now live in `init.P731F21.perf.rc`.
  - `init.vendor.rc`: Remove nonexistent DTS Eagle copy block, `0777` `smartpa_cali_data`, and unrelated `ums9620_2h10` / `s9863a1h10` triggers.
  - `init.ram.rc`: Remove broken `count=ZRAM_SIZE` and unprefixed `sys/module/emem` lines (and redundant `/proc/sys/vm/*` writes now cleanly applied by `init.P731F21.perf.rc`).
  - `ueventd.sp7731e_1h10.rc`: Strip CRLF line endings and duplicate entries.

- [ ] **Step 3: Commit, push, build `system_extimage vendorimage`, flash & benchmark on `b25c1cf9`**
  - Verify live on `b25c1cf9`:
    - `cat /proc/sys/vm/{swappiness,page-cluster,dirty_background_bytes,dirty_bytes,watermark_scale_factor}` == `100`, `0`, `8388608`, `25165824`, `125`
    - `cat /sys/block/mmcblk0/queue/read_ahead_kb` == `128`
    - `getprop ro.lmk.psi_partial_stall_ms` == `70`
    - Zero `init` parse errors on `init.md.rc`, `init.vendor.rc`, `init.ram.rc`; zero `vendor_init` `/proc/sys/vm` AVCs!
    - Capture `free -m`, `dumpsys meminfo` (total vendor PSS vs baseline), and cold-launch timings (`am start -W com.android.settings/.Settings`, `org.lineageos.recorder`, `com.android.camera2`).

---

### Task 5 (Wave 3b): Final Clean `mka bacon`, Whole-Branch Review, Archive & Docs

**Files:**
- Local archive: `/Users/milk/spd/work/lineage18_out/` (all 6 final verified artifacts)
- Docs: `/Users/milk/spd/ZTE_Blade_L9_P731F21_Notes.md`, progress ledger

- [ ] **Step 1: Run fresh whole-branch code review across all 3 repos (`android_device_zte_P731F21`, `proprietary_vendor_zte_P731F21`, `android_hardware_sprd`)**
  - Fix any legitimate Critical/Minor findings before final build.

- [ ] **Step 2: Run ONE final clean `mka bacon` on ServerHive**
  - Verify `checkvintf`, `sepolicy_tests`, `treble_sepolicy_tests`, `boot.img` exact `36,700,160` B (`SHA256_RSA4096`, `Rollback Index: 1`), `200` DPI, `480×160` bootanim, `Recorder`, offline charger `/res/values/charger/animation.txt` (`percent_display`), `vbc_eq` symlink, zero `bootlog.sh`, and dynamic partition headroom.

- [ ] **Step 3: Download & SHA-256 verify all 6 final artifacts to `/Users/milk/spd/work/lineage18_out/`**
  - Flash all 5 updated partition images in-place onto `b25c1cf9` (preserving `/data`) and run complete end-to-end SELinux Enforcing verification suite.

- [ ] **Step 4: Update [`ZTE_Blade_L9_P731F21_Notes.md`](file:///Users/milk/spd/ZTE_Blade_L9_P731F21_Notes.md) and progress ledger**
  - Record final commits across all 4 repos, new artifact SHA-256 checksums, prebuilt count drop (before vs after), and live RAM/performance benchmark delta.
