#!/system/bin/sh
# PixelType — Clean Uninstall (Gracefully stops native pixeltype-watchd & cleans /dev/.pixeltype)

PT_RUN_DIR="${PT_RUN_DIR:-/dev/.pixeltype}"
PT_DATA_DIR="${PT_DATA_DIR:-/data/adb/pixeltype}"

for _pf in "$PT_RUN_DIR/watchd.pid" "$PT_DATA_DIR/watcher.pid"; do
    if [ -r "$_pf" ]; then
        _wpid=$(tr -cd '0-9' < "$_pf" 2>/dev/null)
        if [ -n "$_wpid" ] && [ -r "/proc/$_wpid/cmdline" ] \
            && tr '\0' ' ' < "/proc/$_wpid/cmdline" 2>/dev/null | grep -qE 'pixeltype-watchd|service\.sh'; then
            kill -TERM "$_wpid" 2>/dev/null || true
        fi
    fi
done

rm -rf "$PT_RUN_DIR" "$PT_DATA_DIR" 2>/dev/null || true
