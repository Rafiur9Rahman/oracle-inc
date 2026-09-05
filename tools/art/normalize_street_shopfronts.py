"""Extract, normalize and layer Market Street shopfront chunk 01."""

from __future__ import annotations

from collections import deque
from pathlib import Path

from PIL import Image, ImageEnhance, ImageFilter


PROJECT_ROOT = Path(__file__).resolve().parents[2]
SOURCE = PROJECT_ROOT / "art/source/street/street_shopfronts_concept_v01.png"
EXTRACTED_SOURCE = PROJECT_ROOT / "art/source/street/street_shopfronts_extracted_v01.png"
OUTPUT_DIR = PROJECT_ROOT / "art/props/street"
REAR_OUTPUT = OUTPUT_DIR / "street_shopfronts_01_rear_wall.png"
BODY_OUTPUT = OUTPUT_DIR / "street_shopfronts_01_facade_body.png"
FOREGROUND_OUTPUT = OUTPUT_DIR / "street_shopfronts_01_awning_foreground.png"
LIGHT_OUTPUT = OUTPUT_DIR / "street_shopfronts_01_local_light.png"
PREVIEW_OUTPUT = PROJECT_ROOT / "art/source/street/street_shopfronts_01_native_preview.png"
BACKGROUND = PROJECT_ROOT / "art/maps/lantern_market_background.png"

CANVAS_SIZE = (480, 112)  # thirty by seven 16px cells
ROOM_POSITION = (0, 0)
PALETTE_COLOURS = 224
ROOF_END_Y = 42
ORACLE_AWNING_RECT = (72, 43, 294, 69)
LEFT_AWNING_RECT = (19, 44, 76, 67)
BAKERY_AWNING_RECT = (326, 47, 451, 73)


def _is_connected_backdrop(red: int, green: int, blue: int) -> bool:
    """Recognize only the pale generated checker connected to an image edge."""
    return min(red, green, blue) >= 150 and max(red, green, blue) - min(red, green, blue) <= 30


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
    bounds = extracted.getchannel("A").getbbox()
    if bounds is None:
        raise ValueError("background extraction removed the complete shopfront source")
    fitted = extracted.crop(bounds).resize(CANVAS_SIZE, Image.Resampling.LANCZOS)
    fitted = ImageEnhance.Color(fitted).enhance(1.06)
    fitted = ImageEnhance.Contrast(fitted).enhance(1.04)
    fitted = ImageEnhance.Sharpness(fitted).enhance(1.24)
    alpha = fitted.getchannel("A").point(lambda value: 255 if value >= 96 else 0)
    fitted = fitted.quantize(
        colors=PALETTE_COLOURS,
        method=Image.Quantize.FASTOCTREE,
        dither=Image.Dither.NONE,
    ).convert("RGBA")
    fitted.putalpha(alpha)
    return fitted


def _inside(rect: tuple[int, int, int, int], x: int, y: int) -> bool:
    left, top, right, bottom = rect
    return left <= x < right and top <= y < bottom


def _split_layers(composite: Image.Image) -> tuple[Image.Image, Image.Image, Image.Image]:
    rear = Image.new("RGBA", CANVAS_SIZE, (0, 0, 0, 0))
    body = Image.new("RGBA", CANVAS_SIZE, (0, 0, 0, 0))
    foreground = Image.new("RGBA", CANVAS_SIZE, (0, 0, 0, 0))
    source_pixels = composite.load()
    rear_pixels = rear.load()
    body_pixels = body.load()
    foreground_pixels = foreground.load()

    for y in range(CANVAS_SIZE[1]):
        for x in range(CANVAS_SIZE[0]):
            pixel = source_pixels[x, y]
            if pixel[3] == 0:
                continue
            awning = (
                _inside(LEFT_AWNING_RECT, x, y)
                or _inside(ORACLE_AWNING_RECT, x, y)
                or _inside(BAKERY_AWNING_RECT, x, y)
            )
            if awning:
                foreground_pixels[x, y] = pixel
            elif y < ROOF_END_Y:
                rear_pixels[x, y] = pixel
            else:
                body_pixels[x, y] = pixel

    return rear, body, foreground


def _local_light_from(composite: Image.Image) -> Image.Image:
    cores = Image.new("RGBA", CANVAS_SIZE, (0, 0, 0, 0))
    source_pixels = composite.load()
    light_pixels = cores.load()
    for y in range(CANVAS_SIZE[1]):
        for x in range(CANVAS_SIZE[0]):
            red, green, blue, alpha = source_pixels[x, y]
            if alpha == 0:
                continue
            warm = red >= 165 and green >= 72 and blue <= 112 and red > green * 1.12
            if warm:
                strength = min(126, max(16, red + green - blue - 205))
                light_pixels[x, y] = (255, 163, 52, strength)
    halo = cores.filter(ImageFilter.GaussianBlur(radius=1.05))
    return Image.alpha_composite(halo, cores)


def _save_preview(
    rear: Image.Image,
    body: Image.Image,
    foreground: Image.Image,
    light: Image.Image,
) -> None:
    room = Image.open(BACKGROUND).convert("RGBA")
    room.alpha_composite(rear, ROOM_POSITION)
    room.alpha_composite(body, ROOM_POSITION)
    room.alpha_composite(foreground, ROOM_POSITION)
    light_preview = light.copy()
    light_preview.putalpha(light_preview.getchannel("A").point(lambda value: value // 3))
    room.alpha_composite(light_preview, ROOM_POSITION)
    room.convert("RGB").save(PREVIEW_OUTPUT, optimize=True)


def main() -> None:
    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)
    extracted = _extract_checkerboard()
    composite = _fit_source(extracted)
    rear, body, foreground = _split_layers(composite)
    light = _local_light_from(composite)

    rear.save(REAR_OUTPUT, optimize=True)
    body.save(BODY_OUTPUT, optimize=True)
    foreground.save(FOREGROUND_OUTPUT, optimize=True)
    light.save(LIGHT_OUTPUT, optimize=True)
    _save_preview(rear, body, foreground, light)

    print(f"saved {EXTRACTED_SOURCE.relative_to(PROJECT_ROOT)}")
    for path in (REAR_OUTPUT, BODY_OUTPUT, FOREGROUND_OUTPUT, LIGHT_OUTPUT):
        print(f"saved {path.relative_to(PROJECT_ROOT)} {CANVAS_SIZE}")
    print(f"saved {PREVIEW_OUTPUT.relative_to(PROJECT_ROOT)}")


if __name__ == "__main__":
    main()
