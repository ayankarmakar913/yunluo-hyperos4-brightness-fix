# Changelog

## v1.0.4

- Automatically configures **Hybrid Mount** to use **VFS** mode (`[rules.yunluo_brightness_fix] default_mode = "vfs"`) during installation in `customize.sh` when `hybrid_mount` is installed and VFS is supported on the kernel.
- Prevents Play Store, GMS, and `webview_zygote` Zygote crashes (`Failed open(/product/overlay/CcmMiuiFrameworkResOverlay.apk, 0): No such file or directory`) for users pairing Hybrid Mount with **YukiZygisk** (`clean-mnt-ns`) — with zero manual WebUI or config steps required.
- Adds a flash-time warning if **YukiZygisk** is detected without a VFS-capable **Hybrid Mount** setup, and documents Hybrid Mount VFS compatibility in `README.md`.

## v1.0.3

- Added `updateJson` in `module.prop` so **KernelSU**, **Magisk**, and **APatch** users can see and install module updates directly inside their root manager.
- Added `update.json`, `CHANGELOG.md`, and GitHub Actions automation (`.github/workflows/update-json.yml`) to keep the in-manager update manifest synced automatically whenever a new GitHub release is published.

## v1.0.2

- Lowered `config_screenBrightnessSettingMinimum_hyper` and `config_screenBrightnessDim_hyper` from `28` (`~7.87 nits`) to `10` (`0.004398827` float / `~2.59 nits` / `0.49%` of hardware range) for comfortable dark-room viewing without risking black-screen levels.

## v1.0.1

- Initial public release fixing 8-bit/11-bit backlight sawtooth oscillation and `4095`/`2047` wraparound on `yunluo` running `yili` HyperOS 4 (`Android 17` / `SDK 37`).
- Uses Zygote-loaded `/product/overlay/CcmMiuiFrameworkResOverlay.apk` (`config_backlightBit = 11`), static `/product/overlay/YunluoDisplayConfigOverlay.apk` (`2047` scale), and linear `600`-nit `display_id_4627039422300187648.xml` without `<highBrightnessMode>`.
