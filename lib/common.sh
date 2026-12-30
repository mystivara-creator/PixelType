#!/system/bin/sh
# PixelType — Shared POSIX Shell Helpers (Lightweight, Atomic, Zero-Dependency)

PT_DATA_DIR="${PT_DATA_DIR:-/data/adb/pixeltype}"
PT_CONF_FILE="$PT_DATA_DIR/config.conf"
PT_STATE_FILE="$PT_DATA_DIR/state.prop"
PT_LOG_FILE="$PT_DATA_DIR/pixeltype.log"

pt_init_dirs() {
    mkdir -p "$PT_DATA_DIR" 2>/dev/null || true
}

pt_log() {
    pt_init_dirs
    _pt_ts=$(date '+%Y-%m-%d %H:%M:%S' 2>/dev/null || echo "00:00:00")
    printf '[%s] %s\n' "$_pt_ts" "$1" >> "$PT_LOG_FILE" 2>/dev/null || true
}

pt_file_size() {
    _fsz=$(wc -c < "$1" 2>/dev/null | tr -cd '0-9')
    printf '%s\n' "${_fsz:-0}"
}

pt_is_mounted() {
    _mnt_target="$1"
    [ -r /proc/mounts ] || return 1
    awk -v t="$_mnt_target" '$2 == t { found=1; exit } END { exit !found }' /proc/mounts 2>/dev/null
}

# Verify a PID still belongs to an expected process pattern before signaling (prevents PID reuse kills)
pt_pid_matches() {
    _pid="$1"
    _pat="$2"
    [ -n "$_pid" ] || return 1
    kill -0 "$_pid" 2>/dev/null || return 1
    if [ -r "/proc/$_pid/cmdline" ]; then
        tr '\0' ' ' < "/proc/$_pid/cmdline" 2>/dev/null | grep -qE "$_pat"
        return $?
    fi
    return 1
}

# Keep pixeltype.log perpetually lightweight (< 16 KB, max 100 recent lines)
pt_trim_log() {
    if [ -r "$PT_LOG_FILE" ]; then
        _lsz=$(pt_file_size "$PT_LOG_FILE")
        if [ "$_lsz" -gt 16384 ]; then
            _ltmp="$PT_LOG_FILE.tmp.$$"
            if tail -n 100 "$PT_LOG_FILE" > "$_ltmp" 2>/dev/null && mv "$_ltmp" "$PT_LOG_FILE" 2>/dev/null; then
                return 0
            fi
            rm -f "$_ltmp" 2>/dev/null || true
        fi
    fi
}

pt_conf_get() {
    _key="$1"
    _default="${2:-}"
    if [ -r "$PT_CONF_FILE" ]; then
        _val=$(awk -F= -v k="$_key" '$1 == k { sub(/^[^=]*=/, ""); print; found=1; exit } END { if (!found) exit 1 }' "$PT_CONF_FILE" 2>/dev/null)
        if [ -n "$_val" ]; then
            printf '%s\n' "$_val"
            return 0
        fi
    fi
    printf '%s\n' "$_default"
}

pt_conf_set() {
    _key="$1"
    _val="$2"
    pt_init_dirs
    _tmp="$PT_CONF_FILE.tmp.$$"
    if [ -r "$PT_CONF_FILE" ]; then
        if awk -F= -v k="$_key" -v v="$_val" '
            BEGIN { done=0 }
            $1 == k { print k "=" v; done=1; next }
            { print }
            END { if (!done) print k "=" v }
        ' "$PT_CONF_FILE" > "$_tmp" 2>/dev/null && mv "$_tmp" "$PT_CONF_FILE" 2>/dev/null; then
            return 0
        fi
    else
        if printf '%s=%s\n' "$_key" "$_val" > "$_tmp" 2>/dev/null && mv "$_tmp" "$PT_CONF_FILE" 2>/dev/null; then
            return 0
        fi
    fi
    rm -f "$_tmp" 2>/dev/null || true
    return 1
}

pt_state_set() {
    _key="$1"
    _val="$2"
    pt_init_dirs
    _tmp="$PT_STATE_FILE.tmp.$$"
    if [ -r "$PT_STATE_FILE" ]; then
        if awk -F= -v k="$_key" -v v="$_val" '
            BEGIN { done=0 }
            $1 == k { print k "=" v; done=1; next }
            { print }
            END { if (!done) print k "=" v }
        ' "$PT_STATE_FILE" > "$_tmp" 2>/dev/null && mv "$_tmp" "$PT_STATE_FILE" 2>/dev/null; then
            return 0
        fi
    else
        if printf '%s=%s\n' "$_key" "$_val" > "$_tmp" 2>/dev/null && mv "$_tmp" "$PT_STATE_FILE" 2>/dev/null; then
            return 0
        fi
    fi
    rm -f "$_tmp" 2>/dev/null || true
    return 1
}

# Atomic single-pass write of state.prop (avoids repeated awk/mv forks during boot)
# Usage: pt_state_write_all "key=val" "key2=val2" ...
pt_state_write_all() {
    pt_init_dirs
    _tmp="$PT_STATE_FILE.tmp.$$"
    if : > "$_tmp" 2>/dev/null; then
        for _kv in "$@"; do
            printf '%s\n' "$_kv" >> "$_tmp" || { rm -f "$_tmp" 2>/dev/null || true; return 1; }
        done
        if mv "$_tmp" "$PT_STATE_FILE" 2>/dev/null; then
            return 0
        fi
    fi
    rm -f "$_tmp" 2>/dev/null || true
    return 1
}

pt_get_fingerprint() {
    if command -v getprop >/dev/null 2>&1; then
        getprop ro.build.fingerprint 2>/dev/null || true
    fi
}

pt_module_version() {
    _mprop="${1:-}/module.prop"
    if [ -r "$_mprop" ]; then
        _mv=$(awk -F= '$1=="version"{print $2;exit}' "$_mprop" 2>/dev/null || true)
        if [ -n "$_mv" ]; then
            printf '%s\n' "$_mv"
            return 0
        fi
    fi
    printf 'unknown\n'
}
