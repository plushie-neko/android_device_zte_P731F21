# Design: Open-Source HAL Migration (`hardware/sprd` + AOSP) & 1 GB RAM Performance Optimization for ZTE Blade L9 (`P731F21`)

**Date:** 2026-11-29  
**Target Device:** ZTE Blade L9 (`P731F21` / `P731F21_1`, Unisoc SC7731E / `sp7731e_1h10` / `pike2`, 32-bit `armeabi-v7a`, 1 GB RAM, 32 GB eMMC)  
**Base OS:** LineageOS 18.1 Go (Android 11 / API 30 / VNDK 30) + inline monolithic `4.14.193+` BakaSU (`SELinux Enforcing`)  
**Reference Upstream:** [`sprd-oss-devs/android_hardware_sprd`](https://github.com/sprd-oss-devs/android_hardware_sprd), [`sprd-oss-devs/android_device_realme_ums512-common`](https://github.com/sprd-oss-devs/android_device_realme_ums512-common), AOSP `hardware/interfaces`, and `hardware/google/pixel/{power-libperfmgr,thermal}`

---

## 1. Intent & Why

Our initial LineageOS 18.1 Go bring-up (`bdb6863`) works end-to-end in SELinux Enforcing, but still relies on ~40 stock ZTE/Unisoc prebuilt HAL binaries/libraries in `proprietary_vendor_zte_P731F21` plus ~120 leftover dead blobs and stock init scripts (and `vendor_init` SELinux denials are silently blocking all VM/zRAM sysctl tuning in `init.ram.rc`).

This project cleans up the device and vendor trees by replacing every safely replaceable prebuilt HAL with open-source AOSP / LineageOS / `hardware/sprd` implementations, purging unused proprietary blobs, and applying verified **1 GB RAM and UI responsiveness optimizations** so the ROM outperforms stock while laying a clean foundation for an eventual experimental bump to Android 12 (LineageOS 19.1).

---

## 2. Live Hardware Telemetry Baseline (`b25c1cf9` @ `bdb6863`)

Observed directly on `b25c1cf9` prior to migration:
- **RAM & zRAM:** `915 MiB` usable RAM (`886 MiB` used, `29 MiB` free), `824 MiB` LZ4 zRAM (`105 MiB` used).
- **VM sysctls (currently stuck at kernel defaults due to `vendor_init` denials):** `vm.swappiness=60`, `vm.page-cluster=0`, `vm.dirty_bytes=0`, `vm.dirty_background_bytes=0`, `vm.watermark_scale_factor=10`.
- **LMKD (Go PSI defaults currently active):** `ro.lmk.use_minfree_levels=false`, `ro.lmk.kill_heaviest_task=true`, `ro.lmk.psi_partial_stall_ms=150`, `ro.lmk.psi_complete_stall_ms=550`, `ro.lmk.swap_free_low_percentage=20`.
- **CPU / Hotplug / DDR:**
  - `scaling_available_frequencies`: `768000 900000 1000000 1100000 1150000 1200000 1300000` (governor: `interactive`, active range `768000`–`1300000`).
  - `interactive/`: `boost`, `boostpulse`, `boostpulse_duration`, `hispeed_freq`, `io_is_busy`, `target_loads`, `above_hispeed_delay`, `min_sample_time`, `timer_rate`, `timer_slack`.
  - `cpuhotplug/`: `cluster0_core_min_limit`, `cluster0_core_max_limit`, `passion_mode`, `dynamic_load_disable`, `boostpulse`.
  - DDR devfreq: `/sys/class/devfreq/scene-frequency/sprd-governor/scene_boost_dfs`.
- **Thermal zones:** `thermal_zone0` = `board-thmzone` (`mC`), `thermal_zone1` = `cpu-thmzone` (`mC`), `thermal_zone2` = `cas` (non-temperature virtual zone — excluded); battery temp at `/sys/class/power_supply/battery/temp` (`0.1°C`).
- **Lights & Vibrator:**
  - Backlight: `/sys/class/backlight/sprd_backlight/{brightness,max_brightness}` (`max=255`).
  - RGB LEDs: `/sys/class/leds/sc27xx:{red,green,blue}/{brightness,max_brightness,trigger}` (`max=255`, supports `pattern` trigger).
  - Vibrator: `/dev/input/event3` (`Name="sc27xx:vibrator"`, Linux Input Force-Feedback `FF_RUMBLE`).

---

## 3. Goals, Non-Goals & Anti-Goals

### Goals
1. **Replace all standard AOSP wrapper HALs from source:** Health 2.1, ClearKey DRM 1.3, CAS 1.2, Power Stats mock, RebootEscrow, RenderScript, Audio service + `@6.0-impl` + `usb`/`r_submix`/`bluetooth`, Sensors `@1.0` wrapper, Graphics Allocator/Mapper/Composer wrappers, and `media.omx@1.0-service`.
2. **Create a clean, reusable `hardware/sprd` repository** (`plushie-neko/android_hardware_sprd`, branch `lineage-18.1`, modeled on `sprd-oss-devs/android_hardware_sprd`) hosting Unisoc SC7731E open-source HALs:
   - `android.hardware.light-service.sprd` (AIDL V1, driving `sprd_backlight` + `sc27xx:{red,green,blue}`)
   - `android.hardware.vibrator-service.sprd` (AIDL V1, driving `sc27xx:vibrator` Linux Input `FF_RUMBLE`)
   - `android.hardware.memtrack@1.0-service` + `memtrack.sp7731e` (OSS libhardware module)
   - `android.hardware.power-service.sprd-libperfmgr` (adapted from `hardware/google/pixel/power-libperfmgr` with a clean timer-based `INTERACTION` fallback since `sprd-drm` does not expose a Pixel `idle_state` sysfs node)
3. **Replace Unisoc `vendor.sprd.hardware.combined@1.0-service` and `vendor.unisoc.hardware.power-service`:**
   - **Power:** `android.hardware.power-service.sprd-libperfmgr` with a custom SC7731E `/vendor/etc/powerhint.json` driving `interactive/boost`, `io_is_busy`, `scaling_min_freq`, `cpuhotplug/cluster0_core_min_limit`, `passion_mode`, and DDR `scene_boost_dfs` (deliberately omitting `scaling_max_freq` and `cluster0_core_max_limit` so it never conflicts with `thermald`).
   - **Thermal:** `android.hardware.thermal@2.0-service.pixel` (in-tree `hardware/google/pixel/thermal`) configured as **telemetry/reporting-only** (`SendPowerHint: false`) reading `cpu-thmzone`, `board-thmzone`, and `battery`, leaving Unisoc's `thermald` + kernel IPA as the single thermal-throttling authority.
4. **Purge dead/replaced vendor blobs & stock init bloat:** Remove all replaced prebuilt HAL binaries/libs, 116 legacy Unisoc charger PNGs, unused VTS/factory/engpc libs, duplicate `cas@1.2`, and broken/dead sections in `init.md.rc`, `init.vendor.rc`, `init.ram.rc`, and `ueventd.sp7731e_1h10.rc`.
5. **Beat stock ROM performance on 1 GB RAM:**
   - Apply VM & zRAM sysctl tuning from a `system_ext` init `.rc` (executes in `init` domain, zero SELinux denials): `swappiness=100`, `page-cluster=0`, `dirty_background_bytes=8388608`, `dirty_bytes=25165824`, `watermark_scale_factor=125`, and `mmcblk0` read-ahead `128 KB`.
   - Tighten PSI-based LMKD responsiveness (`ro.lmk.psi_partial_stall_ms=70`, `ro.lmk.thrashing_limit=50`, `ro.lmk.thrashing_limit_decay=25`) and tune HWUI low-RAM caches alongside real touch/launch CPU+DDR boost in `powerhint.json`.
6. **Maintain 100% live hardware parity in SELinux Enforcing** on `b25c1cf9` (`getenforce=Enforcing`, zero restarting services, zero regressions across Display/Touch, Lockscreen, Cellular/Dual-SIM, Wi-Fi including WPA3/SoftAP, BT, Camera+Torch, Audio, Sensors, GNSS, Vibrator, LEDs, Backlight, Offline Charger percentages, FBE v2 + Keymaster 4.1, BakaSU).

### Non-Goals
- Replacing deep SoC-proprietary vendor drivers/HALs without open-source BSP: `camera.sp7731e.so` + ISP/3A stack, `gralloc.sp7731e.so` / `hwcomposer.sp7731e.so` / `dpu` / `gsp` / `libGLES_mali.so`, `audio.primary.sp7731e.so`, `urild` / `modem_control` / `cp_diskserver`, Trusty Keymaster 4.1 / Gatekeeper 1.0, `gnss@2.1` / `gpsd`, `bluetooth@1.1-service.unisoc`, `vendor.sprd.hardware.boot@1.1-service` (`unisoc.bootctrl.so`), `android.hardware.wifi@1.0-service-lazy` (`libwifi-hal.so`), `android.hardware.camera.provider@2.4-impl-sprd.so`.
- Replacing `vendor/bin/hw/{wpa_supplicant,hostapd}`: kernel `sc2332` is a FullMAC `.connect`-only driver advertising `NL80211_FEATURE_SAE` that relies on Unisoc in-core `driver_nl80211.c` OUI `40:45:DA:02` patches for WPA3-SAE, OWE, and `SPRD_SOFT_RESET` (outside `lib_driver_cmd_sprdwl`). Keeping the prebuilt supplicant/hostapd avoids regressing modern WPA3 APs and SoftAP.
- Upgrading to Android 12 / LineageOS 19.1 or modifying `android_kernel_zte_P731F21` in this task.

### Anti-Goals
- **No memory/responsiveness regressions:** Net **usable app RAM headroom** and **total vendor PSS** must remain lean (standard separate OSS HALs add only ~1.5–3 MiB combined PSS, offset by `swappiness=100`, `dirty_*`, and PSI LMKD; no redundant services left running alongside replacements).
- **No dual thermal-throttling writers:** `power-libperfmgr` and `thermal@2.0-service.pixel` must never overwrite `scaling_max_freq` or `cluster0_core_max_limit` controlled by `thermald` / kernel IPA.
- **No Permissive mode or broad SEPolicy wildcards**, and **never touch `miscdata`, `vbmeta_a`, or wipe `/data`**.

---

## 4. Constraints

1. **Android 11 / VNDK 30 ABI & AIDL V1:** LineageOS 18.1 uses `android.hardware.light-V1-ndk_platform`, `android.hardware.vibrator-V1-ndk_platform`, and `android.hardware.power-V1-ndk_platform` (whereas `sprd-oss-devs` `lineage-21` targets newer AIDL V2 `-V2-ndk`). Ported code must target Android 11 AIDL V1.
2. **Verified Proprietary Reverse Dependencies:**
   - `libpowerhal_cli.so` (linked by `hwcomposer.sp7731e.so`, `camera.sp7731e.so`, `libaudiomiscctl.so`, `libimpl-ril.so`) calls `AServiceManager_getService` + `getExtension()` for `IVendorPower` and gracefully logs `mIVendorPower is nullptr` without aborting when absent. Keep `libpowerhal_cli.so` and `vendor.unisoc.hardware.power-V1-ndk_platform.so` in vendor for `DT_NEEDED` resolution.
   - `libimpl-ril.so` and `thermald` reference `vendor.sprd.hardware.thermal`; keep `vendor.sprd.hardware.thermal@{1.0,2.0}.so` if `DT_NEEDED` and verify zero crash/restart loops when `IExtThermal` is retired.
   - `android.hardware.media.omx@1.0-service` retains our `unisoc.media.omx@1.0-service.rc` `override` for Unisoc VSP/JPG hardware codec groups.
3. **Build Environment:** ServerHive RBE (`AUTO_PATTERN_INITIALIZE=true`, `TMPDIR=$HOME/tmp`). Changes ship cleanly across `plushie-neko/android_device_zte_P731F21`, `plushie-neko/proprietary_vendor_zte_P731F21`, and `plushie-neko/android_hardware_sprd`.

---

## 5. Approaches Considered

| Approach | Summary | Tradeoffs |
|---|---|---|
| **Approach A** | Source-build ~20 AOSP wrapper HALs + purge ~120 dead blobs + 1 GB RAM / PSI LMKD / VM tuning; keep Unisoc `combined@1.0` and `power-service`. | Lowest risk, 0 extra HAL processes; leaves Light/Vibrator/Thermal/Memtrack/Power proprietary. |
| **Approach B (Selected)** | Everything in Approach A **plus** create `plushie-neko/android_hardware_sprd` (`light`, `vibrator`, `memtrack`, adapted `power-libperfmgr`) + reporting-only `thermal@2.0-service.pixel`, dropping `combined@1.0-service` and `vendor.unisoc.hardware.power-service`. | Cleanest upstream-style trees, real `powerhint.json` touch/launch CPU+DDR boost, strong Android 12 readiness. Adds ~1.5–3 MiB total vendor PSS (easily offset by VM/zRAM/LMKD tuning); verified safely across 3 staged live waves. |
| **Approach C** | Approach B plus replacing `boot@1.1`, `wifi@1.0`, `wpa_supplicant`/`hostapd`, and `camera.provider@2.4`. | High breakage risk (`unisoc.bootctrl.so` misc slot metadata, `sc2332` WPA3-SAE OUI patches, `libwifi-hal.so` `sprdwl_ng` bridge). |

---

## 6. Architecture & Staged Wave Plan

### Wave 1 — AOSP In-Tree Wrapper HALs + Dead Blob Purge
1. **Build from LineageOS 18.1 source (`device.mk`) & drop matching prebuilts from `proprietary-files.txt` / `P731F21-vendor.mk`:**
   - **Health 2.1:** `android.hardware.health@2.1-service`, `android.hardware.health@2.1-impl`, `android.hardware.health@2.1-impl.recovery` (drop stock binary/lib & duplicate `.rc`/VINTF fragment).
   - **DRM ClearKey & CAS:** `android.hardware.drm@1.3-service-lazy.clearkey`, `android.hardware.cas@1.2-service-lazy` (drop stock prebuilts & duplicate `.rc`/VINTF fragments).
   - **Power Stats, RebootEscrow, RenderScript:** `android.hardware.power.stats@1.0-service.mock`, `android.hardware.rebootescrow-service.default`, `android.hardware.renderscript@1.0-impl` (drop stock prebuilts & duplicate `.rc`/VINTF fragments).
   - **Audio wrappers:** `android.hardware.audio.service`, `android.hardware.audio@6.0-impl`, `android.hardware.audio.effect@6.0-impl`, `audio.r_submix.default`, `audio.usb.default`, `audio.primary.default`, `audio.bluetooth.default` (keep proprietary `audio.primary.sp7731e.so` and `android.hardware.bluetooth.audio@2.0-impl-unisoc.so`; drop stock wrappers & duplicate `.rc`).
   - **Sensors wrapper:** `android.hardware.sensors@1.0-service`, `android.hardware.sensors@1.0-impl` (keep `sensors.sp7731e.so`; drop stock wrapper & duplicate `.rc`).
   - **Graphics wrappers:** `android.hardware.graphics.allocator@2.0-service`, `android.hardware.graphics.allocator@2.0-impl`, `android.hardware.graphics.mapper@2.0-impl-2.1`, `android.hardware.graphics.composer@2.1-service` (keep `gralloc.sp7731e.so`, `hwcomposer.sp7731e.so`, `dpu.sp7731e.so`, `gsp.sp7731e.so`, `libGLES_mali.so`; drop stock wrappers & duplicate `.rc`).
   - **Media OMX wrapper:** `android.hardware.media.omx@1.0-service` (keep `unisoc.media.omx@1.0-service.rc` `override`; drop stock prebuilt binary).
2. **Purge dead/unused blobs:** Remove 116 legacy Unisoc charger PNGs (`vendor/etc/res/images/*`), `libvtswidevine.so`, `lib_factorytest_ft2.so`, `libengpc_adapt.so`, `libengpcctl.so`, and superseded stock `.rc` files from `rootdir/Android.{bp,mk}`.
3. **Checkpoint Gate 1:** Build & pass `checkvintf` + `sepolicy_tests`, flash `vendor_a` (+ `boot_a` for recovery health impl) to `b25c1cf9`, verify **SELinux Enforcing**, 0 restarting services, Lockscreen/Display, Audio, Camera, Sensors, Wi-Fi, BT, Cellular/Tele2, and Offline Charger.

### Wave 2 — `plushie-neko/android_hardware_sprd` (`light`, `vibrator`, `memtrack`, `power-libperfmgr`) + `thermal@2.0-service.pixel`
1. **Create `plushie-neko/android_hardware_sprd` (`lineage-18.1`, synced to `hardware/sprd`, added to `PRODUCT_SOONG_NAMESPACES`):**
   - `hardware/sprd/light/`: `android.hardware.light-service.sprd` (AIDL V1 `android.hardware.light-V1-ndk_platform`), driving `/sys/class/backlight/sprd_backlight/{brightness,max_brightness}` and `/sys/class/leds/sc27xx:{red,green,blue}/{brightness,max_brightness,trigger}`.
   - `hardware/sprd/vibrator/`: `android.hardware.vibrator-service.sprd` (AIDL V1 `android.hardware.vibrator-V1-ndk_platform`), scanning `/dev/input/event*` for `"sc27xx:vibrator"` (`EVIOCGNAME`) and driving Linux Input `FF_RUMBLE` (`EVIOCSFF` + `EV_FF`), implementing `on`, `off`, `perform`, and `getCapabilities`.
   - `hardware/sprd/memtrack/`: `memtrack.sp7731e` paired with AOSP `android.hardware.memtrack@1.0-service` + `android.hardware.memtrack@1.0-impl`.
   - `hardware/sprd/power-libperfmgr/`: `android.hardware.power-service.sprd-libperfmgr` (adapted from `hardware/google/pixel/power-libperfmgr` AIDL V1 with a timer-based `DoHint("INTERACTION", duration)` fallback when no DRM `idle_state` sysfs node is present, while keeping `libperfmgr` JSON-driven hint management).
2. **Device Power & Thermal Configs (`device/zte/P731F21`):**
   - `/vendor/etc/powerhint.json`: Tunes `INTERACTION` (`interactive/boost=1`, `io_is_busy=1`, `cluster0_core_min_limit=4`), `LAUNCH` / `EXPENSIVE_RENDERING` (`scaling_min_freq=1300000`, `boost=1`, `cluster0_core_min_limit=4`, `scene_boost_dfs=max`), `FIXED_PERFORMANCE`, `LOW_POWER` (`hispeed_freq=768000`, `passion_mode=1`), and `DISPLAY_INACTIVE` (`hispeed_freq=768000`, `passion_mode=1`, `cluster0_core_min_limit=1`). Does **not** write `scaling_max_freq` or `cluster0_core_max_limit`.
   - `android.hardware.thermal@2.0-service.pixel` with `/vendor/etc/thermal_info_config.json`: **reporting-only** (`SendPowerHint: false`), mapping `cpu-thmzone` (`CPU`), `board-thmzone` (`SKIN`), and `/sys/class/power_supply/battery/temp` (`BATTERY`).
   - Drop `vendor.sprd.hardware.combined@1.0-service`, `vendor.unisoc.hardware.power-service`, `vibrator.sp7731e.so`, `memtrack.sp7731e.so`, `vendor.sprd.hardware.thermal@2.0-impl.so`, `power_*.{xml,txt}`, `combinedservice.xml`, `vendor-power-default.xml`, and `hal_combined_default.te`; add clean scoped SEPolicy for `hal_light_default`, `hal_vibrator_default`, `hal_memtrack_default`, `hal_thermal_default`, and `hal_power_default`.
3. **Checkpoint Gate 2:** Build & pass `checkvintf` + `sepolicy_tests`, flash to `b25c1cf9`, verify **SELinux Enforcing**, backlight slider, `sc27xx:{red,green,blue}` LEDs, vibrator (`cmd vibrator vibrate`), `dumpsys thermalservice`, `dumpsys android.hardware.power.IPower/default` (`INTERACTION` + `LAUNCH` hints actually mutating CPU/DDR nodes!), `dumpsys meminfo`, `thermald` running with 0 restarts, Camera + Display + RIL/Tele2 live with zero crashes.

### Wave 3 — 1 GB RAM & Performance Optimizations + Init Cleanup + Final Release
1. **VM & zRAM Sysctls (`system_ext/etc/init/init.P731F21.perf.rc`, executes as `init`):**
   - `vm.swappiness=100`, `vm.page-cluster=0`, `vm.dirty_background_bytes=8388608`, `vm.dirty_bytes=25165824`, `vm.watermark_scale_factor=125`, and `/sys/block/mmcblk0/queue/read_ahead_kb 128`.
2. **PSI LMKD & Low-RAM UI Tuning (`system.prop`):**
   - `ro.lmk.psi_partial_stall_ms=70`, `ro.lmk.thrashing_limit=50`, `ro.lmk.thrashing_limit_decay=25` + HWUI Go cache sizing.
3. **Stock Init & Ueventd Cleanup:**
   - Remove dead/broken triggers in `init.md.rc` (`persist.sys.thermal.ipa`, conflicting `go.rc` `dalvik.vm.heapgrowthlimit 128m`, dead `vendor.ylog_lite` / `bugreport` / legacy `p2p_supplicant`), `init.vendor.rc` (nonexistent DTS Eagle copy, unrelated `ums9620`/`s9863a` triggers, `0777` `smartpa_cali_data`), `init.ram.rc` (broken `count=ZRAM_SIZE` and unprefixed `sys/module/emem`), and `ueventd.sp7731e_1h10.rc` (CRLF + duplicate lines).
4. **Benchmarking, Final `mka bacon`, Whole-Branch Review & Archive:**
   - Capture before/after `vm.*`, vendor PSS, `dumpsys meminfo`, and app cold-launch / frame stats on `b25c1cf9`.
   - Build clean final `mka bacon`, verify all 6 artifacts + SHA-256, archive to `/Users/milk/spd/work/lineage18_out/`, push all 3 public repos (`android_device_zte_P731F21`, `proprietary_vendor_zte_P731F21`, `android_hardware_sprd`), run a fresh whole-branch code review, and update `ZTE_Blade_L9_P731F21_Notes.md`.

---

## 7. Builder-Check Calls Settled & Items Left to the Builder

### Calls Settled (Based on Code Inspection & Device Constraints)
1. **Touch (`INTERACTION`) Boost on SC7731E:** Adapted `power-libperfmgr` inside `hardware/sprd/power-libperfmgr` with a timer-based `INTERACTION` fallback when no Pixel DRM `idle_state` node exists — avoids modifying the kernel or forking `hardware/google/pixel`.
2. **Keep `wpa_supplicant` & `hostapd` Prebuilt:** Preserves Unisoc `sc2332` WPA3-SAE / OWE / `SPRD_SOFT_RESET` in-core `driver_nl80211.c` hooks so Wi-Fi has zero regressions on modern WPA3 APs.
3. **Reporting-Only `thermal@2.0-service.pixel`:** Configured with `SendPowerHint: false`, and `scaling_max_freq` / `cluster0_core_max_limit` kept out of `powerhint.json`, so `thermald` + kernel IPA remain the single thermal-throttling authority without dual-writer fights.
4. **Memory Metric = Real PSS & Usable App Headroom:** Standard separate upstream HALs in `hardware/sprd` (~1.5–3 MiB combined PSS) paired with `swappiness=100` + `dirty_*` + PSI LMKD improvements rather than artificially merging HALs into a non-standard binary.

### Left to the Builder
- Verify exact `DT_NEEDED` of proprietary binaries (`libimpl-ril.so`, `thermald`, `hwcomposer.sp7731e.so`, `camera.sp7731e.so`, `audio.primary.sp7731e.so`, `sensors.sp7731e.so`) before dropping any shared library.
- Check whether `android.hardware.bluetooth.audio@2.0-impl` (AOSP) cleanly replaces `android.hardware.bluetooth.audio@2.0-impl-unisoc.so` or if the Unisoc BT audio impl should stay prebuilt.
- Verify `thermald` and `libimpl-ril.so` stability when `IExtThermal` is retired (fallback: implement a minimal OSS `IExtThermal` stub in `hardware/sprd` only if either daemon fails without it).
- Fine-tune exact `powerhint.json` boost durations and `vibrator` effect duration/amplitude values based on live behavior on `b25c1cf9`.
