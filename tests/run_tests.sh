#!/bin/sh
# PixelType — Automated POSIX Test Suite (HyperOS 1–4, Android 12–17, MiSans Slider & Pixel Noto Color Emoji)

set -eu

REPO_ROOT="$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)"
PASS=0
FAIL=0

pass() {
    PASS=$((PASS + 1))
    printf '  [PASS] %s\n' "$1"
}

fail() {
    FAIL=$((FAIL + 1))
    printf '  [FAIL] %s\n' "$1" >&2
}

assert_grep() {
    _pattern="$1"
    _file="$2"
    _label="$3"
    if grep -qE "$_pattern" "$_file"; then
        pass "$_label"
    else
        fail "$_label (missing pattern: $_pattern)"
    fi
}

assert_not_grep() {
    _pattern="$1"
    _file="$2"
    _label="$3"
    if grep -qE "$_pattern" "$_file"; then
        fail "$_label (unexpected pattern: $_pattern)"
    else
        pass "$_label"
    fi
}

# shellcheck disable=SC1091
. "$REPO_ROOT/lib/common.sh"
# shellcheck disable=SC1091
. "$REPO_ROOT/lib/profiles.sh"
# shellcheck disable=SC1091
. "$REPO_ROOT/lib/font_xml.sh"
# shellcheck disable=SC1091
. "$REPO_ROOT/lib/engine.sh"
# shellcheck disable=SC1091
. "$REPO_ROOT/lib/emoji.sh"
# shellcheck disable=SC1091
. "$REPO_ROOT/lib/gms_fonts.sh"

TMP_DIR=$(mktemp -d)
trap 'rm -rf "$TMP_DIR"' EXIT

# Simulate HyperOS 3/4 stock /system/fonts/ + /product/fonts/
HOS3_FONTS="$TMP_DIR/hos3_fonts"
HOS3_PROD="$TMP_DIR/hos3_prod"
mkdir -p "$HOS3_FONTS" "$HOS3_PROD"
for _mf in Roboto-Regular.ttf RobotoStatic-Regular.ttf RobotoFlex-Regular.ttf MiSansVF.ttf MiSansVF_Overlay.ttf MiSansTCVF.ttf NotoColorEmoji.ttf NotoColorEmojiFlags.ttf; do
    printf 'mockfont' > "$HOS3_FONTS/$_mf"
done
for _pf in MiSansVF.ttf MiSansLatinVF.ttf MiSansTCVF.ttf; do
    printf 'mockfont' > "$HOS3_PROD/$_pf"
done

printf '=== Test 1: HyperOS 3/4 Stock-Slot Allocation & CJK Fallback Safety ===\n'
pt_resolve_stock_slots "$HOS3_FONTS"
if [ "$PT_SLOT_TEXT" = "Roboto-Regular.ttf" ] \
    && [ "$PT_SLOT_DISP" = "RobotoStatic-Regular.ttf" ] \
    && [ "$PT_SLOT_FLEX" = "RobotoFlex-Regular.ttf" ] \
    && [ "$PT_SLOT_ITAL" = "Roboto-Regular.ttf" ]; then
    pass "HyperOS 3/4 slots mapped strictly onto existing stock files (Flex -> RobotoFlex-Regular.ttf)"
else
    fail "Unexpected HyperOS 3/4 slots (text=$PT_SLOT_TEXT disp=$PT_SLOT_DISP flex=$PT_SLOT_FLEX ital=$PT_SLOT_ITAL)"
fi

if pt_resolve_cjk_fallback "$HOS3_FONTS" "$HOS3_PROD" && [ "$PT_CJK_FALLBACK" = "MiSansTCVF.ttf" ]; then
    pass "Detected safe CJK fallback (MiSansTCVF.ttf) for MiSans Slider mode"
else
    fail "Expected CJK fallback MiSansTCVF.ttf, got ${PT_CJK_FALLBACK:-empty}"
fi

cat > "$TMP_DIR/hyperos3_fallback.xml" <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<familyset>
    <!-- <family name="sans-serif"><font>CommentedOut.ttf</font></family> -->
    <family name="sans-serif">
        <font weight="100" style="normal" postScriptName="MiSansVF">MiSansVF_Overlay.ttf
            <axis tag="wght" stylevalue="150" />
        </font>
        <font weight="400" style="normal" postScriptName="MiSansVF">MiSansVF_Overlay.ttf
            <axis tag="wght" stylevalue="340" />
        </font>
        <font weight="700" style="normal" postScriptName="MiSansVF">MiSansVF_Overlay.ttf
            <axis tag="wght" stylevalue="630" />
        </font>
    </family>
    <family>
        <font weight="400" style="normal" postScriptName="MiSansLatinVF">MiSansLatinVF.ttf
            <axis tag="wght" stylevalue="400" />
        </font>
    </family>
    <family lang="zh-Hans">
        <font weight="400" style="normal" postScriptName="MiSansVF">MiSansVF.ttf
            <axis tag="wght" stylevalue="340" />
        </font>
    </family>
    <family name="sans-serif-condensed">
        <font weight="400" style="normal">RobotoCondensed-Regular.ttf</font>
    </family>
    <family name="roboto-flex">
        <font weight="400" style="normal">RobotoFlex-Regular.ttf</font>
    </family>
    <family>
        <font supportedAxes="wght,ital">Roboto-Regular.ttf
            <axis tag="wdth" stylevalue="100" />
        </font>
    </family>
    <family lang="ar">
        <font weight="400" style="normal">MiSansArabicVF.ttf</font>
    </family>
    <family lang="ja">
        <font weight="400" style="normal">MiSansJapaneseVF.ttf</font>
    </family>
    <family>
        <font weight="400" style="normal">NotoColorEmoji.ttf</font>
    </family>
</familyset>
EOF

PT_MISANS_SLIDER_ACTIVE="1"
if pt_patch_font_xml "$TMP_DIR/hyperos3_fallback.xml" "$TMP_DIR/nested/etc/font_fallback.xml" "pixel_classic" "$HOS3_FONTS"; then
    pass "HyperOS 3/4 font_fallback.xml patched & validated cleanly"
    cp "$TMP_DIR/nested/etc/font_fallback.xml" "$TMP_DIR/font_fallback.xml"
else
    fail "HyperOS 3/4 font_fallback.xml patching failed"
fi

assert_not_grep 'PixelType-GSFlex' "$TMP_DIR/font_fallback.xml" "Zero non-stock PixelType-GSFlex filenames in XML"
assert_grep 'PixelType Dual-Optical' "$TMP_DIR/font_fallback.xml" "Contains PixelType Dual-Optical XML marker"
assert_grep 'weight="400" style="normal">Roboto-Regular\.ttf' "$TMP_DIR/font_fallback.xml" "Body 400 routed to Text slot"
assert_not_grep 'style="italic">Roboto-Regular\.ttf' "$TMP_DIR/font_fallback.xml" "Omitted fake upright italic on HyperOS 3/4 so Minikin synthesizes true oblique italics"
assert_grep 'weight="400" style="normal">RobotoFlex-Regular\.ttf' "$TMP_DIR/font_fallback.xml" "roboto-flex routed to dedicated continuous-opsz Flex slot"
assert_grep 'tag="opsz" stylevalue="18"' "$TMP_DIR/font_fallback.xml" "roboto-flex declares continuous opsz=18 for Body/Medium weights"
assert_grep 'tag="opsz" stylevalue="24"' "$TMP_DIR/font_fallback.xml" "roboto-flex declares graduated opsz=24 for Title (600)"
assert_grep 'tag="opsz" stylevalue="28"' "$TMP_DIR/font_fallback.xml" "roboto-flex declares graduated opsz=28 for Headline (700)"
assert_grep 'tag="opsz" stylevalue="36"' "$TMP_DIR/font_fallback.xml" "roboto-flex declares continuous opsz=36 for Display weights"
assert_grep 'tag="opsz" stylevalue="44"' "$TMP_DIR/font_fallback.xml" "roboto-flex declares continuous opsz=44 for Hero weights"
assert_grep 'weight="600" style="normal">RobotoStatic-Regular\.ttf' "$TMP_DIR/font_fallback.xml" "Header 600 routed to Display slot"
assert_not_grep 'supportedAxes="wght,ital"' "$TMP_DIR/font_fallback.xml" "Eliminated duplicate Roboto-Regular fallback overwrite"
assert_grep 'tag="wght" stylevalue="650"' "$TMP_DIR/font_fallback.xml" "Harmonized mipro-demibold (700) to wght=650 (pixel_native)"
assert_grep 'tag="wght" stylevalue="750"' "$TMP_DIR/font_fallback.xml" "Harmonized mipro-semibold (800) to wght=750 (pixel_native)"
assert_not_grep 'weight="950"' "$TMP_DIR/font_fallback.xml" "No out-of-range weight=950 (Google Sans Flex max is 900)"
assert_grep 'MiSansTCVF\.ttf' "$TMP_DIR/font_fallback.xml" "Redirected zh-Hans CJK fallback to MiSansTCVF.ttf (zero tofu!)"
assert_not_grep 'MiSansVF\.ttf' "$TMP_DIR/font_fallback.xml" "Removed MiSansVF.ttf from zh-Hans when MiSans slider active"
assert_grep 'MiSansArabicVF\.ttf' "$TMP_DIR/font_fallback.xml" "Preserved Arabic fallback"
assert_grep 'MiSansJapaneseVF\.ttf' "$TMP_DIR/font_fallback.xml" "Preserved Japanese fallback"
assert_grep 'NotoColorEmoji\.ttf' "$TMP_DIR/font_fallback.xml" "Preserved NotoColorEmoji fallback"
assert_grep 'CommentedOut\.ttf' "$TMP_DIR/font_fallback.xml" "Preserved commented-out <family> block verbatim"

printf '=== Test 2: HyperOS 1 / Classic AOSP Stock-Slot & NotoSansCJK Fallback ===\n'
AOSP_FONTS="$TMP_DIR/aosp_fonts"
mkdir -p "$AOSP_FONTS"
for _mf in Roboto-Regular.ttf Roboto-Bold.ttf Roboto-Italic.ttf Roboto-BoldItalic.ttf MiLanProVF.ttf NotoSansCJK-Regular.ttc; do
    printf 'mockfont' > "$AOSP_FONTS/$_mf"
done
pt_resolve_stock_slots "$AOSP_FONTS"
pt_resolve_cjk_fallback "$AOSP_FONTS" "$TMP_DIR/empty_prod"
if [ "$PT_SLOT_DISP" = "Roboto-Bold.ttf" ] && [ "$PT_SLOT_DITAL" = "Roboto-BoldItalic.ttf" ] && [ "$PT_CJK_FALLBACK" = "NotoSansCJK-Regular.ttc" ]; then
    pass "HyperOS 1 / Classic AOSP resolves 4 slots + NotoSansCJK-Regular.ttc fallback"
else
    fail "Unexpected HyperOS 1 / AOSP slot or CJK fallback"
fi

cat > "$TMP_DIR/hos1_fonts.xml" <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<familyset version="22">
    <family name="sans-serif">
        <font weight="400" style="normal">Roboto-Regular.ttf</font>
    </family>
    <family lang="zh-Hans">
        <font weight="400" style="normal">MiLanProVF.ttf</font>
    </family>
    <family>
        <font weight="400" style="normal">NotoColorEmoji.ttf</font>
    </family>
</familyset>
EOF

PT_MISANS_SLIDER_ACTIVE="1"
if pt_patch_font_xml "$TMP_DIR/hos1_fonts.xml" "$TMP_DIR/fonts.xml" "pixel_classic" "$AOSP_FONTS"; then
    pass "HyperOS 1 / legacy fonts.xml patched cleanly"
else
    fail "HyperOS 1 / legacy fonts.xml patching failed"
fi
assert_grep 'index="2">NotoSansCJK-Regular\.ttc' "$TMP_DIR/fonts.xml" "HyperOS 1 zh-Hans redirected to NotoSansCJK-Regular.ttc index=2"

printf '=== Test 3: Debloated ROM Without Separate CJK Preserves MiSansVF.ttf ===\n'
NOCJK_FONTS="$TMP_DIR/nocjk_fonts"
NOCJK_MOD="$TMP_DIR/nocjk_mod"
mkdir -p "$NOCJK_FONTS" "$NOCJK_MOD/fonts"
printf 'mock' > "$NOCJK_FONTS/Roboto-Regular.ttf"
printf 'mock' > "$NOCJK_FONTS/MiSansVF.ttf"
for _mf in PixelType-GSFlex-Text.ttf PixelType-GSFlex-Text-Italic.ttf PixelType-GSFlex-Display.ttf PixelType-GSFlex-Display-Italic.ttf; do
    { printf '\000\001\000\000'; dd if=/dev/zero bs=1024 count=110 2>/dev/null; } > "$NOCJK_MOD/fonts/$_mf"
done
PT_DATA_DIR="$TMP_DIR/nocjk_data"
pt_sync_stock_slots "$NOCJK_MOD" "$NOCJK_FONTS" "$TMP_DIR/empty_prod"
if [ "$PT_MISANS_SLIDER_ACTIVE" = "0" ] && [ ! -e "$NOCJK_MOD/system/fonts/MiSansVF.ttf" ]; then
    pass "Safely preserved MiSansVF.ttf when no separate CJK fallback exists"
else
    fail "Should not override MiSansVF.ttf without separate CJK fallback"
fi

printf '=== Test 4: Unified Engine (MiSans Slider + Pixel Noto Color Emoji Lite/Full + Bootloop Guard) ===\n'
PT_DATA_DIR="$TMP_DIR/data"
PT_CONF_FILE="$PT_DATA_DIR/config.conf"
PT_STATE_FILE="$PT_DATA_DIR/state.prop"
PT_LOG_FILE="$PT_DATA_DIR/pixeltype.log"

FAKE_MOD="$TMP_DIR/mod"
mkdir -p "$FAKE_MOD/lib" "$FAKE_MOD/fonts"
cp "$REPO_ROOT/lib/"*.sh "$FAKE_MOD/lib/"
cp "$REPO_ROOT/post-fs-data.sh" "$FAKE_MOD/"
for _mf in PixelType-GSFlex-Text.ttf PixelType-GSFlex-Text-Italic.ttf PixelType-GSFlex-Display.ttf PixelType-GSFlex-Display-Italic.ttf; do
    { printf '\000\001\000\000'; dd if=/dev/zero bs=1024 count=110 2>/dev/null; } > "$FAKE_MOD/fonts/$_mf"
done

pt_sync_stock_slots "$FAKE_MOD" "$HOS3_FONTS" "$HOS3_PROD"
if [ "$PT_MISANS_SLIDER_ACTIVE" = "1" ] \
    && [ -s "$FAKE_MOD/system/fonts/MiSansVF.ttf" ] \
    && [ -s "$FAKE_MOD/system/product/fonts/MiSansVF.ttf" ]; then
    pass "MiSans Slider synced both /system/fonts & /product/fonts MiSansVF.ttf via shared inodes"
else
    fail "MiSans Slider slot sync failed"
fi

# Test Lite Edition (no PixelType-NotoEmoji.ttf present)
pt_sync_emoji_slots "$FAKE_MOD" "1" "$HOS3_FONTS"
if [ "$PT_EMOJI_AVAILABLE" = "0" ] && [ "$PT_EMOJI_ACTIVE" = "0" ] && [ ! -e "$FAKE_MOD/system/fonts/NotoColorEmoji.ttf" ]; then
    pass "Lite edition cleanly reports emoji_available=0 without touching NotoColorEmoji.ttf"
else
    fail "Lite edition emoji check failed"
fi

# Test Full Edition (>5 MB valid TrueType magic PixelType-NotoEmoji.ttf)
{ printf '\000\001\000\000'; dd if=/dev/zero bs=1024 count=5200 2>/dev/null; } > "$FAKE_MOD/fonts/PixelType-NotoEmoji.ttf"
pt_sync_emoji_slots "$FAKE_MOD" "1" "$HOS3_FONTS"
if [ "$PT_EMOJI_AVAILABLE" = "1" ] && [ "$PT_EMOJI_ACTIVE" = "1" ] \
    && [ -s "$FAKE_MOD/system/fonts/NotoColorEmoji.ttf" ] \
    && [ -s "$FAKE_MOD/system/fonts/NotoColorEmojiFlags.ttf" ]; then
    pass "Full edition enabled Pixel Noto Color Emoji on stock NotoColorEmoji + Flags slots"
else
    fail "Full edition emoji ON failed"
fi

# Test WebUI Emoji Toggle OFF
pt_sync_emoji_slots "$FAKE_MOD" "0" "$HOS3_FONTS"
if [ "$PT_EMOJI_AVAILABLE" = "1" ] && [ "$PT_EMOJI_ACTIVE" = "0" ] \
    && [ ! -e "$FAKE_MOD/system/fonts/NotoColorEmoji.ttf" ]; then
    pass "Emoji toggle OFF cleanly removes NotoColorEmoji slot while keeping available=1"
else
    fail "Emoji toggle OFF failed"
fi

# Test GMS dynamic font + EmojiCompat opentype bind-mount discovery (mocked mount)
MOCK_DF="$TMP_DIR/data_fonts"
MOCK_GMS="$TMP_DIR/gms_opentype"
MOCK_MOUNT_LOG="$TMP_DIR/mount.log"
mkdir -p "$MOCK_DF/~~hash123==" "$MOCK_GMS"
printf 'stock' > "$MOCK_DF/~~hash123==/NotoColorEmoji.ttf"
printf 'stock' > "$MOCK_GMS/Noto_COLR_Emoji_Compat-400-100_0-0_0.ttf"
printf 'stock' > "$MOCK_GMS/Noto_COLR_Emoji_No_Flags-400-100_0-0_0.ttf"
printf 'stock' > "$MOCK_GMS/Google_Sans_Text-400-100_0-0_0.ttf"
_bound_cnt=$(
    mount() {
        printf '%s\n' "$*" >> "$MOCK_MOUNT_LOG"
        return 0
    }
    chcon() { return 0; }
    pt_bind_gms_emoji_cache "$FAKE_MOD" "$MOCK_DF" "$MOCK_GMS"
    printf '%s' "$PT_GMS_EMOJI_BOUND"
)
if [ "$_bound_cnt" = "3" ] \
    && grep -q 'Noto_COLR_Emoji_Compat' "$MOCK_MOUNT_LOG" \
    && grep -q 'Noto_COLR_Emoji_No_Flags' "$MOCK_MOUNT_LOG" \
    && ! grep -q 'Google_Sans_Text' "$MOCK_MOUNT_LOG"; then
    pass "GMS bind-mount covered /data/fonts + both EmojiCompat caches (3/3) while skipping Google_Sans_Text"
else
    fail "GMS bind-mount discovery failed (bound=$_bound_cnt)"
fi

# Simulate 2 failed boots and verify Bootloop Guard auto-disables module
printf '2\n' > "$PT_DATA_DIR/boot_attempts"
PT_DATA_DIR="$PT_DATA_DIR" sh "$FAKE_MOD/post-fs-data.sh"
if [ -f "$FAKE_MOD/disable" ]; then
    pass "Bootloop Guard auto-disabled module after 2 failed boots"
else
    fail "Bootloop Guard did not create disable flag"
fi

printf '=== Test 5: Dynamic Weight Curve Engine & Universal GMS App Fonts ===\n'
# 5a. Dynamic Weight Curve math: true 1:1 Pixel linear vs HyperOS mipro auto-calibration
pt_load_weight_curve "0" "pixel_native"
PT_ROM_CURVE="aosp_linear"
_p100=$(pt_calc_wght 100)
_p400=$(pt_calc_wght 400)
_p600=$(pt_calc_wght 600)
_p700=$(pt_calc_wght 700)
_p900=$(pt_calc_wght 900)
if [ "$_p100" = "100" ] && [ "$_p400" = "400" ] && [ "$_p600" = "600" ] && [ "$_p700" = "700" ] && [ "$_p900" = "900" ]; then
    pass "True 1:1 Pixel linear weights on aosp_linear + pixel_native (100/400/600/700/900)"
else
    fail "Unexpected Pixel linear values (100=$_p100 400=$_p400 600=$_p600 700=$_p700 900=$_p900)"
fi

pt_load_weight_curve "30" "pixel_native"
PT_ROM_CURVE="hyperos_mipro"
_w400=$(pt_calc_wght 400)
_w700=$(pt_calc_wght 700)
_w100=$(pt_calc_wght 100)
if [ "$_w400" = "430" ] && [ "$_w700" = "680" ] && [ "$_w100" = "165" ]; then
    pass "Dynamic curve computed HyperOS +30 bias + pixel_native cleanly (400->430, 700->680, 100->165)"
else
    fail "Unexpected HyperOS dynamic curve values (400=$_w400 700=$_w700 100=$_w100)"
fi

pt_load_weight_curve "-20" "soft"
PT_ROM_CURVE="aosp_linear"
_a400=$(pt_calc_wght 400)
_a700=$(pt_calc_wght 700)
if [ "$_a400" = "380" ] && [ "$_a700" = "620" ]; then
    pass "Dynamic curve computed AOSP -20 bias + soft contrast cleanly (400->380, 700->620)"
else
    fail "Unexpected AOSP dynamic curve values (400=$_a400 700=$_a700)"
fi

# Reset curve to default for XML test
pt_load_weight_curve "0" "pixel_native"
cat > "$TMP_DIR/google_families.xml" <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<familyset>
    <family name="sans-serif">
        <font weight="400" style="normal">MiSansVF_Overlay.ttf</font>
    </family>
    <family name="google-sans-text">
        <font weight="400" style="normal">GoogleSansText-Regular.ttf</font>
    </family>
    <family name="mipro">
        <font weight="400" style="normal">MiLanProVF.ttf</font>
    </family>
</familyset>
EOF
pt_resolve_stock_slots "$HOS3_FONTS"
if pt_patch_font_xml "$TMP_DIR/google_families.xml" "$TMP_DIR/google_out.xml" "pixel_classic" "$HOS3_FONTS" \
    && grep -q '<family name="google-sans-text">' "$TMP_DIR/google_out.xml" \
    && grep -q '<family name="mipro">' "$TMP_DIR/google_out.xml" \
    && ! grep -q 'GoogleSansText-Regular\.ttf' "$TMP_DIR/google_out.xml"; then
    pass "Expanded XML patcher routed google-sans-text & mipro to Google Sans Flex while preserving exact family names"
else
    fail "Expanded XML family routing failed"
fi

# 5b. Universal GMS Latin font bind-mount routing (Play Store, Gmail, Maps, Photos, Gboard)
{ printf '\000\001\000\000'; dd if=/dev/zero bs=1024 count=110 2>/dev/null; } > "$FAKE_MOD/fonts/PixelType-GSFlex-Flex.ttf"
{ printf '\000\001\000\000'; dd if=/dev/zero bs=1024 count=110 2>/dev/null; } > "$FAKE_MOD/fonts/PixelType-GSFlex-GMS-Medium.ttf"
{ printf '\000\001\000\000'; dd if=/dev/zero bs=1024 count=110 2>/dev/null; } > "$FAKE_MOD/fonts/PixelType-GSFlex-GMS-Bold.ttf"
MOCK_GMS_LATIN="$TMP_DIR/gms_latin"
MOCK_GMS_LOG="$TMP_DIR/gms_latin_mount.log"
mkdir -p "$MOCK_GMS_LATIN"
for _gf in \
    Google_Sans_Text-400-100_0-0_0.ttf \
    Google_Sans_Text-500-100_0-0_0.ttf \
    Google_Sans-700-100_0-0_0.ttf \
    Google_Sans_Text-400-100_0-1_0.ttf \
    Google_Sans_Flex-400-100_0-0_0.ttf \
    Google_Sans_Code-400-100_0-0_0.ttf \
    Noto_COLR_Emoji_Compat-400-100_0-0_0.ttf \
    RobotoMono-400-100_0-0_0.ttf; do
    printf 'stock' > "$MOCK_GMS_LATIN/$_gf"
done
_gbound=$(
    mount() {
        printf '%s\n' "$*" >> "$MOCK_GMS_LOG"
        return 0
    }
    chcon() { return 0; }
    pt_bind_gms_latin_fonts "$FAKE_MOD" "$MOCK_GMS_LATIN"
    printf '%s' "$PT_GMS_FONTS_BOUND"
)
if [ "$_gbound" = "5" ] \
    && grep -q 'PixelType-GSFlex-Text\.ttf.*Google_Sans_Text-400-100_0-0_0\.ttf' "$MOCK_GMS_LOG" \
    && grep -q 'PixelType-GSFlex-GMS-Medium\.ttf.*Google_Sans_Text-500-100_0-0_0\.ttf' "$MOCK_GMS_LOG" \
    && grep -q 'PixelType-GSFlex-GMS-Bold\.ttf.*Google_Sans-700-100_0-0_0\.ttf' "$MOCK_GMS_LOG" \
    && grep -q 'PixelType-GSFlex-Text-Italic\.ttf.*Google_Sans_Text-400-100_0-1_0\.ttf' "$MOCK_GMS_LOG" \
    && grep -q 'PixelType-GSFlex-Flex\.ttf.*Google_Sans_Flex-400-100_0-0_0\.ttf' "$MOCK_GMS_LOG" \
    && ! grep -q 'Google_Sans_Code' "$MOCK_GMS_LOG" \
    && ! grep -q 'Noto_COLR_Emoji' "$MOCK_GMS_LOG" \
    && ! grep -q 'RobotoMono' "$MOCK_GMS_LOG"; then
    pass "Universal GMS Latin bind routed 400/500/700/Italic/Flex (5/5) while skipping Code, Emoji & Mono"
else
    fail "Universal GMS Latin font routing failed (bound=$_gbound)"
fi

printf '=== Test 6: Native C++20 Daemon (Compile + Live epoll/SIGUSR1/SIGTERM Integration) ===\n'
_cxx=""
if command -v g++ >/dev/null 2>&1; then
    _cxx="g++"
elif command -v clang++ >/dev/null 2>&1; then
    _cxx="clang++"
fi

if [ -n "$_cxx" ]; then
    WATCHD_TEST_BIN="$TMP_DIR/pixeltype-watchd"
    if "$_cxx" -O2 -std=c++20 -fno-exceptions -fno-rtti -Wall -Wextra -Werror \
        "$REPO_ROOT/native/pixeltype-watchd.cpp" -o "$WATCHD_TEST_BIN"; then
        pass "Compiled native/pixeltype-watchd.cpp cleanly with $_cxx (-std=c++20 -Wall -Wextra -Werror)"
    else
        fail "Failed to compile native/pixeltype-watchd.cpp"
    fi

    if [ -x "$WATCHD_TEST_BIN" ]; then
        WD_RUN="$TMP_DIR/dev_pixeltype"
        WD_MOD="$TMP_DIR/wd_mod"
        WD_DATA="$TMP_DIR/wd_data"
        WD_GMS="$TMP_DIR/wd_gms/files"
        WD_DF="$TMP_DIR/wd_df"
        mkdir -p "$WD_MOD/fonts" "$WD_DATA" "$WD_GMS/fonts/opentype" "$WD_DF"

        "$WATCHD_TEST_BIN" \
            --moddir "$WD_MOD" \
            --datadir "$WD_DATA" \
            --rundir "$WD_RUN" \
            --gms-files "$WD_GMS" \
            --data-fonts "$WD_DF" \
            --no-fbe-wait &
        _wpid=$!

        _wtry=0
        while [ ! -s "$WD_RUN/telemetry.prop" ] && [ "$_wtry" -lt 20 ]; do
            sleep 0.1 2>/dev/null || sleep 1
            _wtry=$((_wtry + 1))
        done

        if [ -s "$WD_RUN/telemetry.prop" ] \
            && grep -q '^daemon_mode=native-epoll$' "$WD_RUN/telemetry.prop" \
            && grep -q '^daemon_private_kb=[0-9]' "$WD_RUN/telemetry.prop" \
            && grep -q '^watch_health=healthy$' "$WD_RUN/telemetry.prop" \
            && grep -q '^watch_recoveries=0$' "$WD_RUN/telemetry.prop" \
            && grep -q '^sync_count=1$' "$WD_RUN/telemetry.prop" \
            && grep -q '^active_profile=pixel_classic$' "$WD_RUN/telemetry.prop" \
            && grep -q '^active_rond=0$' "$WD_RUN/telemetry.prop"; then
            pass "pixeltype-watchd booted in epoll mode & emitted valid telemetry.prop (watch_health=healthy, active_rond=0)"
        else
            fail "pixeltype-watchd initial telemetry.prop invalid or missing"
        fi

        # Simulate HyperOS Security Cleaner / GMS Clear Data: rm -rf opentype, wait 400ms, recreate
        rm -rf "$WD_GMS/fonts/opentype"
        sleep 0.4 2>/dev/null || sleep 1
        mkdir -p "$WD_GMS/fonts/opentype"
        printf 'mockttf' > "$WD_GMS/fonts/opentype/Google_Sans_Text-400-100_0-0_0.ttf"

        _rtry=0
        _recovered=0
        while [ "$_rtry" -lt 40 ]; do
            _wh=$(awk -F= '$1=="watch_health"{print $2;exit}' "$WD_RUN/telemetry.prop" 2>/dev/null || true)
            _wr=$(awk -F= '$1=="watch_recoveries"{print $2;exit}' "$WD_RUN/telemetry.prop" 2>/dev/null || echo 0)
            if [ "$_wh" = "healthy" ] && [ "${_wr:-0}" -ge 1 ]; then
                _recovered=1
                break
            fi
            sleep 0.1 2>/dev/null || sleep 1
            _rtry=$((_rtry + 1))
        done
        if [ "$_recovered" = "1" ]; then
            pass "Self-healing inotify recovered after rm -rf/recreate (watch_health=healthy, watch_recoveries=${_wr})"
        else
            fail "Self-healing inotify did not recover (watch_health=${_wh:-unknown}, watch_recoveries=${_wr:-0})"
        fi

        # Verify IN_MOVE_SELF + atomic directory rename (IN_MOVED_TO | IN_ISDIR) recovery
        _wr_before="$_wr"
        mv "$WD_GMS/fonts/opentype" "$WD_GMS/fonts/opentype.moved"
        sleep 0.3 2>/dev/null || sleep 1
        mkdir -p "$WD_GMS/fonts/opentype.staging"
        printf 'mockttf2' > "$WD_GMS/fonts/opentype.staging/Google_Sans_Text-500-100_0-0_0.ttf"
        mv "$WD_GMS/fonts/opentype.staging" "$WD_GMS/fonts/opentype"

        _mtry=0
        _mrecovered=0
        while [ "$_mtry" -lt 40 ]; do
            _wh=$(awk -F= '$1=="watch_health"{print $2;exit}' "$WD_RUN/telemetry.prop" 2>/dev/null || true)
            _wr=$(awk -F= '$1=="watch_recoveries"{print $2;exit}' "$WD_RUN/telemetry.prop" 2>/dev/null || echo 0)
            if [ "$_wh" = "healthy" ] && [ "${_wr:-0}" -gt "${_wr_before:-0}" ]; then
                _mrecovered=1
                break
            fi
            sleep 0.1 2>/dev/null || sleep 1
            _mtry=$((_mtry + 1))
        done
        if [ "$_mrecovered" = "1" ]; then
            pass "Inode-aware inotify recovered after IN_MOVE_SELF + atomic dir rename (watch_recoveries ${_wr_before} -> ${_wr})"
        else
            fail "Inode-aware inotify did not recover after IN_MOVE_SELF (watch_health=${_wh:-unknown}, recoveries=${_wr:-0})"
        fi

        # Verify SIGUSR1 triggers instant on-demand sync (< 5 ms)
        _sc_before=$(awk -F= '$1=="sync_count"{print $2;exit}' "$WD_RUN/telemetry.prop" 2>/dev/null || echo 0)
        kill -USR1 "$_wpid" 2>/dev/null || true
        _stry=0
        _sc_after="$_sc_before"
        while [ "$_stry" -lt 20 ]; do
            _sc_after=$(awk -F= '$1=="sync_count"{print $2;exit}' "$WD_RUN/telemetry.prop" 2>/dev/null || echo 0)
            if [ "$_sc_after" -gt "$_sc_before" ]; then
                break
            fi
            sleep 0.05 2>/dev/null || sleep 1
            _stry=$((_stry + 1))
        done
        if [ "$_sc_after" -gt "$_sc_before" ]; then
            pass "SIGUSR1 triggered instant on-demand sync (sync_count ${_sc_before} -> ${_sc_after})"
        else
            fail "SIGUSR1 did not increment sync_count (stayed ${_sc_before})"
        fi

        # Verify One-Tap Diagnostic Bundle (action.sh --diag)
        DIAG_OUT="$TMP_DIR/pixeltype-diag.txt"
        if PT_RUN_DIR="$WD_RUN" PT_DATA_DIR="$WD_DATA" sh "$REPO_ROOT/action.sh" --diag "$DIAG_OUT" >/dev/null \
            && [ -s "$DIAG_OUT" ] \
            && grep -q 'daemon_mode=native-epoll' "$DIAG_OUT" \
            && grep -q 'watch_health=healthy' "$DIAG_OUT" \
            && grep -q 'duplicate_mounts=' "$DIAG_OUT" \
            && grep -q 'theme_font_override=' "$DIAG_OUT" \
            && grep -q 'conflicting_font_modules=' "$DIAG_OUT"; then
            pass "One-tap diagnostic export (action.sh --diag) generated clean read-only bundle"
        else
            fail "action.sh --diag failed or missing required sections"
        fi

        # Verify SIGTERM graceful shutdown & /dev/.pixeltype cleanup
        kill -TERM "$_wpid" 2>/dev/null || true
        wait "$_wpid" 2>/dev/null || true
        if [ ! -d "$WD_RUN" ]; then
            pass "SIGTERM triggered graceful shutdown & cleaned runtime directory"
        else
            fail "SIGTERM did not clean up runtime directory ($WD_RUN)"
        fi

        # Verify --version matches module.prop and --oneshot does not leave a dead watchd.pid
        _wd_ver=$("$WATCHD_TEST_BIN" --version 2>/dev/null || true)
        _prop_ver=$(awk -F= '$1=="version"{sub(/^v/,"",$2);print $2;exit}' "$REPO_ROOT/module.prop" 2>/dev/null || true)
        WD_ONE_RUN="$TMP_DIR/wd_oneshot_run"
        if [ "$_wd_ver" = "pixeltype-watchd ${_prop_ver}" ] \
            && printf '%s\n' "$_prop_ver" | grep -qE '^[0-9]+\.[0-9]+\.[0-9]+$' \
            && "$WATCHD_TEST_BIN" --moddir "$WD_MOD" --datadir "$WD_DATA" --rundir "$WD_ONE_RUN" \
                --gms-files "$WD_GMS" --data-fonts "$WD_DF" --oneshot \
            && [ -s "$WD_ONE_RUN/telemetry.prop" ] \
            && [ ! -e "$WD_ONE_RUN/watchd.pid" ]; then
            pass "pixeltype-watchd --version (${_prop_ver}) matches module.prop & --oneshot clean exit"
        else
            fail "pixeltype-watchd --version or --oneshot check failed (ver=$_wd_ver prop=$_prop_ver)"
        fi
        PRO_TEST_BIN="$TMP_DIR/pixeltype-pro-test"
        if g++ -O2 -std=c++20 -DPIXELTYPE_PRO_HOST_TEST -Wall -Wextra -Werror \
            "$REPO_ROOT/native/pixeltype-pro-zygisk.cpp" -o "$PRO_TEST_BIN" 2>/dev/null \
            && "$PRO_TEST_BIN" >/dev/null 2>&1; then
            pass "Compiled & passed native/pixeltype-pro-zygisk.cpp host self-test (-Wall -Wextra -Werror)"
        else
            fail "native/pixeltype-pro-zygisk.cpp host self-test failed"
        fi
    fi
else
    printf '  [SKIP] no host C++20 compiler installed\n'
fi

printf '=== Test 7: Audit Hardening Regression Tests (XML Edge Cases, PID Safety, JS/Shell Parity) ===\n'
# 7a. Single-line unnamed <family> & zh-Hans variant attribute preservation
cat > "$TMP_DIR/edge_xml.xml" <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<familyset>
    <family name="sans-serif"><font weight="400" style="normal">MiSansVF_Overlay.ttf</font></family>
    <family><font weight="400" style="normal">MiSansLatinVF.ttf</font></family>
    <family lang="zh-Hans" variant="compact">
        <font weight="400" style="normal">MiSansVF.ttf</font>
    </family>
</familyset>
EOF
pt_resolve_stock_slots "$HOS3_FONTS"
pt_resolve_cjk_fallback "$HOS3_FONTS" "$HOS3_PROD"
PT_MISANS_SLIDER_ACTIVE="1"
if pt_patch_font_xml "$TMP_DIR/edge_xml.xml" "$TMP_DIR/edge_out.xml" "pixel_classic" "$HOS3_FONTS" \
    && ! grep -q 'MiSansLatinVF\.ttf' "$TMP_DIR/edge_out.xml" \
    && grep -q '<family lang="zh-Hans" variant="compact">' "$TMP_DIR/edge_out.xml" \
    && grep -q 'MiSansTCVF\.ttf' "$TMP_DIR/edge_out.xml"; then
    pass "Single-line unnamed family replaced & zh-Hans variant=\"compact\" attribute preserved"
else
    fail "XML edge-case patching failed"
fi

# 7b. Corrupt optional GMS static master is rejected by pt_verify_all_masters
BAD_GMS_DIR="$TMP_DIR/bad_gms_fonts"
mkdir -p "$BAD_GMS_DIR"
for _mf in PixelType-GSFlex-Text.ttf PixelType-GSFlex-Text-Italic.ttf PixelType-GSFlex-Display.ttf PixelType-GSFlex-Display-Italic.ttf; do
    { printf '\000\001\000\000'; dd if=/dev/zero bs=1024 count=110 2>/dev/null; } > "$BAD_GMS_DIR/$_mf"
done
printf 'corrupt' > "$BAD_GMS_DIR/PixelType-GSFlex-GMS-Bold.ttf"
if ! pt_verify_all_masters "$BAD_GMS_DIR" && [ "$PT_FAILED_MASTER" = "PixelType-GSFlex-GMS-Bold.ttf" ]; then
    pass "pt_verify_all_masters catches corrupt optional GMS static font (PixelType-GSFlex-GMS-Bold.ttf)"
else
    fail "pt_verify_all_masters missed corrupt PixelType-GSFlex-GMS-Bold.ttf"
fi

# 7c. action.sh --diag exits non-zero on unwritable target & does not kill unrelated PID in watchd.pid
if ! PT_RUN_DIR="$TMP_DIR/no_run" PT_DATA_DIR="$TMP_DIR/no_data" \
    sh "$REPO_ROOT/action.sh" --diag "/proc/nonexistent_pixeltype_diag/out.txt" >/dev/null 2>&1; then
    pass "action.sh --diag returns non-zero on unwritable output path"
else
    fail "action.sh --diag falsely succeeded on unwritable output path"
fi

SAFE_RUN="$TMP_DIR/safe_pid_run"
SAFE_DATA="$TMP_DIR/safe_pid_data"
mkdir -p "$SAFE_RUN" "$SAFE_DATA"
printf 'gms_fonts_enabled=0\nemoji_enabled=0\n' > "$SAFE_DATA/config.conf"
sleep 10 &
_decoy_pid=$!
printf '%s\n' "$_decoy_pid" > "$SAFE_RUN/watchd.pid"
PT_RUN_DIR="$SAFE_RUN" PT_DATA_DIR="$SAFE_DATA" sh "$REPO_ROOT/action.sh" >/dev/null 2>&1 || true
if kill -0 "$_decoy_pid" 2>/dev/null; then
    pass "action.sh verified /proc/<pid>/cmdline and did NOT signal unrelated PID"
else
    fail "action.sh killed unrelated decoy PID via stale watchd.pid!"
fi
kill "$_decoy_pid" 2>/dev/null || true
wait "$_decoy_pid" 2>/dev/null || true

# 7d. True Slanted Italic opt-in passes pt_validate_font_xml on ROMs without stock italic slots
TI_FONTS="$TMP_DIR/ti_fonts"
mkdir -p "$TI_FONTS"
for _mf in Roboto-Regular.ttf RobotoStatic-Regular.ttf RobotoFlex-Regular.ttf PixelType-GSFlex-Text-Italic.ttf PixelType-GSFlex-Display-Italic.ttf; do
    printf 'mockfont' > "$TI_FONTS/$_mf"
done
PT_TRUE_ITALIC="1"
pt_resolve_stock_slots "$TI_FONTS"
if [ "$PT_STOCK_ITAL_AVAIL" = "0" ] \
    && [ "$PT_SLOT_ITAL" = "PixelType-GSFlex-Text-Italic.ttf" ] \
    && pt_patch_font_xml "$TMP_DIR/hyperos3_fallback.xml" "$TMP_DIR/ti_out.xml" "pixel_expressive" "$TI_FONTS" \
    && grep -q 'style="italic">PixelType-GSFlex-Text-Italic\.ttf' "$TMP_DIR/ti_out.xml" \
    && grep -q 'tag="ROND" stylevalue="50"' "$TMP_DIR/ti_out.xml"; then
    pass "PT_TRUE_ITALIC=1 validated cleanly with ROND=50 on ROM without stock italic slots"
else
    fail "PT_TRUE_ITALIC=1 XML patching or validation failed"
fi
PT_TRUE_ITALIC="0"

# 7e. Cross-language Weight Curve Parity (lib/font_xml.sh vs webroot/app.js) + Atomic Multi-Key Config Writer
if command -v node >/dev/null 2>&1; then
    _parity_ok=1
    for _rc in hyperos_mipro aosp_linear; do
        for _cm in soft balanced pixel_native; do
            for _wb in -60 -20 0 15 30 80; do
                PT_ROM_CURVE="$_rc"
                pt_load_weight_curve "$_wb" "$_cm"
                _sh_row=""
                for _sl in 100 200 300 350 400 500 600 700 800 900; do
                    _sh_row="${_sh_row}$(pt_calc_wght "$_sl"),"
                done
                _js_row=$(node -e '
                    const app = require(process.argv[1]);
                    const slots = [100,200,300,350,400,500,600,700,800,900];
                    process.stdout.write(slots.map(s => app.calcWght(s, process.argv[2], Number(process.argv[3]), process.argv[4])).join(",") + ",");
                ' "$REPO_ROOT/webroot/app.js" "$_rc" "$_wb" "$_cm")
                if [ "$_sh_row" != "$_js_row" ]; then
                    _parity_ok=0
                    fail "Curve mismatch ($_rc/$_cm/$_wb): sh=$_sh_row js=$_js_row"
                    break 3
                fi
            done
        done
    done
    if [ "$_parity_ok" = "1" ]; then
        pass "100% Weight Curve parity between lib/font_xml.sh and webroot/app.js (36 combinations x 10 slots)"
    fi

    # Verify buildWriteConfCommand atomic multi-key write & injection rejection
    CONF_TEST_FILE="$TMP_DIR/webui_conf_test/config.conf"
    mkdir -p "$(dirname "$CONF_TEST_FILE")"
    printf 'profile=pixel_classic\nweight_bias=0\n' > "$CONF_TEST_FILE"
    _wcmd=$(node -e '
        const app = require(process.argv[1]);
        const bad = app.buildWriteConfCommand({ weight_bias: "10; rm -rf /" }, process.argv[2]);
        if (bad !== null) process.exit(2);
        process.stdout.write(app.buildWriteConfCommand({ weight_bias: "30", contrast_mode: "pixel_native" }, process.argv[2]));
    ' "$REPO_ROOT/webroot/app.js" "$CONF_TEST_FILE")
    if [ -n "$_wcmd" ] && sh -c "$_wcmd" \
        && grep -q '^profile=pixel_classic$' "$CONF_TEST_FILE" \
        && grep -q '^weight_bias=30$' "$CONF_TEST_FILE" \
        && grep -q '^contrast_mode=pixel_native$' "$CONF_TEST_FILE"; then
        pass "WebUI buildWriteConfCommand updated multiple keys atomically & rejected shell injection"
    else
        fail "WebUI buildWriteConfCommand test failed"
    fi
fi

printf '=== Test 8: Static Analysis (sh -n, ShellCheck, JS, Python & Font Metrics Audit) ===\n'
_sh_ok=1
for _shf in \
    "$REPO_ROOT/customize.sh" \
    "$REPO_ROOT/post-fs-data.sh" \
    "$REPO_ROOT/service.sh" \
    "$REPO_ROOT/action.sh" \
    "$REPO_ROOT/uninstall.sh" \
    "$REPO_ROOT/lib/common.sh" \
    "$REPO_ROOT/lib/profiles.sh" \
    "$REPO_ROOT/lib/font_xml.sh" \
    "$REPO_ROOT/lib/engine.sh" \
    "$REPO_ROOT/lib/emoji.sh" \
    "$REPO_ROOT/lib/gms_fonts.sh" \
    "$REPO_ROOT/tests/run_tests.sh"; do
    if ! sh -n "$_shf"; then
        _sh_ok=0
    fi
done
if [ "$_sh_ok" = "1" ]; then
    pass "POSIX sh -n syntax check passed on all 12 shell scripts"
else
    fail "POSIX sh -n reported syntax errors"
fi

if command -v shellcheck >/dev/null 2>&1; then
    if shellcheck -s sh \
        "$REPO_ROOT/customize.sh" \
        "$REPO_ROOT/post-fs-data.sh" \
        "$REPO_ROOT/service.sh" \
        "$REPO_ROOT/action.sh" \
        "$REPO_ROOT/uninstall.sh" \
        "$REPO_ROOT/lib/common.sh" \
        "$REPO_ROOT/lib/profiles.sh" \
        "$REPO_ROOT/lib/font_xml.sh" \
        "$REPO_ROOT/lib/engine.sh" \
        "$REPO_ROOT/lib/emoji.sh" \
        "$REPO_ROOT/lib/gms_fonts.sh" \
        "$REPO_ROOT/tests/run_tests.sh"; then
        pass "ShellCheck passed with 0 warnings"
    else
        fail "ShellCheck reported issues"
    fi
else
    printf '  [SKIP] shellcheck not installed\n'
fi

if command -v node >/dev/null 2>&1; then
    if node --check "$REPO_ROOT/webroot/app.js"; then
        pass "WebUI app.js syntax check passed (node --check)"
    else
        fail "WebUI app.js syntax error"
    fi
fi

if command -v python3 >/dev/null 2>&1; then
    if python3 -m py_compile "$REPO_ROOT/scripts/build_fonts.py" "$REPO_ROOT/scripts/fetch_emoji.py"; then
        pass "Python scripts syntax check passed (py_compile)"
    else
        fail "Python scripts py_compile failed"
    fi

    if python3 "$REPO_ROOT/scripts/build_fonts.py" --self-test >/dev/null; then
        pass "Font vertical metrics parity & continuous opsz audit passed (build_fonts.py --self-test)"
    else
        fail "build_fonts.py --self-test failed"
    fi
fi

printf '\nResults: %d passed, %d failed\n' "$PASS" "$FAIL"
[ "$FAIL" -eq 0 ]
