"""Extract, normalize and split Oracle shop wall chunk 03 for Godot."""

from __future__ import annotations

import colorsys
from collections import deque
from pathlib import Path

from PIL import Image, ImageEnhance, ImageFilter


PROJECT_ROOT = Path(__file__).resolve().parents[2]
SOURCE = PROJECT_ROOT / "art/source/shop/notice_door_storage_concept_v02.png"
EXTRACTED_SOURCE = PROJECT_ROOT / "art/source/shop/notice_door_storage_extracted_v01.png"
OUTPUT_DIR = PROJECT_ROOT / "art/props/shop"
BODY_OUTPUT = OUTPUT_DIR / "notice_door_storage_01_body.png"
SHADOW_OUTPUT = OUTPUT_DIR / "notice_door_storage_01_doorway_shadow.png"
FOREGROUND_OUTPUT = OUTPUT_DIR / "notice_door_storage_01_foreground.png"
LIGHT_OUTPUT = OUTPUT_DIR / "notice_door_storage_01_light.png"
PREVIEW_OUTPUT = PROJECT_ROOT / "art/source/shop/notice_door_storage_01_native_preview.png"
BACKGROUND = PROJECT_ROOT / "art/maps/oracle_shop_background.png"

CANVAS_SIZE = (128, 96)  # eight tiles wide by six tiles tall
VISIBLE_WIDTH = 118
ROOM_POSITION = (208, 0)
PALETTE_COLOURS = 128


def _is_connected_backdrop(red: int, green: int, blue: int) -> bool:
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
    fitted = ImageEnhance.Color(fitted).enhance(1.10)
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
        raise ValueError("normalized wall module became fully transparent")
    fitted = fitted.crop(fitted_bounds)

    canvas = Image.new("RGBA", CANVAS_SIZE, (0, 0, 0, 0))
    canvas.alpha_composite(fitted, (0, CANVAS_SIZE[1] - fitted.height))
    return canvas


def _split_depth_layers(
    composite: Image.Image,
) -> tuple[Image.Image, Image.Image, Image.Image]:
    body = Image.new("RGBA", CANVAS_SIZE, (0, 0, 0, 0))
    shadow = Image.new("RGBA", CANVAS_SIZE, (0, 0, 0, 0))
    foreground = Image.new("RGBA", CANVAS_SIZE, (0, 0, 0, 0))
    source_pixels = composite.load()
    body_pixels = body.load()
    shadow_pixels = shadow.load()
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
            is_violet_foreground = saturation >= 0.25 and 0.69 <= hue <= 0.90
            is_doorway_shadow = 54 <= x <= 94 and 20 <= y <= 91 and value <= 0.27
            pixel = (red, green, blue, alpha)
            if is_violet_foreground:
                foreground_pixels[x, y] = pixel
            elif is_doorway_shadow:
                shadow_pixels[x, y] = pixel
            else:
                body_pixels[x, y] = pixel

    return body, shadow, foreground


def _local_light_from(composite: Image.Image) -> Image.Image:
    cores = Image.new("RGBA", CANVAS_SIZE, (0, 0, 0, 0))
    source_pixels = composite.load()
    light_pixels = cores.load()

    for y in range(CANVAS_SIZE[1]):
        for x in range(CANVAS_SIZE[0]):
            red, green, blue, alpha = source_pixels[x, y]
            if alpha == 0:
                continue
            warm_highlight = red >= 175 and green >= 90 and blue <= 135 and red > green
            if warm_highlight:
                strength = min(145, max(26, red + green - blue - 220))
                light_pixels[x, y] = (255, 178, 66, strength)

    halo = cores.filter(ImageFilter.GaussianBlur(radius=0.9))
    return Image.alpha_composite(halo, cores)


def _save_preview(
    body: Image.Image,
    shadow: Image.Image,
    foreground: Image.Image,
    light: Image.Image,
) -> None:
    background = Image.open(BACKGROUND).convert("RGBA")
    for layer in (shadow, body, foreground):
        background.alpha_composite(layer, ROOM_POSITION)
    light_preview = light.copy()
    light_preview.putalpha(light_preview.getchannel("A").point(lambda value: value // 2))
    background.alpha_composite(light_preview, ROOM_POSITION)
    background.convert("RGB").save(PREVIEW_OUTPUT, optimize=True)


def main() -> None:
    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)
    extracted = _extract_checkerboard()
    composite = _fit_source(extracted)
    body, shadow, foreground = _split_depth_layers(composite)
    light = _local_light_from(composite)

    body.save(BODY_OUTPUT, optimize=True)
    shadow.save(SHADOW_OUTPUT, optimize=True)
    foreground.save(FOREGROUND_OUTPUT, optimize=True)
    light.save(LIGHT_OUTPUT, optimize=True)
    _save_preview(body, shadow, foreground, light)

    print(f"saved {EXTRACTED_SOURCE.relative_to(PROJECT_ROOT)}")
    for path in (BODY_OUTPUT, SHADOW_OUTPUT, FOREGROUND_OUTPUT, LIGHT_OUTPUT):
        print(f"saved {path.relative_to(PROJECT_ROOT)} {CANVAS_SIZE}")
    print(f"saved {PREVIEW_OUTPUT.relative_to(PROJECT_ROOT)}")


if __name__ == "__main__":
    main()
