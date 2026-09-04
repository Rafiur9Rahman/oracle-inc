"""Build deterministic runtime layers for the first Oracle-shop art chunk.

The generated image remains source material. This tool crops real alpha bounds,
fits the cupboard without distortion into a 5x5-tile canvas, reduces colour
noise, and exports separate body, foreground-lip, and local-light layers.
"""

from __future__ import annotations

from pathlib import Path

from PIL import Image, ImageEnhance, ImageFilter


PROJECT_ROOT = Path(__file__).resolve().parents[2]
SOURCE = PROJECT_ROOT / "art/source/shop/cupboard_concept_v01.png"
OUTPUT_DIR = PROJECT_ROOT / "art/props/shop"
BODY_OUTPUT = OUTPUT_DIR / "cupboard_01_body.png"
LIP_OUTPUT = OUTPUT_DIR / "cupboard_01_foreground.png"
LIGHT_OUTPUT = OUTPUT_DIR / "cupboard_01_light.png"
PREVIEW_OUTPUT = PROJECT_ROOT / "art/source/shop/cupboard_01_native_preview.png"
BACKGROUND = PROJECT_ROOT / "art/maps/oracle_shop_background.png"

CANVAS_SIZE = (80, 96)  # five tiles wide by six tiles tall
ROOM_POSITION = (16, 0)
PALETTE_COLOURS = 96
SOURCE_ALPHA_THRESHOLD = 96
FOREGROUND_HEIGHT = 8


def _fit_source() -> Image.Image:
    source = Image.open(SOURCE).convert("RGBA")
    source_alpha = source.getchannel("A")
    hard_source_alpha = source_alpha.point(
        lambda value: 255 if value >= SOURCE_ALPHA_THRESHOLD else 0
    )
    alpha_bounds = hard_source_alpha.getbbox()
    if alpha_bounds is None:
        raise ValueError(f"{SOURCE} contains no visible pixels")

    cropped = source.crop(alpha_bounds)
    scale = min(CANVAS_SIZE[0] / cropped.width, CANVAS_SIZE[1] / cropped.height)
    fitted_size = (
        max(1, round(cropped.width * scale)),
        max(1, round(cropped.height * scale)),
    )
    fitted = cropped.resize(fitted_size, Image.Resampling.LANCZOS)
    fitted = ImageEnhance.Color(fitted).enhance(1.18)
    fitted = ImageEnhance.Contrast(fitted).enhance(1.08)
    fitted = ImageEnhance.Sharpness(fitted).enhance(1.35)

    # Generated pseudo-pixel art contains thousands of nearly identical
    # colours. A fixed palette and hard alpha edge restore deliberate clusters.
    alpha = fitted.getchannel("A").point(lambda value: 255 if value >= 96 else 0)
    fitted = fitted.quantize(
        colors=PALETTE_COLOURS,
        method=Image.Quantize.FASTOCTREE,
        dither=Image.Dither.NONE,
    ).convert("RGBA")
    fitted.putalpha(alpha)

    # Re-trim after resampling so the collision-facing base is exactly aligned
    # to the bottom of the grid canvas rather than to discarded soft halo.
    fitted_bounds = fitted.getchannel("A").getbbox()
    if fitted_bounds is None:
        raise ValueError("normalized cupboard became fully transparent")
    fitted = fitted.crop(fitted_bounds)

    canvas = Image.new("RGBA", CANVAS_SIZE, (0, 0, 0, 0))
    offset = ((CANVAS_SIZE[0] - fitted.width) // 2, CANVAS_SIZE[1] - fitted.height)
    canvas.alpha_composite(fitted, offset)
    return canvas


def _split_depth_layers(composite: Image.Image) -> tuple[Image.Image, Image.Image]:
    body = composite.copy()
    foreground = Image.new("RGBA", CANVAS_SIZE, (0, 0, 0, 0))
    start_y = CANVAS_SIZE[1] - FOREGROUND_HEIGHT
    strip = composite.crop((0, start_y, CANVAS_SIZE[0], CANVAS_SIZE[1]))
    foreground.alpha_composite(strip, (0, start_y))
    body.paste((0, 0, 0, 0), (0, start_y, CANVAS_SIZE[0], CANVAS_SIZE[1]))
    return body, foreground


def _local_light_from(body: Image.Image) -> Image.Image:
    cores = Image.new("RGBA", CANVAS_SIZE, (0, 0, 0, 0))
    body_pixels = body.load()
    light_pixels = cores.load()

    for y in range(CANVAS_SIZE[1]):
        for x in range(CANVAS_SIZE[0]):
            red, green, blue, alpha = body_pixels[x, y]
            is_warm_highlight = (
                alpha > 0
                and red >= 185
                and green >= 95
                and blue <= 125
                and red > green
            )
            if is_warm_highlight:
                strength = min(150, max(32, red + green - blue - 230))
                light_pixels[x, y] = (255, 181, 72, strength)

    halo = cores.filter(ImageFilter.GaussianBlur(radius=1.15))
    return Image.alpha_composite(halo, cores)


def _save_preview(
    body: Image.Image,
    foreground: Image.Image,
    light: Image.Image,
) -> None:
    background = Image.open(BACKGROUND).convert("RGBA")
    background.alpha_composite(body, ROOM_POSITION)
    background.alpha_composite(foreground, ROOM_POSITION)
    light_preview = light.copy()
    light_preview.putalpha(light_preview.getchannel("A").point(lambda value: value // 2))
    background.alpha_composite(light_preview, ROOM_POSITION)
    background.convert("RGB").save(PREVIEW_OUTPUT, optimize=True)


def main() -> None:
    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)
    composite = _fit_source()
    body, foreground = _split_depth_layers(composite)
    light = _local_light_from(composite)

    body.save(BODY_OUTPUT, optimize=True)
    foreground.save(LIP_OUTPUT, optimize=True)
    light.save(LIGHT_OUTPUT, optimize=True)
    _save_preview(body, foreground, light)

    print(f"saved {BODY_OUTPUT.relative_to(PROJECT_ROOT)} {body.size}")
    print(f"saved {LIP_OUTPUT.relative_to(PROJECT_ROOT)} {foreground.size}")
    print(f"saved {LIGHT_OUTPUT.relative_to(PROJECT_ROOT)} {light.size}")
    print(f"saved {PREVIEW_OUTPUT.relative_to(PROJECT_ROOT)}")


if __name__ == "__main__":
    main()
