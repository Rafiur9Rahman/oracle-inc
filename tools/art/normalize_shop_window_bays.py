"""Normalize and split the Oracle-shop rainy window source into runtime layers."""

from __future__ import annotations

import colorsys
from pathlib import Path

from PIL import Image, ImageEnhance, ImageFilter


PROJECT_ROOT = Path(__file__).resolve().parents[2]
SOURCE = PROJECT_ROOT / "art/source/shop/window_bays_concept_v01.png"
OUTPUT_DIR = PROJECT_ROOT / "art/props/shop"
REAR_OUTPUT = OUTPUT_DIR / "window_bays_01_rear_wall.png"
WINDOW_OUTPUT = OUTPUT_DIR / "window_bays_01_window_body.png"
CURTAIN_OUTPUT = OUTPUT_DIR / "window_bays_01_curtain_foreground.png"
LIGHT_OUTPUT = OUTPUT_DIR / "window_bays_01_rain_light.png"
PREVIEW_OUTPUT = PROJECT_ROOT / "art/source/shop/window_bays_01_native_preview.png"
BACKGROUND = PROJECT_ROOT / "art/maps/oracle_shop_background.png"

CANVAS_SIZE = (160, 96)  # ten tiles wide by six tiles tall
ROOM_POSITION = (80, -32)
SOURCE_ALPHA_THRESHOLD = 96
PALETTE_COLOURS = 128


def _fit_source() -> Image.Image:
    source = Image.open(SOURCE).convert("RGBA")
    hard_source_alpha = source.getchannel("A").point(
        lambda value: 255 if value >= SOURCE_ALPHA_THRESHOLD else 0
    )
    alpha_bounds = hard_source_alpha.getbbox()
    if alpha_bounds is None:
        raise ValueError(f"{SOURCE} contains no production-strength alpha")

    cropped = source.crop(alpha_bounds)
    scale = min(CANVAS_SIZE[0] / cropped.width, CANVAS_SIZE[1] / cropped.height)
    fitted_size = (
        max(1, round(cropped.width * scale)),
        max(1, round(cropped.height * scale)),
    )
    fitted = cropped.resize(fitted_size, Image.Resampling.LANCZOS)
    fitted = ImageEnhance.Color(fitted).enhance(1.12)
    fitted = ImageEnhance.Contrast(fitted).enhance(1.06)
    fitted = ImageEnhance.Sharpness(fitted).enhance(1.25)

    alpha = fitted.getchannel("A").point(lambda value: 255 if value >= 96 else 0)
    fitted = fitted.quantize(
        colors=PALETTE_COLOURS,
        method=Image.Quantize.FASTOCTREE,
        dither=Image.Dither.NONE,
    ).convert("RGBA")
    fitted.putalpha(alpha)

    fitted_bounds = fitted.getchannel("A").getbbox()
    if fitted_bounds is None:
        raise ValueError("normalized window module became fully transparent")
    fitted = fitted.crop(fitted_bounds)

    canvas = Image.new("RGBA", CANVAS_SIZE, (0, 0, 0, 0))
    offset = ((CANVAS_SIZE[0] - fitted.width) // 2, CANVAS_SIZE[1] - fitted.height)
    canvas.alpha_composite(fitted, offset)
    return canvas


def _split_material_layers(
    composite: Image.Image,
) -> tuple[Image.Image, Image.Image, Image.Image]:
    rear = Image.new("RGBA", CANVAS_SIZE, (0, 0, 0, 0))
    window = Image.new("RGBA", CANVAS_SIZE, (0, 0, 0, 0))
    curtain = Image.new("RGBA", CANVAS_SIZE, (0, 0, 0, 0))
    source_pixels = composite.load()
    rear_pixels = rear.load()
    window_pixels = window.load()
    curtain_pixels = curtain.load()

    for y in range(CANVAS_SIZE[1]):
        for x in range(CANVAS_SIZE[0]):
            red, green, blue, alpha = source_pixels[x, y]
            if alpha == 0:
                continue
            hue, saturation, value = colorsys.rgb_to_hsv(
                red / 255.0,
                green / 255.0,
                blue / 255.0,
            )
            is_curtain = saturation >= 0.28 and 0.69 <= hue <= 0.88 and value >= 0.13
            is_window = (
                saturation >= 0.24
                and 0.52 <= hue < 0.69
                and blue >= red * 1.08
            )
            pixel = (red, green, blue, alpha)
            if is_curtain:
                curtain_pixels[x, y] = pixel
            elif is_window:
                window_pixels[x, y] = pixel
            else:
                rear_pixels[x, y] = pixel

    return rear, window, curtain


def _rain_light_from(composite: Image.Image) -> Image.Image:
    cores = Image.new("RGBA", CANVAS_SIZE, (0, 0, 0, 0))
    source_pixels = composite.load()
    light_pixels = cores.load()

    for y in range(CANVAS_SIZE[1]):
        for x in range(CANVAS_SIZE[0]):
            red, green, blue, alpha = source_pixels[x, y]
            if alpha == 0:
                continue
            cool_highlight = blue >= 150 and blue >= red * 1.35 and green >= red * 1.08
            warm_highlight = red >= 180 and green >= 90 and blue <= 135 and red > green
            if cool_highlight:
                strength = min(105, max(22, blue - red))
                light_pixels[x, y] = (73, 132, 255, strength)
            elif warm_highlight:
                strength = min(145, max(28, red + green - blue - 225))
                light_pixels[x, y] = (255, 179, 68, strength)

    halo = cores.filter(ImageFilter.GaussianBlur(radius=0.9))
    return Image.alpha_composite(halo, cores)


def _save_preview(
    rear: Image.Image,
    window: Image.Image,
    curtain: Image.Image,
    light: Image.Image,
) -> None:
    background = Image.open(BACKGROUND).convert("RGBA")
    for layer in (rear, window, curtain):
        background.alpha_composite(layer, ROOM_POSITION)
    light_preview = light.copy()
    light_preview.putalpha(light_preview.getchannel("A").point(lambda value: value // 2))
    background.alpha_composite(light_preview, ROOM_POSITION)
    background.convert("RGB").save(PREVIEW_OUTPUT, optimize=True)


def main() -> None:
    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)
    composite = _fit_source()
    rear, window, curtain = _split_material_layers(composite)
    light = _rain_light_from(composite)

    rear.save(REAR_OUTPUT, optimize=True)
    window.save(WINDOW_OUTPUT, optimize=True)
    curtain.save(CURTAIN_OUTPUT, optimize=True)
    light.save(LIGHT_OUTPUT, optimize=True)
    _save_preview(rear, window, curtain, light)

    for path in (REAR_OUTPUT, WINDOW_OUTPUT, CURTAIN_OUTPUT, LIGHT_OUTPUT):
        print(f"saved {path.relative_to(PROJECT_ROOT)} {CANVAS_SIZE}")
    print(f"saved {PREVIEW_OUTPUT.relative_to(PROJECT_ROOT)}")


if __name__ == "__main__":
    main()
