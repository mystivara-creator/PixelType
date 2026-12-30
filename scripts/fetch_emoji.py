#!/usr/bin/env python3
"""Fetch the latest official Google Noto Color Emoji (Pixel Emoji) TTF for Full & Pro editions."""

from __future__ import annotations

import argparse
import os
import sys
import urllib.request

DEFAULT_NOTO_EMOJI_URL = (
    "https://raw.githubusercontent.com/google/fonts/main/ofl/notocoloremoji/NotoColorEmoji-Regular.ttf"
)


def main() -> int:
    ap = argparse.ArgumentParser(description="Download latest Pixel NotoColorEmoji.ttf")
    ap.add_argument("--out", default="fonts/PixelType-NotoEmoji.ttf")
    ap.add_argument("--url", default=None, help="Optional custom NotoColorEmoji.ttf URL")
    args = ap.parse_args()

    url = args.url or os.environ.get("PIXELTYPE_EMOJI_URL") or DEFAULT_NOTO_EMOJI_URL
    os.makedirs(os.path.dirname(args.out) or ".", exist_ok=True)
    print(f"[PixelType] Fetching official Pixel NotoColorEmoji.ttf -> {args.out}")
    req = urllib.request.Request(url, headers={"User-Agent": "PixelType-Builder/1.0"})
    with urllib.request.urlopen(req, timeout=120) as resp, open(args.out, "wb") as out:
        out.write(resp.read())

    sz = os.path.getsize(args.out)
    if sz < 2_000_000:
        raise RuntimeError(f"Downloaded NotoColorEmoji.ttf unexpectedly small: {sz} bytes")
    print(f"  [OK] {args.out} ({sz // 1024} KB)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
