"""Extract, normalize and layer Oracle shop consultation desk chunk 04."""

from __future__ import annotations

import colorsys
from collections import deque
from pathlib import Path

from PIL import Image, ImageEnhance, ImageFilter


PROJECT_ROOT = Path(__file__).resolve().parents[2]
SOURCE = PROJECT_ROOT / "art/source/shop/consultation_desk_concept_v01.png"
EXTRACTED_SOURCE = PROJECT_ROOT / "art/source/shop/consultation_desk_extracted_v01.png"
OUTPUT_DIR = PROJECT_ROOT / "art/props/shop"
BODY_OUTPUT = OUTPUT_DIR / "consultation_desk_01_body.png"
FOREGROUND_OUTPUT = OUTPUT_DIR / "consultation_desk_01_foreground.png"
LIGHT_OUTPUT = OUTPUT_DIR / "consultation_desk_01_light.png"
PREVIEW_OUTPUT = PROJECT_ROOT / "art/source/shop/consultation_desk_01_native_preview.png"
BACKGROUND = PROJECT_ROOT / "art/maps/oracle_shop_background.png"

CANVAS_SIZE = (128, 96)  # eight tiles wide by six tiles tall
VISIBLE_WIDTH = 118
ROOM_POSITION = (112, 48)
PALETTE_COLOURS = 160


def _is_connected_backdrop(red: int, green: int, blue: int) -> bool:
    """Recognize only the pale neutral checker connected to an image edge."""
    return min(red, green, blue) >= 150 and max(red, green, blue) - min(red, green, blue) <= 28


def _extract_checkerboard() -> Image.Image:
    image = Image.open(SOURCE).convert("RGBA")
    width, height = image.size
    pixels = image.load()
    background = bytearray(width * height)
    queue: deque[tuple[int, int]] = deque()

    def enqueue(x: int, y: int) -> None:
        index = y * width + x
        if background[index]:
            return
        red, green, blue, _alpha = pixels[x, y]
        if not _is_connected_backdrop(red, green, blue):
            return
        background[index] = 1
        queue.append((x, y))

    for x in range(width):
        enqueue(x, 0)
        enqueue(x, height - 1)
    for y in range(height):
        enqueue(0, y)
        enqueue(width - 1, y)

    while queue:
        x, y = queue.popleft()
        if x > 0:
            enqueue(x - 1, y)
        if x + 1 < width:
            enqueue(x + 1, y)
        if y > 0:
            enqueue(x, y - 1)
        if y + 1 < height:
            enqueue(x, y + 1)

    extracted = image.copy()
    extracted_pixels = extracted.load()
    for y in range(height):
        for x in range(width):
            if background[y * width + x]:
                extracted_pixels[x, y] = (0, 0, 0, 0)
            else:
                red, green, blue, _alpha = extracted_pixels[x, y]
                extracted_pixels[x, y] = (red, green, blue, 255)

    extracted.save(EXTRACTED_SOURCE, optimize=True)
    return extracted


def _fit_source(extracted: Image.Image) -> Image.Image:
    alpha_bounds = extracted.getchannel("A").getbbox()
    if alpha_bounds is None:
        raise ValueError("background extraction removed the complete source")
    cropped = extracted.crop(alpha_bounds)

    scale = min(VISIBLE_WIDTH / cropped.width, CANVAS_SIZE[1] / cropped.height)
    fitted_size = (
        max(1, round(cropped.width * scale)),
        max(1, round(cropped.height * scale)),
    )
    fitted = cropped.resize(fitted_size, Image.Resampling.LANCZOS)
    fitted = ImageEnhance.Color(fitted).enhance(1.08)
    fitted = ImageEnhance.Contrast(fitted).enhance(1.05)
    fitted = ImageEnhance.Sharpness(fitted).enhance(1.22)

    alpha = fitted.getchannel("A").point(lambda value: 255 if value >= 96 else 0)
    fitted = fitted.quantize(
        colors=PALETTE_COLOURS,
        method=Image.Quantize.FASTOCTREE,
        dither=Image.Dither.NONE,
    ).convert("RGBA")
    fitted.putalpha(alpha)

    fitted_bounds = fitted.getchannel("A").getbbox()
    if fitted_bounds is None:
        raise ValueError("normalized desk became fully transparent")
    fitted = fitted.crop(fitted_bounds)

    canvas = Image.new("RGBA", CANVAS_SIZE, (0, 0, 0, 0))
    canvas.alpha_composite(fitted, (0, CANVAS_SIZE[1] - fitted.height))
    return canvas


def _foreground_from(composite: Image.Image) -> Image.Image:
    """Create actor occlusion only for the desk lip/runner and chair front."""
    foreground = Image.new("RGBA", CANVAS_SIZE, (0, 0, 0, 0))
    source_pixels = composite.load()
    foreground_pixels = foreground.load()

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
            violet = saturation >= 0.22 and 0.61 <= hue <= 0.86
            rug_like = violet and y >= 61
            # A fixed-z desk lip would hide the head of anyone approaching
            # from the south. Only the chair's existing room-space front band
            # (world y=112..134) belongs above the seated/approaching actor.
            chair_front = 43 <= x <= 78 and 64 <= y <= 86 and not rug_like
            if chair_front:
                foreground_pixels[x, y] = (red, green, blue, alpha)

    return foreground


def _local_light_from(composite: Image.Image) -> Image.Image:
    cores = Image.new("RGBA", CANVAS_SIZE, (0, 0, 0, 0))
    source_pixels = composite.load()
    light_pixels = cores.load()

    for y in range(CANVAS_SIZE[1]):
        for x in range(CANVAS_SIZE[0]):
            red, green, blue, alpha = source_pixels[x, y]
            if alpha == 0:
                continue
            warm = red >= 175 and green >= 90 and blue <= 135 and red > green
            crystal = 45 <= x <= 70 and 25 <= y <= 50 and blue >= 145 and blue > red
            if warm:
                strength = min(135, max(20, red + green - blue - 225))
                light_pixels[x, y] = (255, 176, 60, strength)
            elif crystal:
                strength = min(112, max(18, blue - red + 24))
                light_pixels[x, y] = (100, 155, 255, strength)

    halo = cores.filter(ImageFilter.GaussianBlur(radius=0.85))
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
    light_preview.putalpha(light_preview.getchannel("A").point(lambda value: value // 3))
    background.alpha_composite(light_preview, ROOM_POSITION)
    background.convert("RGB").save(PREVIEW_OUTPUT, optimize=True)


def main() -> None:
    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)
    extracted = _extract_checkerboard()
    body = _fit_source(extracted)
    foreground = _foreground_from(body)
    light = _local_light_from(body)

    body.save(BODY_OUTPUT, optimize=True)
    foreground.save(FOREGROUND_OUTPUT, optimize=True)
    light.save(LIGHT_OUTPUT, optimize=True)
    _save_preview(body, foreground, light)

    print(f"saved {EXTRACTED_SOURCE.relative_to(PROJECT_ROOT)}")
    for path in (BODY_OUTPUT, FOREGROUND_OUTPUT, LIGHT_OUTPUT):
        print(f"saved {path.relative_to(PROJECT_ROOT)} {CANVAS_SIZE}")
    print(f"saved {PREVIEW_OUTPUT.relative_to(PROJECT_ROOT)}")


if __name__ == "__main__":
    main()
