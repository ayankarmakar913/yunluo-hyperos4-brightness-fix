#!/system/bin/sh
ui_print "- Installing Yunluo HyperOS 4 11-bit Backlight Fix (v1.0.4)..."
ui_print "  * RRO: CcmMiuiFrameworkResOverlay.apk (config_backlightBit=11)"
ui_print "  * RRO: YunluoDisplayConfigOverlay.apk (max=2047, aligned floats)"
ui_print "  * Config: /product/etc/displayconfig/display_id_4627039422300187648.xml"
set_perm_recursive "$MODPATH/system" 0 0 0755 0644 u:object_r:system_file:s0

# Precomputed hex-encoded JSON payload for Hybrid Mount:
# {"rules":{"yunluo_brightness_fix":{"default_mode":"vfs","paths":{}}}}
HM_VFS_PAYLOAD="7b2272756c6573223a7b2279756e6c756f5f6272696768746e6573735f666978223a7b2264656661756c745f6d6f6465223a22766673222c227061746873223a7b7d7d7d7d"

configure_hybrid_mount_vfs() {
  hm_bin=""
  for hm_dir in /data/adb/modules_update/hybrid_mount /data/adb/modules/hybrid_mount; do
    if [ -x "$hm_dir/hybrid-mount" ] && [ ! -f "$hm_dir/disable" ] && [ ! -f "$hm_dir/remove" ]; then
      hm_bin="$hm_dir/hybrid-mount"
      break
    fi
  done

  has_yukizygisk=false
  for yz_dir in /data/adb/modules_update/yukizygisk /data/adb/modules/yukizygisk; do
    if [ -d "$yz_dir" ] && [ ! -f "$yz_dir/disable" ] && [ ! -f "$yz_dir/remove" ]; then
      has_yukizygisk=true
      break
    fi
  done

  if [ -n "$hm_bin" ]; then
    hm_state="$("$hm_bin" install-state 2>/dev/null | tr -d ' \n\r\t')"
    hm_cfg="$("$hm_bin" show-config 2>/dev/null | tr -d ' \n\r\t')"

    case "$hm_cfg" in
      *'"yunluo_brightness_fix":{"default_mode":"vfs"'*)
        ui_print "- Hybrid Mount: VFS mode already configured for yunluo_brightness_fix."
        return 0
        ;;
    esac

    case "$hm_state" in
      *'"vfs_supported":true'*)
        if [ -f /data/adb/hybrid-mount/config.toml ] && [ ! -f /data/adb/hybrid-mount/config.toml.bak ]; then
          cp -af /data/adb/hybrid-mount/config.toml /data/adb/hybrid-mount/config.toml.bak 2>/dev/null || true
        fi
        if "$hm_bin" save-config --payload "$HM_VFS_PAYLOAD" >/dev/null 2>&1; then
          ui_print "- Hybrid Mount: auto-configured yunluo_brightness_fix to VFS mode."
          ui_print "  (Prevents Play Store / GMS / WebView crashes with YukiZygisk)"
        else
          ui_print "! Hybrid Mount: failed to auto-set VFS mode; set yunluo_brightness_fix to VFS in Hybrid Mount WebUI."
        fi
        ;;
      *)
        if [ "$has_yukizygisk" = true ]; then
          ui_print "! WARNING: YukiZygisk detected, but Hybrid Mount reports VFS unsupported on this kernel."
          ui_print "! OverlayFS/Magic Mount on /product/overlay with YukiZygisk clean-mnt-ns can crash Play Store/GMS."
        else
          ui_print "- Hybrid Mount detected (VFS unavailable on this kernel; using default mount backend)."
        fi
        ;;
    esac
  elif [ "${KSU:-false}" = "true" ] || [ "${APATCH:-false}" = "true" ]; then
    if [ "$has_yukizygisk" = true ]; then
      ui_print "! WARNING: YukiZygisk detected without Hybrid Mount!"
      ui_print "! OverlayFS/Magic Mount on /product/overlay with YukiZygisk clean-mnt-ns can crash Play Store/GMS."
      ui_print "! Recommended: install Hybrid Mount as your metamodule (VFS mode is configured automatically)."
    fi
  fi
}

configure_hybrid_mount_vfs || true
