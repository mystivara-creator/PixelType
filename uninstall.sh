#!/system/bin/sh
# PixelType — Clean Uninstall (Gracefully stops native pixeltype-watchd & cleans /dev/.pixeltype)

for _pf in /dev/.pixeltype/watchd.pid /data/adb/pixeltype/watcher.pid; do
    if [ -r "$_pf" ]; then
        _wpid=$(tr -cd '0-9' < "$_pf" 2>/dev/null)
        if [ -n "$_wpid" ] && [ -r "/proc/$_wpid/cmdline" ] \
            && tr '\0' ' ' < "/proc/$_wpid/cmdline" 2>/dev/null | grep -qE 'pixeltype-watchd|service\.sh'; then
            kill -TERM "$_wpid" 2>/dev/null || true
        fi
    fi
done

rm -rf /dev/.pixeltype /data/adb/pixeltype 2>/dev/null || true
