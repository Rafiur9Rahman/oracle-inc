"""Normalize and split the Oracle's owner-side desk chair."""

from __future__ import annotations

from pathlib import Path

from PIL import Image, ImageEnhance


PROJECT_ROOT = Path(__file__).resolve().parents[2]
SOURCE = PROJECT_ROOT / "art/source/shop/oracle_desk_chair_concept_v01.png"
OUTPUT_DIR = PROJECT_ROOT / "art/props/shop"
BODY_OUTPUT = OUTPUT_DIR / "oracle_desk_chair_01_body.png"
FOREGROUND_OUTPUT = OUTPUT_DIR / "oracle_desk_chair_01_foreground.png"
PREVIEW_OUTPUT = PROJECT_ROOT / "art/source/shop/oracle_desk_chair_01_native_preview.png"
DESK_PREVIEW = PROJECT_ROOT / "art/source/shop/consultation_desk_01_native_preview.png"

CANVAS_SIZE = (32, 48)  # two by three 16px cells
VISIBLE_WIDTH = 30
VISIBLE_HEIGHT = 42
ROOM_POSITION = (152, 40)
VISIBLE_END_Y = 33  # the desk conceals the chair's lower legs
PALETTE_COLOURS = 64


def _normalize() -> Image.Image:
    source = Image.open(SOURCE).convert("RGBA")
    bounds = source.getchannel("A").getbbox()
    if bounds is None:
        raise ValueError("Oracle desk-chair source has no visible pixels")
    cropped = source.crop(bounds)
    scale = min(VISIBLE_WIDTH / cropped.width, VISIBLE_HEIGHT / cropped.height)
    size = (max(1, round(cropped.width * scale)), max(1, round(cropped.height * scale)))
    fitted = cropped.resize(size, Image.Resampling.LANCZOS)
    fitted = ImageEnhance.Color(fitted).enhance(1.05)
    fitted = ImageEnhance.Contrast(fitted).enhance(1.06)
    fitted = ImageEnhance.Sharpness(fitted).enhance(1.3)
    alpha = fitted.getchannel("A").point(lambda value: 255 if value >= 96 else 0)
    fitted = fitted.quantize(
        colors=PALETTE_COLOURS,
        method=Image.Quantize.FASTOCTREE,
        dither=Image.Dither.NONE,
    ).convert("RGBA")
    fitted.putalpha(alpha)

    canvas = Image.new("RGBA", CANVAS_SIZE, (0, 0, 0, 0))
    x = (CANVAS_SIZE[0] - fitted.width) // 2
    canvas.alpha_composite(fitted, (x, 0))
    return canvas


def _split(composite: Image.Image) -> tuple[Image.Image, Image.Image]:
    body = Image.new("RGBA", CANVAS_SIZE, (0, 0, 0, 0))
    foreground = Image.new("RGBA", CANVAS_SIZE, (0, 0, 0, 0))
    source_pixels = composite.load()
    body_pixels = body.load()
    foreground_pixels = foreground.load()

    for y in range(VISIBLE_END_Y):
        for x in range(CANVAS_SIZE[0]):
            pixel = source_pixels[x, y]
            if pixel[3] == 0:
                continue
            body_pixels[x, y] = pixel
            # Only the lower arm tips and front rail sit above a seated actor.
            if y >= 19 and (x <= 6 or x >= 25 or y >= 29):
                foreground_pixels[x, y] = pixel
    return body, foreground


def _save_preview(body: Image.Image, foreground: Image.Image) -> None:
    room = Image.open(DESK_PREVIEW).convert("RGBA")
    room.alpha_composite(body, ROOM_POSITION)
    room.alpha_composite(foreground, ROOM_POSITION)
    room.convert("RGB").save(PREVIEW_OUTPUT, optimize=True)


def main() -> None:
    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)
    composite = _normalize()
    body, foreground = _split(composite)
    body.save(BODY_OUTPUT, optimize=True)
    foreground.save(FOREGROUND_OUTPUT, optimize=True)
    _save_preview(body, foreground)
    for path in (BODY_OUTPUT, FOREGROUND_OUTPUT):
        print(f"saved {path.relative_to(PROJECT_ROOT)} {CANVAS_SIZE}")
    print(f"saved {PREVIEW_OUTPUT.relative_to(PROJECT_ROOT)}")


if __name__ == "__main__":
    main()
