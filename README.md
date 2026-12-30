# PixelType — Google Sans Flex Typography Engine

System-wide **Google Sans Flex** (Pixel Android 16 Material 3 Expressive, SIL OFL 1.1) typography module for **KernelSU / KernelSU Next / Magisk / APatch** on Android 12–17 (HyperOS, AOSP, One UI, ColorOS).

## Highlights
- **Official Google Sans Flex (`v5.000 Android`, OFL 1.1)** — 8 optical-calibrated variable & static masters (`Text opsz=18`, `Display opsz=36`, `Continuous Flex opsz=14..48`, `True Slanted Italic slnt=-10`, `HyperOS 3 MiSans avar`, and `GMS Medium/Bold`).
- **Zero Pill/Badge Stretching** — Preserves Google's official Android vertical metrics (`UPM=2000`, `hhea=1932/-572/0`) so Material 3 pills, buttons, and status bars stay perfectly centered.
- **3 Native `ROND` Roundness Presets in WebUI:**
  - **Pixel Classic** (`ROND=0`) — Crisp geometric Google Sans look.
  - **Pixel Expressive (M3)** (`ROND=50`) — Android 16 Material 3 Expressive terminals.
  - **Pixel Rounded** (`ROND=100`) — Full rounded Google Sans Flex aesthetic.
- **3 Editions:**
  - **Lite** — Google Sans Flex Dual-Optical + `pixeltype-watchd` (~228 KB RAM native C++20 `epoll` daemon) + Bootloop Guard.
  - **Full** — Lite + latest official **Pixel Noto Color Emoji**.
  - **Pro** — Full + **Zygisk Pixel OLED Rasterizer** (`zygisk/arm64-v8a.so`, built on official `topjohnwu/zygisk.hpp` + native `pltHookRegister` for TrueType autofitter stem darkening & `FT_LOAD_TARGET_LIGHT`).
- **HyperOS 3 Ready** — Preserves stock MiSans option (`Preserve Stock MiSans`), syncs HyperOS MiSans weight slider, and protects CJK fallback (`MiSansTCVF.ttf`) with zero tofu.

## License
Code licensed under MIT; Google Sans Flex & Noto Color Emoji are distributed under the SIL Open Font License 1.1 (OFL-1.1).
