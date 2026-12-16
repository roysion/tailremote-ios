#!/usr/bin/env python3
"""Generate the transparent brand mark (SVG + vector PDF) and launch color.

Usage:
    python3 scripts/make_brand.py

Requires CairoSVG for the PDF step (pip install cairosvg).
"""

from __future__ import annotations

import json
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SVG_PATH = ROOT / "docs" / "brandmark.svg"
IMAGE_SET = ROOT / "Resources" / "Assets.xcassets" / "BrandMark.imageset"
COLOR_SET = ROOT / "Resources" / "Assets.xcassets" / "LaunchBackground.colorset"

SVG = """<svg xmlns="http://www.w3.org/2000/svg" width="120" height="120" viewBox="0 0 1024 1024">
  <defs>
    <linearGradient id="screen" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0" stop-color="#1B2A3F"/>
      <stop offset="1" stop-color="#0D1522"/>
    </linearGradient>
  </defs>

  <rect x="142" y="210" width="740" height="476" rx="92" fill="url(#screen)" stroke="#F4F7FB" stroke-width="30"/>
  <rect x="452" y="680" width="120" height="92" rx="30" fill="#F4F7FB"/>
  <rect x="344" y="772" width="336" height="40" rx="20" fill="#F4F7FB"/>

  <path d="M 476 354 L 476 604 L 534 548 L 582 662 L 642 634 L 594 524 L 670 524 Z"
        fill="#2DD4BF" stroke="#091019" stroke-width="14" stroke-linejoin="round"/>

  <circle cx="796" cy="292" r="20" fill="#F4F7FB" opacity="0.92"/>
</svg>
"""

COLOR_CONTENTS = {
    "colors": [
        {
            "color": {
                "color-space": "srgb",
                "components": {
                    "alpha": "1.000",
                    "blue": "0.051",
                    "green": "0.031",
                    "red": "0.024",
                },
            },
            "idiom": "universal",
        }
    ],
    "info": {"author": "xcode", "version": 1},
}

IMAGE_CONTENTS = {
    "images": [{"filename": "BrandMark.pdf", "idiom": "universal"}],
    "info": {"author": "xcode", "version": 1},
    "properties": {"preserves-vector-representation": True},
}


def main() -> None:
    SVG_PATH.parent.mkdir(parents=True, exist_ok=True)
    SVG_PATH.write_text(SVG, encoding="utf-8")
    print(f"Wrote {SVG_PATH}")

    IMAGE_SET.mkdir(parents=True, exist_ok=True)
    (IMAGE_SET / "Contents.json").write_text(
        json.dumps(IMAGE_CONTENTS, indent=2) + "\n", encoding="utf-8"
    )

    COLOR_SET.mkdir(parents=True, exist_ok=True)
    (COLOR_SET / "Contents.json").write_text(
        json.dumps(COLOR_CONTENTS, indent=2) + "\n", encoding="utf-8"
    )

    try:
        import cairosvg  # type: ignore
    except ImportError:
        print(
            "CairoSVG not installed; open docs/brandmark.svg and export it as a "
            "vector PDF to Resources/Assets.xcassets/BrandMark.imageset/BrandMark.pdf"
        )
        return

    pdf_path = IMAGE_SET / "BrandMark.pdf"
    cairosvg.svg2pdf(url=str(SVG_PATH), write_to=str(pdf_path))
    print(f"Wrote {pdf_path}")


if __name__ == "__main__":
    main()
