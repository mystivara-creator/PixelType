#!/system/bin/sh
# PixelType — Self-Healing Bootloop Guard, OTA Auto-Resync, Profile & Pixel Emoji Sync
# Runs in post-fs-data BEFORE Magisk/KernelSU mounts module overlays and BEFORE Zygote starts.

MODDIR="${0%/*}"

# shellcheck disable=SC1091
. "$MODDIR/lib/common.sh"
# shellcheck disable=SC1091
. "$MODDIR/lib/profiles.sh"
# shellcheck disable=SC1091
. "$MODDIR/lib/font_xml.sh"
# shellcheck disable=SC1091
. "$MODDIR/lib/engine.sh"
# shellcheck disable=SC1091
. "$MODDIR/lib/emoji.sh"
# shellcheck disable=SC1091
. "$MODDIR/lib/gms_fonts.sh"

pt_init_dirs
BOOT_FILE="$PT_DATA_DIR/boot_attempts"

# 1. Self-Healing Bootloop Guard:
#    If 2 consecutive boots fail to reach sys.boot_completed=1, PixelType auto-disables itself
#    so the next boot is guaranteed 100% stock Android.
_attempts=0
if [ -r "$BOOT_FILE" ]; then
    _raw=$(tr -cd '0-9' < "$BOOT_FILE" 2>/dev/null)
    [ -n "$_raw" ] && _attempts="$_raw"
fi

if [ "$_attempts" -ge 2 ]; then
    touch "$MODDIR/disable" 2>/dev/null || true
    printf '0\n' > "$BOOT_FILE" 2>/dev/null || true
    pt_state_set "status" "safe_disabled"
    pt_state_set "bootloop_guard" "triggered"
    pt_log "SAFE_MODE: auto-disabled PixelType after $_attempts incomplete boots"
    exit 0
fi

printf '%s\n' "$((_attempts + 1))" > "$BOOT_FILE" 2>/dev/null || true

# 2. Pre-Zygote master integrity check
if ! pt_verify_all_masters "$MODDIR/fonts"; then
    touch "$MODDIR/disable" 2>/dev/null || true
    pt_state_set "status" "safe_disabled"
    pt_log "SAFE_MODE: corrupt/missing master ${PT_FAILED_MASTER:-unknown}, auto-disabled module"
    exit 0
fi

WANT_PROFILE=$(pt_conf_get "profile" "$PT_DEFAULT_PROFILE")
APPLIED_PROFILE=$(pt_conf_get "applied_profile" "")
if ! pt_profile_valid "$WANT_PROFILE"; then
    WANT_PROFILE="$PT_DEFAULT_PROFILE"
fi

WANT_BIAS=$(pt_conf_get "weight_bias" "0")
APPLIED_BIAS=$(pt_conf_get "applied_weight_bias" "")
WANT_CONTRAST=$(pt_conf_get "contrast_mode" "$PT_DEFAULT_CONTRAST")
APPLIED_CONTRAST=$(pt_conf_get "applied_contrast_mode" "")
pt_load_weight_curve "$WANT_BIAS" "$WANT_CONTRAST"

WANT_GMS_FONTS=$(pt_conf_get "gms_fonts_enabled" "1")
[ "$WANT_GMS_FONTS" = "0" ] || WANT_GMS_FONTS="1"

WANT_EMOJI=$(pt_conf_get "emoji_enabled" "1")
[ "$WANT_EMOJI" = "0" ] || WANT_EMOJI="1"
APPLIED_EMOJI=$(pt_conf_get "applied_emoji" "")

WANT_PRESERVE_MISANS=$(pt_conf_get "preserve_misans" "0")
[ "$WANT_PRESERVE_MISANS" = "1" ] || WANT_PRESERVE_MISANS="0"
APPLIED_PRESERVE_MISANS=$(pt_conf_get "applied_preserve_misans" "0")

WANT_TRUE_ITALIC=$(pt_conf_get "true_italic" "0")
[ "$WANT_TRUE_ITALIC" = "1" ] || WANT_TRUE_ITALIC="0"
APPLIED_TRUE_ITALIC=$(pt_conf_get "applied_true_italic" "0")

PT_PRESERVE_MISANS="$WANT_PRESERVE_MISANS"
PT_TRUE_ITALIC="$WANT_TRUE_ITALIC"

# 3. Automatic ROM / OTA Detection & Resync
LIVE_FP=$(pt_get_fingerprint)
SAVED_FP=$(pt_conf_get "build_fingerprint" "")
OTA_CHANGED=0
if [ -n "$LIVE_FP" ] && [ -n "$SAVED_FP" ] && [ "$LIVE_FP" != "$SAVED_FP" ]; then
    OTA_CHANGED=1
fi

if [ "$OTA_CHANGED" = "1" ]; then
    pt_log "OTA detected ($SAVED_FP -> $LIVE_FP); resyncing stock slots, emoji & font XMLs"
    pt_sync_stock_slots "$MODDIR" "/system/fonts" "/product/fonts"
    pt_sync_emoji_slots "$MODDIR" "$WANT_EMOJI" "/system/fonts"
    if pt_patch_all_xmls "$MODDIR" "$WANT_PROFILE" 1 ""; then
        pt_conf_set "build_fingerprint" "$LIVE_FP"
        pt_conf_set "applied_profile" "$WANT_PROFILE"
        pt_conf_set "applied_weight_bias" "$PT_WEIGHT_BIAS"
        pt_conf_set "applied_contrast_mode" "$PT_CONTRAST_MODE"
        pt_conf_set "rom_curve" "${PT_ROM_CURVE:-aosp_linear}"
        pt_conf_set "applied_emoji" "$WANT_EMOJI"
        pt_conf_set "applied_preserve_misans" "$WANT_PRESERVE_MISANS"
        pt_conf_set "applied_true_italic" "$WANT_TRUE_ITALIC"
        pt_conf_set "ota_status" "resynced"
        pt_log "OTA resync complete (patched=$PT_PATCHED_COUNT curve=${PT_ROM_CURVE:-aosp_linear} emoji=$PT_EMOJI_ACTIVE)"
    else
        touch "$MODDIR/disable" 2>/dev/null || true
        pt_state_set "status" "safe_disabled"
        pt_log "SAFE_MODE: OTA XML resync failed validation, auto-disabled module"
        exit 0
    fi
else
    # Verify mapped stock slots exist before mount; repair from masters if missing
    pt_load_slots
    PT_PRESERVE_MISANS="$WANT_PRESERVE_MISANS"
    PT_TRUE_ITALIC="$WANT_TRUE_ITALIC"
    _slot_missing=0
    [ -s "$PT_DATA_DIR/slots.conf" ] || _slot_missing=1
    for _req in "$PT_SLOT_TEXT" "$PT_SLOT_DISP" "$PT_SLOT_FLEX" "$PT_SLOT_ITAL" "$PT_SLOT_DITAL"; do
        if [ -z "$_req" ] || [ ! -s "$MODDIR/system/fonts/$_req" ]; then
            _slot_missing=1
        fi
    done
    _layout_changed=0
    if [ "$WANT_PRESERVE_MISANS" != "$APPLIED_PRESERVE_MISANS" ] \
        || [ "$WANT_TRUE_ITALIC" != "$APPLIED_TRUE_ITALIC" ]; then
        _layout_changed=1
    fi
    if [ "$_slot_missing" = "1" ] || [ "$_layout_changed" = "1" ]; then
        pt_sync_stock_slots "$MODDIR" "/system/fonts" "/product/fonts"
        pt_sync_emoji_slots "$MODDIR" "$WANT_EMOJI" "/system/fonts"
        pt_conf_set "applied_emoji" "$WANT_EMOJI"
        pt_conf_set "applied_preserve_misans" "$WANT_PRESERVE_MISANS"
        pt_conf_set "applied_true_italic" "$WANT_TRUE_ITALIC"
        if [ "$_layout_changed" = "1" ]; then
            pt_log "Applied slot layout toggle: preserve_misans=$WANT_PRESERVE_MISANS true_italic=$WANT_TRUE_ITALIC"
        else
            pt_log "Self-repaired missing stock font slot links from local masters"
        fi
    elif [ "$WANT_EMOJI" != "$APPLIED_EMOJI" ]; then
        pt_sync_emoji_slots "$MODDIR" "$WANT_EMOJI" "/system/fonts"
        pt_conf_set "applied_emoji" "$WANT_EMOJI"
        pt_log "Applied Pixel Emoji toggle: enabled=$WANT_EMOJI active=$PT_EMOJI_ACTIVE"
    fi

    # 4. Apply pending optical profile, dynamic weight curve, or layout changes from WebUI
    if [ "$_layout_changed" = "1" ] \
        || [ "$WANT_PROFILE" != "$APPLIED_PROFILE" ] \
        || [ "$PT_WEIGHT_BIAS" != "$APPLIED_BIAS" ] \
        || [ "$PT_CONTRAST_MODE" != "$APPLIED_CONTRAST" ]; then
        if pt_patch_all_xmls "$MODDIR" "$WANT_PROFILE" 0 ""; then
            pt_conf_set "applied_profile" "$WANT_PROFILE"
            pt_conf_set "applied_weight_bias" "$PT_WEIGHT_BIAS"
            pt_conf_set "applied_contrast_mode" "$PT_CONTRAST_MODE"
            pt_conf_set "rom_curve" "${PT_ROM_CURVE:-aosp_linear}"
            pt_log "Applied profile='$WANT_PROFILE' curve=${PT_ROM_CURVE:-aosp_linear}/bias=$PT_WEIGHT_BIAS/$PT_CONTRAST_MODE (patched=$PT_PATCHED_COUNT)"
        fi
    fi
fi

# 5. Non-destructive read-only bind-mount over GMS dynamic emoji & Latin font caches
if [ "$WANT_EMOJI" = "1" ]; then
    pt_bind_gms_emoji_cache "$MODDIR" "/data/fonts/files"
fi
if [ "$WANT_GMS_FONTS" = "1" ]; then
    pt_bind_gms_latin_fonts "$MODDIR"
fi
pt_conf_set "applied_gms_fonts" "$WANT_GMS_FONTS"
