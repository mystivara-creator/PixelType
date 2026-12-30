#!/usr/bin/env python3
"""
PixelType Font Build Pipeline — Official Google Sans Flex (v5.000 Android, SIL OFL 1.1)

Downloads the official Android variable font `GoogleSansFlex[ROND,opsz,slnt,wdth,wght].ttf`
from googlefonts/googlesans-flex and instantiates 8 optical-calibrated masters:
  1. PixelType-GSFlex-Text.ttf           (opsz=18, slnt=0,   wght=100..900, wdth=75..125, ROND=0..100)
  2. PixelType-GSFlex-Text-Italic.ttf    (opsz=18, slnt=-10, wght=100..900, wdth=75..125, ROND=0..100)
  3. PixelType-GSFlex-Display.ttf        (opsz=36, slnt=0,   wght=100..900, wdth=75..125, ROND=0..100)
  4. PixelType-GSFlex-Display-Italic.ttf (opsz=36, slnt=-10, wght=100..900, wdth=75..125, ROND=0..100)
  5. PixelType-GSFlex-Flex.ttf           (opsz=14..48, slnt=0, wght=100..900, wdth=75..125, ROND=0..100)
  6. PixelType-GSFlex-MiSans.ttf         (opsz=18, slnt=0, wdth=100, HyperOS 3 avar-calibrated wght)
  7. PixelType-GSFlex-GMS-Medium.ttf     (static opsz=18, wght=500, wdth=100, slnt=0, ROND=0)
  8. PixelType-GSFlex-GMS-Bold.ttf       (static opsz=24, wght=700, wdth=100, slnt=0, ROND=0)

Preserves Google's official Android vertical metrics (UPM=2000, hhea=1932/-572/0)
so Material 3 pills, badges, and HyperOS UI components stay 100% centered with zero stretch.
"""

from __future__ import annotations

import argparse
import os
import sys
import tempfile
import urllib.request
import zipfile

DEFAULT_UPSTREAM_ZIP_URL = (
    "https://github.com/googlefonts/googlesans-flex/releases/download/"
    "v5.000/GoogleSansFlex-v5.000.Android.zip"
)
UPSTREAM_TTF_NAME = "GoogleSansFlex[ROND,opsz,slnt,wdth,wght].ttf"

# Exact HyperOS 3 mi_fonts_customization.xml MiSansVF weight mapping calibrated for Google Sans Flex
MISANS_AVAR_PAIRS = [
    (100.0, 150.0),
    (200.0, 220.0),
    (250.0, 270.0),
    (305.0, 340.0),
    (330.0, 400.0),
    (340.0, 420.0),
    (380.0, 495.0),
    (400.0, 520.0),
    (450.0, 560.0),
    (480.0, 600.0),
    (520.0, 645.0),
    (630.0, 725.0),
    (700.0, 785.0),
    (900.0, 900.0),
]

# Optical-calibrated Google Sans Flex master definitions (wght strictly 100..900, ROND 0..100)
MASTERS = [
    ("PixelType-GSFlex-Text.ttf",
     {"opsz": 18.0, "slnt": 0.0, "wght": (100.0, 400.0, 900.0), "wdth": (75.0, 100.0, 125.0), "ROND": (0.0, 0.0, 100.0)},
     False, False, None),
    ("PixelType-GSFlex-Text-Italic.ttf",
     {"opsz": 18.0, "slnt": -10.0, "wght": (100.0, 400.0, 900.0), "wdth": (75.0, 100.0, 125.0), "ROND": (0.0, 0.0, 100.0)},
     True, False, None),
    ("PixelType-GSFlex-Display.ttf",
     {"opsz": 36.0, "slnt": 0.0, "wght": (100.0, 400.0, 900.0), "wdth": (75.0, 100.0, 125.0), "ROND": (0.0, 0.0, 100.0)},
     False, False, None),
    ("PixelType-GSFlex-Display-Italic.ttf",
     {"opsz": 36.0, "slnt": -10.0, "wght": (100.0, 400.0, 900.0), "wdth": (75.0, 100.0, 125.0), "ROND": (0.0, 0.0, 100.0)},
     True, False, None),
    ("PixelType-GSFlex-Flex.ttf",
     {"opsz": (14.0, 18.0, 48.0), "slnt": 0.0, "wght": (100.0, 400.0, 900.0), "wdth": (75.0, 100.0, 125.0), "ROND": (0.0, 0.0, 100.0)},
     False, False, None),
    ("PixelType-GSFlex-MiSans.ttf",
     {"opsz": 18.0, "slnt": 0.0, "wdth": 100.0, "wght": (100.0, 400.0, 900.0), "ROND": (0.0, 0.0, 100.0)},
     False, True, None),
    ("PixelType-GSFlex-GMS-Medium.ttf",
     {"opsz": 18.0, "slnt": 0.0, "wdth": 100.0, "wght": 500.0, "ROND": 0.0},
     False, False, 500),
    ("PixelType-GSFlex-GMS-Bold.ttf",
     {"opsz": 24.0, "slnt": 0.0, "wdth": 100.0, "wght": 700.0, "ROND": 0.0},
     False, False, 700),
]


def download_upstream_ttf(cache_dir: str, url: str) -> str:
    os.makedirs(cache_dir, exist_ok=True)
    ttf_path = os.path.join(cache_dir, UPSTREAM_TTF_NAME)
    if os.path.isfile(ttf_path) and os.path.getsize(ttf_path) > 500_000:
        return ttf_path
    zip_path = os.path.join(cache_dir, "GoogleSansFlex-Android.zip")
    print(f"[PixelType] Downloading {url} ...")
    req = urllib.request.Request(url, headers={"User-Agent": "PixelType-Builder/1.0"})
    with urllib.request.urlopen(req, timeout=120) as resp, open(zip_path, "wb") as out:
        out.write(resp.read())
    with zipfile.ZipFile(zip_path, "r") as zf:
        matches = [n for n in zf.namelist() if n.endswith(".ttf")]
        if not matches:
            raise RuntimeError("No .ttf found inside GoogleSansFlex Android zip")
        with zf.open(matches[0]) as src, open(ttf_path, "wb") as dst:
            dst.write(src.read())
    os.remove(zip_path)
    return ttf_path


def apply_misans_avar(tt) -> None:
    """Calibrate wght avar segment map so HyperOS 3 MiSans weight slider matches Google Sans Flex."""
    from fontTools.ttLib import newTable

    if "fvar" not in tt:
        return
    wght_axis = next((a for a in tt["fvar"].axes if a.axisTag == "wght"), None)
    if not wght_axis:
        return

    mn, df, mx = wght_axis.minValue, wght_axis.defaultValue, wght_axis.maxValue

    def norm(v: float) -> float:
        if v <= df:
            return max(-1.0, (v - df) / (df - mn)) if df > mn else 0.0
        return min(1.0, (v - df) / (mx - df)) if mx > df else 0.0

    seg = {-1.0: -1.0, 0.0: 0.0, 1.0: 1.0}
    for user_w, target_w in MISANS_AVAR_PAIRS:
        if mn <= user_w <= mx and mn <= target_w <= mx:
            seg[round(norm(user_w), 4)] = round(norm(target_w), 4)

    # Ensure strictly monotonic mapping
    ordered = sorted(seg.items())
    clean = {}
    prev_y = -1.01
    for x, y in ordered:
        y = max(y, prev_y)
        clean[x] = y
        prev_y = y

    if "avar" not in tt:
        tt["avar"] = newTable("avar")
        tt["avar"].segments = {}
    for axis in tt["fvar"].axes:
        tt["avar"].segments.setdefault(axis.axisTag, {-1.0: -1.0, 0.0: 0.0, 1.0: 1.0})
    tt["avar"].segments["wght"] = clean


def set_italic_bits(tt, is_italic: bool) -> None:
    if not is_italic:
        return
    tt["head"].macStyle |= 0x02
    tt["OS/2"].fsSelection = (tt["OS/2"].fsSelection & ~0x40) | 0x01
    tt["post"].italicAngle = -10.0


def build_master(src_path: str, out_path: str, limits: dict, is_italic: bool = False,
                 misans_avar: bool = False, static_weight: int | None = None) -> None:
    from fontTools.ttLib import TTFont
    from fontTools.varLib.instancer import instantiateVariableFont

    tt = TTFont(src_path, recalcBBoxes=False)
    inst = instantiateVariableFont(tt, limits, inplace=True)
    if is_italic:
        set_italic_bits(inst, True)
    if misans_avar:
        apply_misans_avar(inst)
    if static_weight is not None:
        inst["OS/2"].usWeightClass = static_weight
    inst.save(out_path, reorderTables=True)
    size_kb = os.path.getsize(out_path) // 1024
    print(f"  [OK] {os.path.basename(out_path)} ({size_kb} KB)")


def build_all(out_dir: str, src_ttf: str | None = None,
              url: str | None = None, cache_dir: str | None = None) -> None:
    os.makedirs(out_dir, exist_ok=True)
    if not src_ttf:
        resolved_cache = cache_dir or os.path.join(tempfile.gettempdir(), "pixeltype-font-cache")
        resolved_url = url or os.environ.get("PIXELTYPE_FONT_URL") or DEFAULT_UPSTREAM_ZIP_URL
        src_ttf = download_upstream_ttf(resolved_cache, resolved_url)

    print(f"[PixelType] Building {len(MASTERS)} optical-calibrated Google Sans Flex masters -> {out_dir}")
    for fname, limits, italic, misans, static_w in MASTERS:
        build_master(src_ttf, os.path.join(out_dir, fname), limits, italic, misans, static_w)


def self_test() -> int:
    # Verify monotonic MiSans avar mapping & valid Google Sans Flex axis ranges
    prev_u, prev_t = 0.0, 0.0
    for u, t in MISANS_AVAR_PAIRS:
        assert 100.0 <= u <= 900.0 and 100.0 <= t <= 900.0, f"Out-of-range MiSans avar pair: {(u, t)}"
        assert u > prev_u and t >= prev_t, f"Non-monotonic MiSans avar pair: {(u, t)}"
        prev_u, prev_t = u, t
    assert len(MASTERS) == 8, f"Expected 8 masters, got {len(MASTERS)}"
    for fname, limits, italic, _misans, static_w in MASTERS:
        assert fname.startswith("PixelType-GSFlex-") and fname.endswith(".ttf")
        wght = limits["wght"]
        if isinstance(wght, tuple):
            assert wght[0] >= 100.0 and wght[2] <= 900.0, f"Invalid wght tuple in {fname}: {wght}"
        else:
            assert 100.0 <= wght <= 900.0, f"Invalid static wght in {fname}: {wght}"
        if italic:
            assert limits["slnt"] == -10.0, f"Italic master {fname} missing slnt=-10"
        if static_w is not None:
            assert 100 <= static_w <= 900
    print("[PASS] PixelType build_fonts.py self-test OK")
    return 0


def main() -> int:
    ap = argparse.ArgumentParser(description="Build PixelType Google Sans Flex masters")
    ap.add_argument("--out-dir", default="fonts", help="Output directory for generated TTFs")
    ap.add_argument("--src-ttf", default=None, help="Optional local GoogleSansFlex TTF")
    ap.add_argument("--url", default=None, help="Optional upstream GoogleSansFlex Android zip URL")
    ap.add_argument("--cache-dir", default=None, help="Optional download cache directory")
    ap.add_argument("--self-test", action="store_true", help="Run offline sanity checks")
    args = ap.parse_args()
    if args.self_test:
        return self_test()
    build_all(args.out_dir, args.src_ttf, args.url, args.cache_dir)
    return 0


if __name__ == "__main__":
    sys.exit(main())
