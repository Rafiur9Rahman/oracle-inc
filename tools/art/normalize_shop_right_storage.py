"""Extract, normalize and layer Oracle shop right-storage chunk 06."""

from __future__ import annotations

from collections import deque
from pathlib import Path

from PIL import Image, ImageDraw, ImageEnhance, ImageFilter


PROJECT_ROOT = Path(__file__).resolve().parents[2]
SOURCE = PROJECT_ROOT / "art/source/shop/right_storage_concept_v02.png"
EXTRACTED_SOURCE = PROJECT_ROOT / "art/source/shop/right_storage_extracted_v01.png"
OUTPUT_DIR = PROJECT_ROOT / "art/props/shop"
GROUND_OUTPUT = OUTPUT_DIR / "right_storage_01_ground.png"
BODY_OUTPUT = OUTPUT_DIR / "right_storage_01_body.png"
FOREGROUND_OUTPUT = OUTPUT_DIR / "right_storage_01_foreground.png"
LIGHT_OUTPUT = OUTPUT_DIR / "right_storage_01_light.png"
PREVIEW_OUTPUT = PROJECT_ROOT / "art/source/shop/right_storage_01_native_preview.png"
BACKGROUND = PROJECT_ROOT / "art/maps/oracle_shop_background.png"

CANVAS_SIZE = (64, 128)  # four by eight tiles
ROOM_POSITION = (288, 64)
VISIBLE_WIDTH = 60
CONTENT_TOP = 4
PALETTE_COLOURS = 144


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
    bounds = extracted.getchannel("A").getbbox()
    if bounds is None:
        raise ValueError("background extraction removed the complete source")
    cropped = extracted.crop(bounds)
    scale = min(VISIBLE_WIDTH / cropped.width, (CANVAS_SIZE[1] - CONTENT_TOP) / cropped.height)
    size = (max(1, round(cropped.width * scale)), max(1, round(cropped.height * scale)))
    fitted = cropped.resize(size, Image.Resampling.LANCZOS)
    fitted = ImageEnhance.Color(fitted).enhance(1.08)
    fitted = ImageEnhance.Contrast(fitted).enhance(1.05)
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
        raise ValueError("normalized right storage became fully transparent")
    fitted = fitted.crop(fitted_bounds)

    canvas = Image.new("RGBA", CANVAS_SIZE, (0, 0, 0, 0))
    x = CANVAS_SIZE[0] - fitted.width
    canvas.alpha_composite(fitted, (x, CONTENT_TOP))
    return canvas


def _ground_shadow() -> Image.Image:
    """Ground the console after chunk 07 clears the obsolete baked props."""
    ground = Image.new("RGBA", CANVAS_SIZE, (0, 0, 0, 0))
    shadow = Image.new("RGBA", CANVAS_SIZE, (0, 0, 0, 0))
    ImageDraw.Draw(shadow).ellipse((2, 87, 61, 110), fill=(12, 7, 22, 105))
    ground = shadow.filter(ImageFilter.GaussianBlur(radius=1.0))
    alpha = ground.getchannel("A")
    ground = ground.quantize(
        colors=96,
        method=Image.Quantize.FASTOCTREE,
        dither=Image.Dither.NONE,
    ).convert("RGBA")
    ground.putalpha(alpha)
    return ground


def _foreground_from(body: Image.Image) -> Image.Image:
    """Keep only the coin-box/front-console lip above an approaching actor."""
    foreground = Image.new("RGBA", CANVAS_SIZE, (0, 0, 0, 0))
    # The first live pass used y=77..96 and covered the Oracle's head/torso.
    # Only the lowest eight-pixel front band belongs above an actor approaching
    # from the south; the open lid and coins remain behind them.
    foreground.alpha_composite(body.crop((0, 88, 30, 96)), (0, 88))
    return foreground


def _local_light_from(body: Image.Image) -> Image.Image:
    cores = Image.new("RGBA", CANVAS_SIZE, (0, 0, 0, 0))
    source_pixels = body.load()
    light_pixels = cores.load()
    for y in range(CANVAS_SIZE[1]):
        for x in range(CANVAS_SIZE[0]):
            red, green, blue, alpha = source_pixels[x, y]
            if alpha == 0:
                continue
            warm = red >= 175 and green >= 90 and blue <= 135 and red > green
            if warm:
                strength = min(120, max(16, red + green - blue - 235))
                light_pixels[x, y] = (255, 174, 58, strength)
    halo = cores.filter(ImageFilter.GaussianBlur(radius=0.8))
    return Image.alpha_composite(halo, cores)


def _save_preview(
    ground: Image.Image,
    body: Image.Image,
    foreground: Image.Image,
    light: Image.Image,
) -> None:
    background = Image.open(BACKGROUND).convert("RGBA")
    background.alpha_composite(ground, ROOM_POSITION)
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
    ground = _ground_shadow()
    foreground = _foreground_from(body)
    light = _local_light_from(body)

    ground.save(GROUND_OUTPUT, optimize=True)
    body.save(BODY_OUTPUT, optimize=True)
    foreground.save(FOREGROUND_OUTPUT, optimize=True)
    light.save(LIGHT_OUTPUT, optimize=True)
    _save_preview(ground, body, foreground, light)

    print(f"saved {EXTRACTED_SOURCE.relative_to(PROJECT_ROOT)}")
    for path in (GROUND_OUTPUT, BODY_OUTPUT, FOREGROUND_OUTPUT, LIGHT_OUTPUT):
        print(f"saved {path.relative_to(PROJECT_ROOT)} {CANVAS_SIZE}")
    print(f"saved {PREVIEW_OUTPUT.relative_to(PROJECT_ROOT)}")


if __name__ == "__main__":
    main()
