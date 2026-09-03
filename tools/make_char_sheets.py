#!/usr/bin/env python3
"""Downscale the AI concept walkcycle sheets into runtime character sheets.

Source: ../Oracle inc concept art/*walkcycle*.png  (1024x1536, 3 cols x 4 rows,
row order down/left/right/up, 3 frames per row, genuine alpha).
Output: art/characters/{name}_sheet.png  (96x128, 32x32 cells, same grid).

These are a mechanical cleanup pass, not final hand-pixelled atlases. Re-run
after the concept art is revised.

    python tools/make_char_sheets.py
"""
from PIL import Image
import numpy as np
import pathlib

HERE = pathlib.Path(__file__).resolve().parent
SRC = HERE.parent.parent / "Oracle inc concept art"
OUT = HERE.parent / "art" / "characters"

COLS, ROWS = 3, 4
CELL = 32
TARGET_H = 27          # character height within a cell
BASELINE = 31          # feet y within a cell

JOBS = {
    "mara":   "mara_venn_walkcycle_concept_v01",
    "rook":   "elian_rook_walkcycle_concept_transparent_v01",
    "calyx":  "sister_calyx_walkcycle_concept_v01",
    "oracle": "oracle_walkcycle_concept",
}


def tight_bbox(a):
    """bbox of pixels with alpha > 60, ignoring rows/cols with < 3 such pixels
    (kills stray glow specks that the diffusion model leaves behind)."""
    m = a[:, :, 3] > 60
    rows = np.where(m.sum(axis=1) >= 3)[0]
    cols = np.where(m.sum(axis=0) >= 3)[0]
    if len(rows) == 0 or len(cols) == 0:
        return None
    return cols[0], rows[0], cols[-1] + 1, rows[-1] + 1


def build(name: str, stem: str) -> None:
    im = Image.open(SRC / f"{stem}.png").convert("RGBA")
    w, h = im.size
    cw, ch = w / COLS, h / ROWS

    crops, maxh = [], 1
    for r in range(ROWS):
        for c in range(COLS):
            box = (round(c * cw), round(r * ch), round((c + 1) * cw), round((r + 1) * ch))
            sub = im.crop(box)
            bb = tight_bbox(np.array(sub))
            crop = sub.crop(bb) if bb else None
            if crop:
                maxh = max(maxh, crop.height)
            crops.append((r, c, crop))

    scale = TARGET_H / maxh
    sheet = Image.new("RGBA", (COLS * CELL, ROWS * CELL), (0, 0, 0, 0))
    for r, c, crop in crops:
        if crop is None:
            continue
        nw = max(1, round(crop.width * scale))
        nh = max(1, round(crop.height * scale))
        small = crop.resize((nw, nh), Image.LANCZOS)
        a = np.array(small)
        a[:, :, 3] = np.where(a[:, :, 3] >= 110, 255, 0).astype(np.uint8)
        small = Image.fromarray(a)
        px = c * CELL + (CELL - nw) // 2
        py = r * CELL + BASELINE - nh
        sheet.alpha_composite(small, (px, py))

    OUT.mkdir(parents=True, exist_ok=True)
    sheet.save(OUT / f"{name}_sheet.png")
    print(f"{name}_sheet.png  scale={scale:.3f}")


if __name__ == "__main__":
    for name, stem in JOBS.items():
        build(name, stem)
