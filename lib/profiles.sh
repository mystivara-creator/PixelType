#!/system/bin/sh
# shellcheck disable=SC2034
# PixelType — Google Sans Flex (Pixel Android 16 Material 3 Expressive) Profile Definitions
#
# Dual Optical Master Routing with native ROND (roundness) & opsz (optical size):
#   - Weights 350..500 (Body, Chat, UI Labels):  PixelType-GSFlex-Text.ttf    (opsz=18)
#   - Weights 600..900 (Headers, Titles, Bold):  PixelType-GSFlex-Display.ttf (opsz=36)
#   - Weights 100..300 (Lockscreen Clock, Hero): PixelType-GSFlex-Display.ttf (opsz=36)
#   - Continuous Flex (Compose / M3):            PixelType-GSFlex-Flex.ttf    (opsz=14..48)

PT_DEFAULT_PROFILE="pixel_classic"
PT_DEFAULT_CONTRAST="pixel_native"

pt_profile_valid() {
    case "$1" in
        pixel_classic|pixel_expressive|pixel_rounded) return 0 ;;
        *) return 1 ;;
    esac
}

# Sets PT_PROFILE, PT_PROFILE_LABEL, PT_ROND, PT_WDTH_TEXT, PT_WDTH_MID, PT_WDTH_DISP, PT_WDTH_COND
pt_load_profile() {
    _prof="${1:-$PT_DEFAULT_PROFILE}"
    if ! pt_profile_valid "$_prof"; then
        _prof="$PT_DEFAULT_PROFILE"
    fi
    PT_PROFILE="$_prof"
    case "$_prof" in
        pixel_classic)
            PT_PROFILE_LABEL="Pixel Classic"
            PT_ROND="0"
            PT_WDTH_TEXT="100.0"
            PT_WDTH_MID="100.0"
            PT_WDTH_DISP="100.0"
            PT_WDTH_COND="86.0"
            ;;
        pixel_expressive)
            PT_PROFILE_LABEL="Pixel Expressive (M3)"
            PT_ROND="50"
            PT_WDTH_TEXT="100.0"
            PT_WDTH_MID="100.0"
            PT_WDTH_DISP="100.0"
            PT_WDTH_COND="86.0"
            ;;
        pixel_rounded)
            PT_PROFILE_LABEL="Pixel Rounded"
            PT_ROND="100"
            PT_WDTH_TEXT="100.0"
            PT_WDTH_MID="100.0"
            PT_WDTH_DISP="100.0"
            PT_WDTH_COND="86.0"
            ;;
    esac
}

# Clamp user weight bias strictly to [-60, +80] (integer, default 0)
pt_weight_bias_normalize() {
    _raw="${1:-0}"
    case "$_raw" in
        ''|*[!0-9-]*)
            printf '0\n'
            return 0
            ;;
    esac
    case "$_raw" in
        -|-*[!0-9]*|[0-9]*-*)
            printf '0\n'
            return 0
            ;;
    esac
    if [ "$_raw" -lt -60 ]; then
        printf '%s\n' "-60"
    elif [ "$_raw" -gt 80 ]; then
        printf '%s\n' "80"
    else
        printf '%s\n' "$_raw"
    fi
}

pt_contrast_valid() {
    case "$1" in
        soft|balanced|pixel_native) return 0 ;;
        *) return 1 ;;
    esac
}

# Sets PT_WEIGHT_BIAS (-60..80), PT_CONTRAST_MODE (soft|balanced|pixel_native), PT_CONTRAST_LABEL
pt_load_weight_curve() {
    PT_WEIGHT_BIAS=$(pt_weight_bias_normalize "${1:-0}")
    _cm="${2:-$PT_DEFAULT_CONTRAST}"
    if ! pt_contrast_valid "$_cm"; then
        _cm="$PT_DEFAULT_CONTRAST"
    fi
    PT_CONTRAST_MODE="$_cm"
    case "$_cm" in
        soft)         PT_CONTRAST_LABEL="Soft Harmony" ;;
        balanced)     PT_CONTRAST_LABEL="HyperOS Balanced" ;;
        pixel_native) PT_CONTRAST_LABEL="Pixel Native" ;;
    esac
}
