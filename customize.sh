#!/system/bin/sh
# PixelType — Universal HyperOS 1–4 & Android 12–17 Installer (KernelSU-Umount-Safe, OTA-Aware)

# shellcheck disable=SC2034
SKIPUNZIP=0

# shellcheck disable=SC1091
. "$MODPATH/lib/common.sh"
# shellcheck disable=SC1091
. "$MODPATH/lib/profiles.sh"
# shellcheck disable=SC1091
. "$MODPATH/lib/font_xml.sh"
# shellcheck disable=SC1091
. "$MODPATH/lib/engine.sh"
# shellcheck disable=SC1091
. "$MODPATH/lib/emoji.sh"

pt_ui_print() {
    if command -v ui_print >/dev/null 2>&1; then
        ui_print "$1"
    else
        printf '%s\n' "$1"
    fi
}

PT_MOD_VER=$(pt_module_version "$MODPATH")

pt_ui_print " "
pt_ui_print "============================================="
pt_ui_print "  PixelType — Google Sans Flex Engine ${PT_MOD_VER}"
pt_ui_print "  by Mystivara Project | Android 12–17"
pt_ui_print "============================================="

# 0. ARM64 (aarch64) Architecture Check & Universal ROM Auto-Detection (Android 12–17)
_pt_arch=$(uname -m 2>/dev/null || true)
_pt_abi=$(getprop ro.product.cpu.abi 2>/dev/null || true)
case "${_pt_arch}:${_pt_abi}" in
    *aarch64*|*arm64*) ;;
    *)
        abort "! Unsupported architecture (${_pt_arch:-unknown} / ${_pt_abi:-unknown}). PixelType requires ARM64 (aarch64)."
        ;;
esac

_pt_hos_name=$(getprop ro.mi.os.version.name 2>/dev/null || true)
_pt_hos_code=$(getprop ro.mi.os.version.code 2>/dev/null || true)
_pt_inc_ver=$(getprop ro.build.version.incremental 2>/dev/null || true)
_pt_miui_ver=$(getprop ro.miui.ui.version.name 2>/dev/null || true)
_pt_android_rel=$(getprop ro.build.version.release 2>/dev/null || echo "unknown")
_pt_is_hyperos="0"
if [ -n "$_pt_hos_name" ] || [ -n "$_pt_hos_code" ] || [ -n "$_pt_miui_ver" ] \
    || [ -r /system_ext/etc/hyper_font_fallback.xml ] \
    || [ -e /product/fonts/MiSansVF.ttf ]; then
    _pt_is_hyperos="1"
else
    case "$_pt_inc_ver" in
        OS[1-9]*|*.OS[1-9]*) _pt_is_hyperos="1" ;;
    esac
fi
if [ "$_pt_is_hyperos" = "1" ]; then
    pt_ui_print "- Platform: ARM64 | HyperOS ${_pt_hos_name:-${_pt_miui_ver:-detected}} (Android ${_pt_android_rel})"
else
    pt_ui_print "- Platform: ARM64 | Android ${_pt_android_rel} (Universal Pixel/AOSP Mode)"
fi

# 1. Pre-flight binary integrity & clock typography parity verification
if ! pt_verify_all_masters "$MODPATH/fonts"; then
    abort "! Integrity check failed: ${PT_FAILED_MASTER:-master} is missing or corrupt."
fi
pt_verify_hyperos_clock_parity "$MODPATH" || abort "! Lockscreen/AOD clock parity check failed."
pt_ui_print "- Verified Google Sans Flex optical masters & clock typography parity"

pt_init_dirs
# Reset Bootloop Guard counter on fresh install
printf '0\n' > "$PT_DATA_DIR/boot_attempts"

ACTIVE_PROFILE=$(pt_conf_get "profile" "$PT_DEFAULT_PROFILE")
if ! pt_profile_valid "$ACTIVE_PROFILE"; then
    ACTIVE_PROFILE="$PT_DEFAULT_PROFILE"
fi
pt_load_profile "$ACTIVE_PROFILE"
pt_conf_set "profile" "$PT_PROFILE"
pt_conf_set "applied_profile" "$PT_PROFILE"

WEIGHT_BIAS=$(pt_conf_get "weight_bias" "0")
CONTRAST_MODE=$(pt_conf_get "contrast_mode" "$PT_DEFAULT_CONTRAST")
pt_load_weight_curve "$WEIGHT_BIAS" "$CONTRAST_MODE"
pt_conf_set "weight_bias" "$PT_WEIGHT_BIAS"
pt_conf_set "applied_weight_bias" "$PT_WEIGHT_BIAS"
pt_conf_set "contrast_mode" "$PT_CONTRAST_MODE"
pt_conf_set "applied_contrast_mode" "$PT_CONTRAST_MODE"

GMS_FONTS_ENABLED=$(pt_conf_get "gms_fonts_enabled" "1")
[ "$GMS_FONTS_ENABLED" = "0" ] || GMS_FONTS_ENABLED="1"
pt_conf_set "gms_fonts_enabled" "$GMS_FONTS_ENABLED"
pt_conf_set "applied_gms_fonts" "$GMS_FONTS_ENABLED"

EMOJI_ENABLED=$(pt_conf_get "emoji_enabled" "1")
[ "$EMOJI_ENABLED" = "0" ] || EMOJI_ENABLED="1"
pt_conf_set "emoji_enabled" "$EMOJI_ENABLED"
pt_conf_set "applied_emoji" "$EMOJI_ENABLED"

PRESERVE_MISANS=$(pt_conf_get "preserve_misans" "0")
[ "$PRESERVE_MISANS" = "1" ] || PRESERVE_MISANS="0"
PT_PRESERVE_MISANS="$PRESERVE_MISANS"
pt_conf_set "preserve_misans" "$PRESERVE_MISANS"
pt_conf_set "applied_preserve_misans" "$PRESERVE_MISANS"

TRUE_ITALIC=$(pt_conf_get "true_italic" "0")
[ "$TRUE_ITALIC" = "1" ] || TRUE_ITALIC="0"
PT_TRUE_ITALIC="$TRUE_ITALIC"
pt_conf_set "true_italic" "$TRUE_ITALIC"
pt_conf_set "applied_true_italic" "$TRUE_ITALIC"

# Record current ROM fingerprint for automatic OTA re-sync
BUILD_FP=$(pt_get_fingerprint)
[ -n "$BUILD_FP" ] && pt_conf_set "build_fingerprint" "$BUILD_FP"

# 2. Allocate KernelSU-Umount-Safe Stock Slots + Universal HyperOS MiSans Slider
pt_sync_stock_slots "$MODPATH" "/system/fonts" "/product/fonts"
pt_sync_emoji_slots "$MODPATH" "$EMOJI_ENABLED" "/system/fonts"

pt_ui_print "- Profile: $PT_PROFILE_LABEL ($PT_PROFILE, ROND=$PT_ROND)"
pt_ui_print "- Dynamic Weight Curve: $PT_CONTRAST_LABEL | Bias ${PT_WEIGHT_BIAS}"
pt_ui_print "- KernelSU-Umount-Safe Stock Slots (shared inode):"
pt_ui_print "  Text    (opsz 18)    -> $PT_SLOT_TEXT"
pt_ui_print "  Display (opsz 36)    -> $PT_SLOT_DISP"
pt_ui_print "  Flex    (opsz 14-48) -> ${PT_SLOT_FLEX:-$PT_SLOT_TEXT}"
pt_ui_print "  Italic  (opsz 18)    -> $PT_SLOT_ITAL"
pt_ui_print "  DispIt  (opsz 36)    -> $PT_SLOT_DITAL"

if [ "$PT_MISANS_SLIDER_ACTIVE" = "1" ]; then
    pt_ui_print "- HyperOS MiSans + Weight Slider: ENABLED (CJK safe via $PT_CJK_FALLBACK)"
else
    pt_ui_print "- HyperOS MiSans Slider: N/A or preserved (AOSP / no separate CJK fallback)"
fi

if [ "$GMS_FONTS_ENABLED" = "1" ]; then
    pt_ui_print "- Universal GMS Fonts (Play Store/Gmail/Maps/Photos/Gboard): ENABLED"
else
    pt_ui_print "- Universal GMS Fonts: OFF (toggle anytime in WebUI)"
fi

if [ "$PT_EMOJI_AVAILABLE" = "1" ]; then
    if [ "$PT_EMOJI_ACTIVE" = "1" ]; then
        pt_ui_print "- Edition: FULL | Pixel Noto Color Emoji: ENABLED (GMS-aware)"
    else
        pt_ui_print "- Edition: FULL | Pixel Noto Color Emoji: OFF (toggle anytime in WebUI)"
    fi
else
    pt_ui_print "- Edition: LITE (Dual-Optical Google Sans Flex only)"
fi

# 3. Snapshot stock XMLs and emit strictly validated Dual-Optical XMLs (Dynamic Weight Curve)
if ! pt_patch_all_xmls "$MODPATH" "$PT_PROFILE" 0 ""; then
    abort "! Failed to patch any system font XML safely. Aborting with zero changes."
fi
pt_conf_set "rom_curve" "${PT_ROM_CURVE:-aosp_linear}"
pt_ui_print "- Patched $PT_PATCHED_COUNT system font XML(s) (curve=${PT_ROM_CURVE:-aosp_linear})"

# Notice if user has an active Xiaomi Theme Store font overriding system fonts
if [ -s /data/system/theme/fonts/Roboto-Regular.ttf ]; then
    pt_ui_print " "
    pt_ui_print "! Notice: Custom Xiaomi Theme font detected in /data/system/theme/fonts/."
    pt_ui_print "  Select 'Default' or 'MiSans' in Settings -> Display -> Font after rebooting."
fi

set_perm_recursive "$MODPATH" 0 0 0755 0644
set_perm "$MODPATH/post-fs-data.sh" 0 0 0755
set_perm "$MODPATH/service.sh" 0 0 0755
set_perm "$MODPATH/action.sh" 0 0 0755
set_perm "$MODPATH/uninstall.sh" 0 0 0755
if [ -f "$MODPATH/bin/pixeltype-watchd" ]; then
    set_perm "$MODPATH/bin/pixeltype-watchd" 0 0 0755
    pt_ui_print "- Native C++20 Event Daemon (pixeltype-watchd): INSTALLED"
fi
PRO_EDITION="0"
if [ -f "$MODPATH/zygisk/arm64-v8a.so" ]; then
    set_perm "$MODPATH/zygisk/arm64-v8a.so" 0 0 0644
    PRO_EDITION="1"
    pt_ui_print "- Edition: PRO | PixelType OLED Rasterizer (Zygisk ARM64): INSTALLED"
fi

pt_state_write_all \
    "status=pending_reboot" \
    "version=$PT_MOD_VER" \
    "pro_edition=$PRO_EDITION" \
    "profile=$PT_PROFILE" \
    "profile_label=$PT_PROFILE_LABEL" \
    "rond=$PT_ROND" \
    "wdth_text=$PT_WDTH_TEXT" \
    "wdth_disp=$PT_WDTH_DISP" \
    "rom_curve=${PT_ROM_CURVE:-aosp_linear}" \
    "weight_bias=$PT_WEIGHT_BIAS" \
    "contrast_mode=$PT_CONTRAST_MODE" \
    "contrast_label=$PT_CONTRAST_LABEL" \
    "gms_fonts_enabled=$GMS_FONTS_ENABLED" \
    "gms_fonts_bound=0" \
    "patched_xmls=$PT_PATCHED_COUNT" \
    "slot_text=$PT_SLOT_TEXT" \
    "slot_disp=$PT_SLOT_DISP" \
    "slot_flex=${PT_SLOT_FLEX:-$PT_SLOT_TEXT}" \
    "slot_ital=$PT_SLOT_ITAL" \
    "stock_ital_avail=${PT_STOCK_ITAL_AVAIL:-0}" \
    "true_italic=$TRUE_ITALIC" \
    "preserve_misans=$PRESERVE_MISANS" \
    "misans_slider=$PT_MISANS_SLIDER_ACTIVE" \
    "cjk_fallback=${PT_CJK_FALLBACK:-none}" \
    "emoji_available=$PT_EMOJI_AVAILABLE" \
    "emoji_active=$PT_EMOJI_ACTIVE" \
    "ota_status=synced" \
    "optical_engine=gsflex_opsz_rond_epoll" \
    "bootloop_guard=armed"

pt_log "Installed PixelType ${PT_MOD_VER} (profile=$PT_PROFILE/rond=$PT_ROND curve=${PT_ROM_CURVE:-aosp_linear}/bias=$PT_WEIGHT_BIAS/$PT_CONTRAST_MODE xmls=$PT_PATCHED_COUNT misans=$PT_MISANS_SLIDER_ACTIVE gms_fonts=$GMS_FONTS_ENABLED emoji=$PT_EMOJI_ACTIVE/$PT_EMOJI_AVAILABLE)"

pt_ui_print "- Self-Healing Bootloop Guard: ARMED"
pt_ui_print "- OTA Auto-Resync: ENABLED"
pt_ui_print "- Installation complete! Reboot to enjoy Native Pixel Google Sans Flex."
pt_ui_print " "
