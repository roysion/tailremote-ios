#!/usr/bin/env python3
"""Generate the TailRemote iOS app icon.

The source of truth is an SVG; this script writes it and, when ffmpeg (with
SVG support) is available, rasterizes it to an opaque 1024x1024 PNG.

Usage:
    python3 scripts/make_icon.py
"""

from __future__ import annotations

import shutil
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SVG_PATH = ROOT / "docs" / "icon.svg"
PNG_PATH = (
    ROOT
    / "Resources"
    / "Assets.xcassets"
    / "AppIcon.appiconset"
    / "AppIcon-1024.png"
)

SVG = """<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024">
  <defs>
    <linearGradient id="bg" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0" stop-color="#090C13"/>
      <stop offset="0.55" stop-color="#0D1522"/>
      <stop offset="1" stop-color="#101E2E"/>
    </linearGradient>
    <radialGradient id="glow" cx="50%" cy="42%" r="58%">
      <stop offset="0" stop-color="#2DD4BF" stop-opacity="0.20"/>
      <stop offset="0.55" stop-color="#2DD4BF" stop-opacity="0.06"/>
      <stop offset="1" stop-color="#2DD4BF" stop-opacity="0"/>
    </radialGradient>
    <linearGradient id="screen" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0" stop-color="#152235"/>
      <stop offset="1" stop-color="#0F1724"/>
    </linearGradient>
  </defs>

  <rect width="1024" height="1024" fill="url(#bg)"/>
  <rect width="1024" height="1024" fill="url(#glow)"/>

  <!-- monitor -->
  <rect x="142" y="210" width="740" height="476" rx="92" fill="url(#screen)" stroke="#F4F7FB" stroke-width="30"/>
  <!-- stand -->
  <rect x="452" y="680" width="120" height="92" rx="30" fill="#F4F7FB"/>
  <rect x="344" y="772" width="336" height="40" rx="20" fill="#F4F7FB"/>

  <!-- remote cursor -->
  <path d="M 476 354 L 476 604 L 534 548 L 582 662 L 642 634 L 594 524 L 670 524 Z"
        fill="#2DD4BF" stroke="#091019" stroke-width="14" stroke-linejoin="round"/>

  <!-- recording / online dot -->
  <circle cx="796" cy="292" r="20" fill="#F4F7FB" opacity="0.92"/>
</svg>
"""


def main() -> None:
    SVG_PATH.parent.mkdir(parents=True, exist_ok=True)
    SVG_PATH.write_text(SVG, encoding="utf-8")
    print(f"Wrote {SVG_PATH}")

    PNG_PATH.parent.mkdir(parents=True, exist_ok=True)

    try:
        import cairosvg  # type: ignore

        cairosvg.svg2png(
            url=str(SVG_PATH),
            write_to=str(PNG_PATH),
            output_width=1024,
            output_height=1024,
            background_color="#090C13",
        )
        from PIL import Image  # type: ignore

        with Image.open(PNG_PATH) as image:
            image.convert("RGB").save(PNG_PATH)
        print(f"Wrote {PNG_PATH}")
        return
    except ImportError:
        pass

    ffmpeg = shutil.which("ffmpeg")
    if ffmpeg:
        result = subprocess.run(
            [
                ffmpeg,
                "-y",
                "-loglevel",
                "error",
                "-i",
                str(SVG_PATH),
                "-frames:v",
                "1",
                "-pix_fmt",
                "rgb24",
                str(PNG_PATH),
            ],
            check=False,
        )
        if result.returncode == 0:
            print(f"Wrote {PNG_PATH}")
            return

    print(
        "Could not rasterize the SVG. Install CairoSVG (pip install cairosvg pillow) "
        "or convert docs/icon.svg to an opaque 1024x1024 PNG manually."
    )


if __name__ == "__main__":
    main()
