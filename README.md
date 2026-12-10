# Yunluo HyperOS 4 Brightness Fix (`yunluo_brightness_fix`)

A systemless **KernelSU / Magisk / APatch** module fixing 8-bit/11-bit backlight sawtooth oscillation and `4095`/`2047` range wraparound on the **Xiaomi Redmi Pad (`yunluo`)** running the **`yili` HyperOS 4 (Android 17)** port — without modifying framework JARs or recompiling the kernel/ROM.

> [!IMPORTANT]
> **Mount Metamodule Required on KernelSU & Newer APatch (No Zygisk / LSPosed Needed)**
> - **KernelSU (Recommended: Hybrid Mount):** You **must** have a mount **metamodule** installed alongside this module, or KernelSU will not mount `/product` and the fix will not take effect. **Hybrid Mount** is recommended—starting with **`v1.0.4`**, flashing this module **automatically configures Hybrid Mount to `VFS` mode** for `yunluo_brightness_fix` when supported by your kernel (required to prevent Play Store / GMS / WebView crashes if you also use **YukiZygisk**).
> - **APatch:** Newer metamodule-based APatch versions also require a mount **metamodule** (**Hybrid Mount** recommended); older APatch builds with built-in mounting only need this module.
> - **Magisk:** Flash **only this module** (no metamodule or Zygisk needed — Magisk Magic Mount handles `/product`).
> - **ROM Target:** Built for **Android 17 (`SDK 37`)** HyperOS ports with `max_brightness = 2047` and `display_id_4627039422300187648.xml`.

---

## Symptoms

On the `yili` HyperOS 4 port flashed over `yunluo`'s stock vendor, dragging the brightness slider causes the display backlight to jump sharply bright and dark in repeated waves instead of scaling smoothly:

- Moving the slider up slightly increases brightness rapidly, then suddenly drops back down, repeating roughly **8 cycles** across the lower half of the slider.
- Above roughly half slider (`brightness > 2047`), hardware backlight values wrap around or clip unexpectedly.

---

## Root Cause Analysis

Two interacting mismatches exist between the `yili` HyperOS 4 system/product resources and `yunluo`'s MediaTek vendor stack:

### 1. 8-bit Color Packing vs. 11-bit MTK Lights HAL (`config_backlightBit`)

1. `yunluo`'s display panel (`dsi_l83_44_02_0b_cphy_vdo`) and LED driver (`/sys/class/leds/lcd-backlight/max_brightness`) operate at **11-bit** precision (`0`–`2047`, mask `0x7FF`).
2. `yili`'s framework resources set `android.miui:integer/config_backlightBit = 8` (`0x110b0012`), which is cached during Zygote preload in `miui.os.DeviceFeature.BACKLIGHT_BIT`.
3. When `BACKLIGHT_BIT == 8`, `com.android.server.lights.LightsManagerImpl.brightnessToColor` packs the requested integer level (`c = brightnessInt & 0xff`) as an 8-bit ARGB color (`0xFFcccccc`) instead of passing raw 11-bit integer levels.
4. `yunluo`'s `/vendor/bin/hw/android.hardware.lights-service.mediatek` masks the incoming `color` field directly with `max_brightness` (`color & 0x7FF`), turning `0xFFcccccc` into:

   ```text
   hw_bl = ((c & 0x7) << 8) | c
   ```

   Every `+1` brightness step jumps `+256` hardware units until `c & 7` rolls over from `7` to `0`, dropping `-1792` units and creating an 8-cycle sawtooth wave.

### 2. `4095` Scale & High Brightness Mode (`HBM`) Conflict

1. `yili` sets `config_screenBrightnessSettingMaximum_hyper = 4095` and ships a display config (`display_id_4627039422300187648.xml`) targeting up to `700` nits with `<highBrightnessMode enabled="true">` at `transitionPoint = 0.49975574`.
2. Any integer above `2047` wraps through the HAL's `& 0x7FF` mask (`2048 -> 0`, etc.).
3. Lowering the brightness range or float maximum while keeping `<highBrightnessMode enabled="true">` causes `HighBrightnessModeData.loadHighBrightnessModeData` to throw `IllegalArgumentException: HBM transition point invalid` during `system_server` startup, resulting in a bootloop.

### Why Standard RRO Filenames Fail for `com.miui.rom`

On HyperOS, `libmiui_runtime.so` (`nativeCreateIdmapsForStaticOverlaysTargetingMiui`) creates Zygote-time `idmap2` mappings against `/system_ext/framework/framework-ext-res/framework-ext-res.apk` (`com.miui.rom`) **only for a hardcoded list of overlay APK paths** — which includes `/product/overlay/CcmMiuiFrameworkResOverlay.apk` and ignores arbitrary overlay filenames. Naming the MIUI overlay `CcmMiuiFrameworkResOverlay.apk` ensures `config_backlightBit = 11` is resolved at Zygote boot before `DeviceFeature.BACKLIGHT_BIT` is cached.

---

## How This Module Fixes It

The module overlays three files under `/product` at boot via KernelSU/Magisk:

| Installed Path | Target / Scope | Changes Applied |
| :--- | :--- | :--- |
| `/product/overlay/CcmMiuiFrameworkResOverlay.apk` | `com.miui.rom` (`isStatic="true"`, priority `150`) | Sets `integer/config_backlightBit = 11` |
| `/product/overlay/YunluoDisplayConfigOverlay.apk` | `android` (`isStatic="true"`, priority `1100`) | Aligns `config_screenBrightness*_{Minimum,Default,Maximum,Dim}_hyper` (`10`, `307`, `2047`, `10`) and matching `*Float` values (`0.004398827`, `0.14956012`, `1.0`, `0.004398827`, i.e., `~2.59`–`600.0 nits`) |
| `/product/etc/displayconfig/display_id_4627039422300187648.xml` | DisplayManager display config | Replaces the `700`-nit HBM curve with a linear 11-bit spline (`0.00342131 -> 2.0 nits`, `1.0 -> 600.0 nits`) and omits `<highBrightnessMode>` to prevent bootloops |

---

## Tested Environment & Verification

| Component | Tested Value |
| :--- | :--- |
| **Device** | Xiaomi Redmi Pad (`yunluo`) |
| **Display Panel** | `dsi_l83_44_02_0b_cphy_vdo` (`max_brightness = 2047`) |
| **ROM** | `yili` HyperOS 4 port — Android 17 (`OS4.0.0.6.XAKCNXM`) |
| **Vendor** | `Redmi/yunluo/yunluo:12/SP1A.210812.016/V816.0.8.0.ULYCNXM:user/release-keys` |
| **Root & Mounting** | KernelSU (`ksud`) + Hybrid Mount (`v6.2.6`, VFS mode) |

Post-reboot runtime values verified on device (with `v1.0.1`; `v1.0.2` lowers minimum/dim from `28` / `~7.87 nits` to `10` / `~2.59 nits` and is `idmap2`-verified):

- `cmd overlay lookup android android.miui:integer/config_backlightBit` → `11`
- `cmd overlay lookup android android:integer/config_screenBrightnessSettingMaximum_hyper` → `2047` (`1.0` float / `600.0` nits)
- `v1.0.2` minimum target: `10` (`0.004398827` float / `~2.59 nits` / `0.49%` of hardware range, matching standard ~2–3 nit dark-room tablet floors without blacking out at `1`)
- Live synchronization check (`dumpsys display` + sysfs): `screen_brightness = 44`, `mLatestFloatBrightness = 0.16913024`, `/sys/class/leds/lcd-backlight/brightness = 347` (1:1 match with zero sawtooth stepping)

---

## Requirements & Compatibility Notes

- **KernelSU** (verified) or **APatch**: uses the standard `system/product/...` module structure; requires a mount **metamodule** (recommended: **Hybrid Mount**) active so `system/product/...` mounts onto `/product`.
  - **If you use YukiZygisk (or any Zygisk/hiding setup that unmounts `/product/overlay` during Zygote fork):** Use **Hybrid Mount** in **VFS** mode instead of OverlayFS / Magic Mount. Otherwise, `zygote64` opens `/product/overlay/CcmMiuiFrameworkResOverlay.apk` at boot, `clean-mnt-ns` unmounts `/product/overlay` on fork before `FileDescriptorTable::ReopenOrDetach()`, and Play Store / GMS / `webview_zygote` abort with `Failed open(/product/overlay/CcmMiuiFrameworkResOverlay.apk, 0): No such file or directory`. Starting in **`v1.0.4`**, `customize.sh` configures Hybrid Mount **VFS** automatically at flash time when supported by your kernel.
- **Magisk**: structurally compatible via Magisk's built-in **Magic Mount** (no metamodule needed).
- **Verify before flashing on other ROMs/builds:**
  - Android version must be **Android 17 (`SDK 37`)** (both overlays use `minSdkVersion="37"`).
  - `/sys/class/leds/lcd-backlight/max_brightness` must be `2047`.
  - `/product/etc/displayconfig/` should use `display_id_4627039422300187648.xml`.
  - Ensure your ROM does not ship a non-empty `/product/overlay/CcmMiuiFrameworkResOverlay.apk` that provides critical unrelated resources, as this module replaces that path.

---

## Installation

> [!IMPORTANT]
> If you use **KernelSU** (or newer **APatch**), install **Hybrid Mount** (recommended) or another mount **metamodule** **first** — otherwise `/product` will not be mounted. With **Hybrid Mount** on a VFS-capable kernel, `v1.0.4+` configures **VFS mode** automatically during flash (no manual WebUI steps needed). **Magisk** users do not need a metamodule, and **nobody** needs Zygisk or LSPosed.

1. Download the latest `yunluo_brightness_fix-v*.zip` from the [Releases](https://github.com/ayankarmakar913/yunluo-hyperos4-brightness-fix/releases) page.
2. Open **KernelSU Manager** / **APatch** / **Magisk** → **Modules** → **Install** and select the downloaded zip.
   - *(If you flashed an older release or installed Hybrid Mount afterwards while using YukiZygisk, open **Hybrid Mount WebUI → Config → Path Rules** and set `yunluo_brightness_fix` to **VFS**, then reboot.)*
3. Verify the installation completed without errors, then **reboot** your tablet.
4. *(Optional)* Verify active overlays and hardware sync over ADB/root shell:

   ```sh
   su -c '
   cmd overlay lookup android android.miui:integer/config_backlightBit
   cmd overlay lookup android android:integer/config_screenBrightnessSettingMaximum_hyper
   cat /sys/class/leds/lcd-backlight/brightness
   cat /sys/class/leds/lcd-backlight/max_brightness
   '
   ```

   Expected outputs: `11` and `2047` for the two overlay lookups, with hardware `brightness` tracking the slider monotonically up to `2047`.

### In-Manager Updates (`updateJson`)

Starting with `v1.0.3`, `module.prop` includes `updateJson` pointing to [`update.json`](https://raw.githubusercontent.com/ayankarmakar913/yunluo-hyperos4-brightness-fix/main/update.json), so **KernelSU**, **Magisk**, and **APatch** check GitHub automatically and show an **Update** button directly inside the Modules tab whenever a new release is published.

*(If you are still on `v1.0.1` or `v1.0.2`, flash `v1.0.3` once manually — all future updates will appear automatically in your root manager.)*

---

## Building from Source

### Prerequisites

- `aapt2`
- `apksigner`
- `keytool` (OpenJDK)
- `zip` & `sha256sum`
- Target framework APKs from the ROM (defaults to on-device paths):
  - `FRAMEWORK_RES` (default: `/system/framework/framework-res.apk`)
  - `FRAMEWORK_EXT_RES` (default: `/system_ext/framework/framework-ext-res/framework-ext-res.apk`)

### Build Commands

On-device (e.g., Termux on the `yunluo` HyperOS 4 ROM):

```bash
chmod +x build.sh
./build.sh
```

Off-device (supplying pulled framework APKs and optionally your own signing keystore):

```bash
FRAMEWORK_RES=/path/to/framework-res.apk \
FRAMEWORK_EXT_RES=/path/to/framework-ext-res.apk \
KEYSTORE_PATH=/path/to/overlay.keystore \
KEYSTORE_ALIAS=your-alias \
KEYSTORE_PASS=your-password \
./build.sh
```

Output artifacts are written to `dist/yunluo_brightness_fix-<version>.zip` and `dist/SHA256SUMS.txt` (an ephemeral local keystore is generated inside `build/` if `KEYSTORE_PATH` is not provided).

### Publishing Updates (For Maintainers)

1. Bump `version` and `versionCode` in `module/module.prop` and run `./build.sh`.
2. Commit & push your changes to `main`, then create a new GitHub Release uploading `dist/yunluo_brightness_fix-<version>.zip`.
3. [`.github/workflows/update-json.yml`](.github/workflows/update-json.yml) runs automatically on release publish and updates `update.json` (and `CHANGELOG.md`) on `main` so users see the update directly in their root manager.

---

## Repository Structure

```text
.
├── .github/
│   └── workflows/
│       └── update-json.yml
├── build.sh
├── CHANGELOG.md
├── LICENSE
├── update.json
├── module/
│   ├── customize.sh
│   ├── module.prop
│   └── system/
│       └── product/
│           └── etc/
│               └── displayconfig/
│                   └── display_id_4627039422300187648.xml
└── overlays/
    ├── CcmMiuiFrameworkResOverlay/
    │   ├── AndroidManifest.xml
    │   └── res/values/integers.xml
    └── YunluoDisplayConfigOverlay/
        ├── AndroidManifest.xml
        └── res/values/config.xml
```

---

## Acknowledgments

- Community MTK/HyperOS 8-bit vs 11-bit backlight bug documentation: [yhpgi/brightnessfix](https://github.com/yhpgi/brightnessfix)

## License

Released under the [MIT License](LICENSE).
