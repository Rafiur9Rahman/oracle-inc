"""Build the Oracle shop's final edge-depth and ambient-light integration."""

from __future__ import annotations

import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter


PROJECT_ROOT = Path(__file__).resolve().parents[2]
OUTPUT_DIR = PROJECT_ROOT / "art/props/shop"
SHADE_OUTPUT = OUTPUT_DIR / "shop_finish_01_edge_shade.png"
LIGHT_OUTPUT = OUTPUT_DIR / "shop_finish_01_ambient_light.png"
PREVIEW_OUTPUT = PROJECT_ROOT / "art/source/shop/shop_finish_01_native_preview.png"
BASE_PREVIEW = PROJECT_ROOT / "art/source/shop/floor_01_native_preview.png"

CANVAS_SIZE = (352, 224)


def _radial_glow(
    center: tuple[int, int],
    radius: tuple[int, int],
    colour: tuple[int, int, int],
    maximum_alpha: int,
) -> Image.Image:
    layer = Image.new("RGBA", CANVAS_SIZE, (0, 0, 0, 0))
    pixels = layer.load()
    cx, cy = center
    rx, ry = radius
    for y in range(max(0, cy - ry), min(CANVAS_SIZE[1], cy + ry + 1)):
        for x in range(max(0, cx - rx), min(CANVAS_SIZE[0], cx + rx + 1)):
            distance = math.sqrt(((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2)
            if distance >= 1.0:
                continue
            alpha = round(maximum_alpha * (1.0 - distance) ** 1.7)
            pixels[x, y] = (*colour, alpha)
    return layer


def _ambient_light() -> Image.Image:
    light = Image.new("RGBA", CANVAS_SIZE, (0, 0, 0, 0))

    # Soft rain-window spill. The blurred trapezoids establish direction while
    # the radial pools keep the effect from reading as hard stage spotlights.
    shafts = Image.new("RGBA", CANVAS_SIZE, (0, 0, 0, 0))
    draw = ImageDraw.Draw(shafts)
    draw.polygon(((90, 48), (140, 48), (186, 164), (68, 164)), fill=(49, 83, 210, 34))
    draw.polygon(((145, 48), (197, 48), (238, 155), (122, 155)), fill=(54, 91, 220, 30))
    shafts = shafts.filter(ImageFilter.GaussianBlur(radius=7.0))
    light = Image.alpha_composite(light, shafts)

    glows = (
        ((132, 112), (100, 80), (55, 92, 224), 54),
        ((176, 100), (74, 58), (255, 157, 52), 90),
        ((40, 76), (48, 44), (255, 147, 45), 72),
        ((257, 74), (52, 39), (255, 160, 55), 58),
        ((307, 135), (58, 66), (255, 145, 42), 78),
    )
    for center, radius, colour, alpha in glows:
        light = Image.alpha_composite(light, _radial_glow(center, radius, colour, alpha))
    return light


def _edge_shade() -> Image.Image:
    """Reinforce wall depth without covering the walkable actor layer."""
    shade = Image.new("RGBA", CANVAS_SIZE, (0, 0, 0, 0))
    pixels = shade.load()
    for y in range(CANVAS_SIZE[1]):
        for x in range(CANVAS_SIZE[0]):
            side_distance = min(x, CANVAS_SIZE[0] - 1 - x)
            side_strength = max(0.0, 1.0 - side_distance / 30.0)
            top_strength = 0.0
            if 52 <= y <= 90:
                top_strength = (1.0 - abs(y - 63) / 28.0) * 0.55
                top_strength = max(0.0, top_strength)
            corner_strength = 0.0
            if y >= 180:
                bottom = (y - 180) / 44.0
                corner_strength = bottom * side_strength * 0.65
            strength = max(side_strength * 0.72, top_strength, corner_strength)
            if strength <= 0.0:
                continue
            pixels[x, y] = (15, 8, 29, round(78 * min(1.0, strength)))
    return shade.filter(ImageFilter.GaussianBlur(radius=1.1))


def _save_preview(shade: Image.Image, light: Image.Image) -> None:
    room = Image.open(BASE_PREVIEW).convert("RGBA")
    shade_preview = shade.copy()
    shade_preview.putalpha(shade_preview.getchannel("A").point(lambda value: round(value * 0.55)))
    room = Image.alpha_composite(room, shade_preview)
    light_preview = light.copy()
    light_preview.putalpha(light_preview.getchannel("A").point(lambda value: round(value * 0.34)))
    room = Image.alpha_composite(room, light_preview)
    room.convert("RGB").save(PREVIEW_OUTPUT, optimize=True)


def main() -> None:
    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)
    shade = _edge_shade()
    light = _ambient_light()
    shade.save(SHADE_OUTPUT, optimize=True)
    light.save(LIGHT_OUTPUT, optimize=True)
    _save_preview(shade, light)
    print(f"saved {SHADE_OUTPUT.relative_to(PROJECT_ROOT)} {CANVAS_SIZE}")
    print(f"saved {LIGHT_OUTPUT.relative_to(PROJECT_ROOT)} {CANVAS_SIZE}")
    print(f"saved {PREVIEW_OUTPUT.relative_to(PROJECT_ROOT)}")


if __name__ == "__main__":
    main()
