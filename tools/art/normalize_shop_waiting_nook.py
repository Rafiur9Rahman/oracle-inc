"""Extract, normalize and layer Oracle shop waiting nook chunk 05."""

from __future__ import annotations

import colorsys
from collections import deque
from pathlib import Path

from PIL import Image, ImageEnhance, ImageFilter


PROJECT_ROOT = Path(__file__).resolve().parents[2]
SOURCE = PROJECT_ROOT / "art/source/shop/waiting_nook_concept_v01.png"
EXTRACTED_SOURCE = PROJECT_ROOT / "art/source/shop/waiting_nook_extracted_v01.png"
RUG_SOURCE = PROJECT_ROOT / "art/source/shop/waiting_nook_rug_concept_v01.png"
OUTPUT_DIR = PROJECT_ROOT / "art/props/shop"
GROUND_OUTPUT = OUTPUT_DIR / "waiting_nook_01_ground.png"
BODY_OUTPUT = OUTPUT_DIR / "waiting_nook_01_body.png"
FOREGROUND_OUTPUT = OUTPUT_DIR / "waiting_nook_01_foreground.png"
LIGHT_OUTPUT = OUTPUT_DIR / "waiting_nook_01_light.png"
PREVIEW_OUTPUT = PROJECT_ROOT / "art/source/shop/waiting_nook_01_native_preview.png"
BACKGROUND = PROJECT_ROOT / "art/maps/oracle_shop_background.png"

CANVAS_SIZE = (112, 112)  # seven tiles square; lower rows carry the corner plant
RUG_SIZE = (88, 72)
RUG_POSITION = (16, 16)
VISIBLE_WIDTH = 82
CONTENT_TOP = 18
ROOM_POSITION = (16, 80)
PALETTE_COLOURS = 144
GROUND_PALETTE_COLOURS = 144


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
        raise ValueError("normalized waiting nook became fully transparent")
    fitted = fitted.crop(fitted_bounds)

    canvas = Image.new("RGBA", CANVAS_SIZE, (0, 0, 0, 0))
    x = (CANVAS_SIZE[0] - fitted.width) // 2
    canvas.alpha_composite(fitted, (x, CONTENT_TOP))
    return canvas


def _foreground_from(composite: Image.Image) -> Image.Image:
    """Redraw only each chair's front band over its seated occupant."""
    foreground = Image.new("RGBA", CANVAS_SIZE, (0, 0, 0, 0))
    source_pixels = composite.load()
    foreground_pixels = foreground.load()

    for y in range(CANVAS_SIZE[1]):
        for x in range(CANVAS_SIZE[0]):
            red, green, blue, alpha = source_pixels[x, y]
            if alpha == 0:
                continue
            hue, saturation, _value = colorsys.rgb_to_hsv(
                red / 255.0,
                green / 255.0,
                blue / 255.0,
            )
            rug_like = saturation >= 0.22 and 0.61 <= hue <= 0.86
            in_left_chair = 17 <= x <= 48
            in_right_chair = 63 <= x <= 94
            chair_front_band = 31 <= y <= 49 and (in_left_chair or in_right_chair)
            if chair_front_band and not rug_like:
                foreground_pixels[x, y] = (red, green, blue, alpha)

    return foreground


def _rug_ground() -> Image.Image:
    rug = Image.open(RUG_SOURCE).convert("RGBA")
    alpha_bounds = rug.getchannel("A").getbbox()
    if alpha_bounds is None:
        raise ValueError("waiting rug source has no visible pixels")
    rug = rug.crop(alpha_bounds).resize(RUG_SIZE, Image.Resampling.LANCZOS)
    rug = ImageEnhance.Color(rug).enhance(1.05)
    rug = ImageEnhance.Contrast(rug).enhance(1.03)
    alpha = rug.getchannel("A").point(lambda value: 255 if value >= 96 else 0)
    rug = rug.quantize(
        colors=96,
        method=Image.Quantize.FASTOCTREE,
        dither=Image.Dither.NONE,
    ).convert("RGBA")
    rug.putalpha(alpha)
    ground = Image.new("RGBA", CANVAS_SIZE, (0, 0, 0, 0))
    # Chunk 07 now clears the retired whole-room props with one continuous
    # authored floor. This layer owns only the nook rug.
    ground.alpha_composite(rug, RUG_POSITION)
    ground_alpha = ground.getchannel("A")
    ground = ground.quantize(
        colors=GROUND_PALETTE_COLOURS,
        method=Image.Quantize.FASTOCTREE,
        dither=Image.Dither.NONE,
    ).convert("RGBA")
    ground.putalpha(ground_alpha)
    return ground


def _body_from(composite: Image.Image) -> Image.Image:
    """Keep only furniture; the separate full rug clears the retired map art."""
    body = Image.new("RGBA", CANVAS_SIZE, (0, 0, 0, 0))
    source_pixels = composite.load()
    body_pixels = body.load()

    for y in range(CANVAS_SIZE[1]):
        for x in range(CANVAS_SIZE[0]):
            pixel = source_pixels[x, y]
            if pixel[3] == 0:
                continue
            left_chair = 17 <= x <= 48 and 18 <= y <= 55
            right_chair = 63 <= x <= 94 and 18 <= y <= 55
            tea_table = 42 <= x <= 68 and 27 <= y <= 58
            plant = 15 <= x <= 38 and 44 <= y <= 80
            hue, saturation, _value = colorsys.rgb_to_hsv(
                pixel[0] / 255.0,
                pixel[1] / 255.0,
                pixel[2] / 255.0,
            )
            plant_colour = (
                (0.20 <= hue <= 0.48 and saturation >= 0.22)
                or (0.52 <= hue <= 0.75 and saturation >= 0.22 and y >= 55)
                or (x <= 31 and y >= 54)
            )
            if plant and plant_colour:
                shifted_y = y + 24
                if shifted_y < CANVAS_SIZE[1]:
                    body_pixels[x, shifted_y] = pixel
            elif left_chair or right_chair or tea_table:
                body_pixels[x, y] = pixel

    return body


def _local_light_from(composite: Image.Image) -> Image.Image:
    cores = Image.new("RGBA", CANVAS_SIZE, (0, 0, 0, 0))
    source_pixels = composite.load()
    light_pixels = cores.load()

    for y in range(CANVAS_SIZE[1]):
        for x in range(CANVAS_SIZE[0]):
            red, green, blue, alpha = source_pixels[x, y]
            if alpha == 0:
                continue
            warm = red >= 178 and green >= 92 and blue <= 130 and red > green
            if warm:
                strength = min(125, max(18, red + green - blue - 235))
                light_pixels[x, y] = (255, 178, 64, strength)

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
    composite = _fit_source(extracted)
    ground = _rug_ground()
    body = _body_from(composite)
    foreground = _foreground_from(composite)
    light = _local_light_from(composite)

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
