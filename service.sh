#!/system/bin/sh
# PixelType — Boot Verification, Telemetry & Native C++20 Event-Driven Daemon Launcher
# 1. Disarms Bootloop Guard as soon as sys.boot_completed=1
# 2. Writes atomic state.prop telemetry
# 3. Launches native C++20 `pixeltype-watchd` (epoll + inotify + timerfd + signalfd, 0% idle CPU,
#    < 300 KB RSS, 0 wakelock, /dev/.pixeltype/) when executable on this ABI; falls back to
#    a lightweight POSIX shell watcher ONLY on unsupported architectures.

MODDIR="${0%/*}"
PT_RUN_DIR="${PT_RUN_DIR:-/dev/.pixeltype}"

# shellcheck disable=SC1091
. "$MODDIR/lib/common.sh"
# shellcheck disable=SC1091
. "$MODDIR/lib/profiles.sh"
# shellcheck disable=SC1091
. "$MODDIR/lib/font_xml.sh"
# shellcheck disable=SC1091
. "$MODDIR/lib/emoji.sh"
# shellcheck disable=SC1091
. "$MODDIR/lib/gms_fonts.sh"

# 1. Low-overhead boot completion poll (2s interval, up to 90s for post-flash ART cache)
_wait=0
while [ "$(getprop sys.boot_completed 2>/dev/null)" != "1" ] && [ "$_wait" -lt 45 ]; do
    sleep 2
    _wait=$((_wait + 1))
done

_guard_state="armed"
if [ "$(getprop sys.boot_completed 2>/dev/null)" = "1" ]; then
    printf '0\n' > "$PT_DATA_DIR/boot_attempts" 2>/dev/null || true
    _guard_state="healthy"
fi

_mod_ver=$(pt_module_version "$MODDIR")
_prof=$(pt_conf_get "applied_profile" "$PT_DEFAULT_PROFILE")
pt_load_profile "$_prof"
pt_load_weight_curve "$(pt_conf_get "applied_weight_bias" "0")" "$(pt_conf_get "applied_contrast_mode" "$PT_DEFAULT_CONTRAST")"
_rom_curve=$(pt_conf_get "rom_curve" "aosp_linear")
pt_load_slots

# Verify mounted stock font slots match PixelType's optical master byte sizes
_font_ok="0"
_want_sz=$(pt_file_size "$MODDIR/fonts/PixelType-GSFlex-Text.ttf")
_live_sz=$(pt_file_size "/system/fonts/$PT_SLOT_TEXT")
if [ "$_want_sz" -gt 102400 ] && [ "$_want_sz" = "$_live_sz" ]; then
    _font_ok="1"
fi

# Verify /product/fonts/MiSansVF.ttf mount status when MiSans slider is active
_misans_prod_ok="0"
if [ "${PT_MISANS_SLIDER_ACTIVE:-0}" = "1" ] && [ -r /product/fonts/MiSansVF.ttf ]; then
    _mwant_src="$MODDIR/fonts/PixelType-GSFlex-MiSans.ttf"
    [ -f "$_mwant_src" ] || _mwant_src="$MODDIR/fonts/PixelType-GSFlex-Text.ttf"
    _mwant_sz=$(pt_file_size "$_mwant_src")
    _mlive_sz=$(pt_file_size /product/fonts/MiSansVF.ttf)
    if [ "$_mwant_sz" -gt 102400 ] && [ "$_mwant_sz" = "$_mlive_sz" ]; then
        _misans_prod_ok="1"
    fi
fi

_xml_ok="0"
_xml_active="none"
if [ -r /system/etc/font_fallback.xml ] \
    && grep -q 'PixelType Dual-Optical' /system/etc/font_fallback.xml 2>/dev/null; then
    _xml_ok="1"
    _xml_active="font_fallback.xml"
elif [ -r /system_ext/etc/hyper_font_fallback.xml ] \
    && grep -q 'PixelType Dual-Optical' /system_ext/etc/hyper_font_fallback.xml 2>/dev/null; then
    _xml_ok="1"
    _xml_active="hyper_font_fallback.xml"
elif [ -r /system/etc/fonts.xml ] \
    && grep -q 'PixelType Dual-Optical' /system/etc/fonts.xml 2>/dev/null; then
    _xml_ok="1"
    _xml_active="fonts.xml"
elif [ -r /system_ext/etc/hyper_fonts.xml ] \
    && grep -q 'PixelType Dual-Optical' /system_ext/etc/hyper_fonts.xml 2>/dev/null; then
    _xml_ok="1"
    _xml_active="hyper_fonts.xml"
fi

if [ "$_font_ok" = "1" ] && [ "$_xml_ok" = "1" ]; then
    _status="active"
else
    _status="degraded"
fi

_want_gms_fonts=$(pt_conf_get "gms_fonts_enabled" "$(pt_conf_get "applied_gms_fonts" "1")")
_want_emoji=$(pt_conf_get "applied_emoji" "$(pt_conf_get "emoji_enabled" "1")")
_emoji_avail="0"
_emoji_active="0"
if pt_emoji_master_valid "$MODDIR/fonts/PixelType-NotoEmoji.ttf"; then
    _emoji_avail="1"
    if [ "$_want_emoji" = "1" ]; then
        _ewant=$(pt_file_size "$MODDIR/fonts/PixelType-NotoEmoji.ttf")
        _elive=$(pt_file_size /system/fonts/NotoColorEmoji.ttf)
        if [ "$_ewant" -gt 2097152 ] && [ "$_ewant" = "$_elive" ]; then
            _emoji_active="1"
        fi
    fi
fi

_ota_state=$(pt_conf_get "ota_status" "synced")

_pro_edition="0"
[ -f "$MODDIR/zygisk/arm64-v8a.so" ] && _pro_edition="1"

pt_write_state() {
    _w_mode="$1"
    pt_state_write_all \
        "status=$_status" \
        "version=$_mod_ver" \
        "pro_edition=$_pro_edition" \
        "profile=$PT_PROFILE" \
        "profile_label=$PT_PROFILE_LABEL" \
        "rond=$PT_ROND" \
        "wdth_text=$PT_WDTH_TEXT" \
        "wdth_disp=$PT_WDTH_DISP" \
        "rom_curve=$_rom_curve" \
        "weight_bias=$PT_WEIGHT_BIAS" \
        "contrast_mode=$PT_CONTRAST_MODE" \
        "contrast_label=$PT_CONTRAST_LABEL" \
        "gms_fonts_enabled=$_want_gms_fonts" \
        "gms_fonts_bound=${PT_GMS_FONTS_BOUND:-0}" \
        "font_mounted=$_font_ok" \
        "xml_active=$_xml_active" \
        "slot_text=$PT_SLOT_TEXT" \
        "slot_disp=$PT_SLOT_DISP" \
        "slot_flex=${PT_SLOT_FLEX:-$PT_SLOT_TEXT}" \
        "slot_ital=$PT_SLOT_ITAL" \
        "stock_ital_avail=${PT_STOCK_ITAL_AVAIL:-0}" \
        "true_italic=${PT_TRUE_ITALIC:-0}" \
        "preserve_misans=${PT_PRESERVE_MISANS:-0}" \
        "misans_slider=${PT_MISANS_SLIDER_ACTIVE:-0}" \
        "misans_prod_mounted=$_misans_prod_ok" \
        "cjk_fallback=${PT_CJK_FALLBACK:-none}" \
        "emoji_available=$_emoji_avail" \
        "emoji_active=$_emoji_active" \
        "gms_emoji_bound=${PT_GMS_EMOJI_BOUND:-0}" \
        "gms_watcher=$_w_mode" \
        "ota_status=$_ota_state" \
        "optical_engine=gsflex_opsz_rond_epoll" \
        "bootloop_guard=$_guard_state"
}

pt_write_fallback_telemetry() {
    _sc="$1"
    _rss=$(awk '/^VmRSS:/{print $2;exit}' /proc/self/status 2>/dev/null || echo 0)
    _priv=$(awk '/^RssAnon:/{print $2;exit}' /proc/self/status 2>/dev/null || echo 0)
    _wh="recovering"
    [ -d /data/data/com.google.android.gms/files/fonts/opentype ] && _wh="healthy"
    mkdir -p "$PT_RUN_DIR" 2>/dev/null || true
    chmod 0755 "$PT_RUN_DIR" 2>/dev/null || true
    _tfile="$PT_RUN_DIR/telemetry.prop"
    _ttmp="$_tfile.tmp.$$"
    if {
        printf 'daemon_mode=shell-fallback\n'
        printf 'daemon_pid=%s\n' "$$"
        printf 'daemon_rss_kb=%s\n' "${_rss:-0}"
        printf 'daemon_private_kb=%s\n' "${_priv:-0}"
        printf 'watch_health=%s\n' "$_wh"
        printf 'watch_recoveries=0\n'
        printf 'gms_latin_mounted=%s\n' "${PT_GMS_FONTS_BOUND:-0}"
        printf 'gms_emoji_mounted=%s\n' "${PT_GMS_EMOJI_BOUND:-0}"
        printf 'sync_count=%s\n' "$_sc"
        printf 'last_sync_latency_us=0\n'
        printf 'active_profile=%s\n' "$PT_PROFILE"
        printf 'active_rond=%s\n' "${PT_ROND:-0}"
    } > "$_ttmp" 2>/dev/null && mv "$_ttmp" "$_tfile" 2>/dev/null; then
        chmod 0644 "$_tfile" 2>/dev/null || true
    else
        rm -f "$_ttmp" 2>/dev/null || true
    fi
}

PT_GMS_FONTS_BOUND=0
PT_GMS_EMOJI_BOUND=0

_need_watcher="0"
if [ "$_want_gms_fonts" = "1" ] || { [ "$_emoji_avail" = "1" ] && [ "$_want_emoji" = "1" ]; }; then
    _need_watcher="1"
fi

if [ "$_need_watcher" != "1" ]; then
    pt_write_state "idle"
    pt_log "Boot verify: status=$_status profile=$PT_PROFILE curve=$_rom_curve/bias=$PT_WEIGHT_BIAS/$PT_CONTRAST_MODE xml=$_xml_active fonts=$_font_ok watcher=idle guard=$_guard_state"
    pt_trim_log
    exit 0
fi

# 2. Prefer Native C++20 epoll+inotify+timerfd Daemon (0% idle CPU, < 300 KB RSS, 0 wakelock)
WATCHD_BIN="$MODDIR/bin/pixeltype-watchd"
if [ -x "$WATCHD_BIN" ] && "$WATCHD_BIN" --version >/dev/null 2>&1; then
    pt_write_state "native-epoll"
    pt_log "Boot verify: status=$_status profile=$PT_PROFILE curve=$_rom_curve/bias=$PT_WEIGHT_BIAS/$PT_CONTRAST_MODE xml=$_xml_active fonts=$_font_ok watcher=native-epoll guard=$_guard_state"
    pt_trim_log
    exec "$WATCHD_BIN" --moddir "$MODDIR" --datadir "$PT_DATA_DIR" --rundir "$PT_RUN_DIR"
fi

# 3. Lightweight POSIX Shell Fallback (ONLY when native ABI binary is unavailable)
pt_write_state "shell-fallback"
_uwait=0
while [ ! -d /sdcard/Android ] && [ "$_uwait" -lt 90 ]; do
    sleep 2
    _uwait=$((_uwait + 1))
done

mkdir -p "$PT_RUN_DIR" 2>/dev/null || true
chmod 0755 "$PT_RUN_DIR" 2>/dev/null || true
if [ -r "$PT_RUN_DIR/watchd.pid" ]; then
    _old_pid=$(tr -cd '0-9' < "$PT_RUN_DIR/watchd.pid" 2>/dev/null)
    if [ -n "$_old_pid" ] && [ "$_old_pid" != "$$" ] \
        && pt_pid_matches "$_old_pid" 'pixeltype-watchd|service\.sh'; then
        kill -TERM "$_old_pid" 2>/dev/null || true
    fi
fi
printf '%s\n' "$$" > "$PT_RUN_DIR/watchd.pid" 2>/dev/null || true

_fallback_stop=0
trap '_fallback_stop=1' TERM INT
trap ':' USR1

pt_run_gms_sync() {
    PT_GMS_FONTS_BOUND=0
    PT_GMS_EMOJI_BOUND=0
    _live_gms=$(pt_conf_get "gms_fonts_enabled" "$_want_gms_fonts")
    _live_emo=$(pt_conf_get "emoji_enabled" "$_want_emoji")

    if [ "$_live_gms" = "1" ]; then
        pt_bind_gms_latin_fonts "$MODDIR"
    else
        for _um in /data/data/com.google.android.gms/files/fonts/opentype/*.ttf \
                   /data/user/[1-9]*/com.google.android.gms/files/fonts/opentype/*.ttf; do
            [ -f "$_um" ] || continue
            pt_gms_is_latin_ui_font "${_um##*/}" || continue
            if pt_is_mounted "$_um"; then
                umount -l "$_um" 2>/dev/null || true
            fi
        done
    fi
    if [ "$_emoji_avail" = "1" ] && [ "$_live_emo" = "1" ]; then
        pt_bind_gms_emoji_cache "$MODDIR" "/data/fonts/files"
    else
        for _ue in /data/fonts/files/*/NotoColorEmoji.ttf \
                   /data/data/com.google.android.gms/files/fonts/opentype/*[Ee]moji*.ttf \
                   /data/user/[1-9]*/com.google.android.gms/files/fonts/opentype/*[Ee]moji*.ttf \
                   /data/data/com.facebook.*/app_ras_blobs/*[Ee]moji*.ttf; do
            [ -f "$_ue" ] || continue
            if pt_is_mounted "$_ue"; then
                umount -l "$_ue" 2>/dev/null || true
            fi
        done
    fi
}

_sync_n=1
pt_run_gms_sync
pt_write_state "shell-fallback"
pt_write_fallback_telemetry "$_sync_n"
pt_log "Boot verify: status=$_status profile=$PT_PROFILE watcher=shell-fallback gms_fonts=${PT_GMS_FONTS_BOUND:-0} gms_emoji=${PT_GMS_EMOJI_BOUND:-0} guard=$_guard_state"
pt_trim_log

while [ "$_fallback_stop" = "0" ] && [ -d "$MODDIR" ] && [ ! -f "$MODDIR/disable" ] && [ ! -f "$MODDIR/remove" ]; do
    sleep 60 &
    _spid=$!
    wait "$_spid" 2>/dev/null || true
    kill "$_spid" 2>/dev/null || true
    if [ "$_fallback_stop" != "0" ] || [ ! -d "$MODDIR" ] || [ -f "$MODDIR/disable" ] || [ -f "$MODDIR/remove" ]; then
        break
    fi
    pt_run_gms_sync
    _sync_n=$((_sync_n + 1))
    pt_write_fallback_telemetry "$_sync_n"
done

rm -rf "$PT_RUN_DIR" 2>/dev/null || true
