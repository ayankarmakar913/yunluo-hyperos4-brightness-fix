#!/system/bin/sh
ui_print "- Installing Yunluo HyperOS 4 11-bit Backlight Fix (v1.0.1)..."
ui_print "  * RRO: CcmMiuiFrameworkResOverlay.apk (config_backlightBit=11)"
ui_print "  * RRO: YunluoDisplayConfigOverlay.apk (max=2047, aligned floats)"
ui_print "  * Config: /product/etc/displayconfig/display_id_4627039422300187648.xml"
set_perm_recursive "$MODPATH/system" 0 0 0755 0644 u:object_r:system_file:s0
