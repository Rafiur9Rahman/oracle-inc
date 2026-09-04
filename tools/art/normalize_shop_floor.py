"""Normalize the continuous Oracle shop floorboards and entrance runner."""

from __future__ import annotations

from pathlib import Path

from PIL import Image, ImageEnhance


PROJECT_ROOT = Path(__file__).resolve().parents[2]
FLOOR_SOURCE = PROJECT_ROOT / "art/source/shop/floorboards_concept_v01.png"
RUNNER_SOURCE = PROJECT_ROOT / "art/source/shop/floor_runner_concept_v01.png"
OUTPUT_DIR = PROJECT_ROOT / "art/tiles/shop"
FLOOR_OUTPUT = OUTPUT_DIR / "floor_01_floorboards.png"
RUNNER_OUTPUT = OUTPUT_DIR / "floor_01_runner.png"
PREVIEW_OUTPUT = PROJECT_ROOT / "art/source/shop/floor_01_native_preview.png"
BACKGROUND = PROJECT_ROOT / "art/maps/oracle_shop_background.png"

CANVAS_SIZE = (320, 144)  # room interior x=16..336, y=64..208
ROOM_POSITION = (16, 64)
RUNNER_SIZE = (56, 112)
RUNNER_POSITION = (132, 32)


def _quantized(image: Image.Image, colours: int, alpha: Image.Image) -> Image.Image:
    image = image.quantize(
        colors=colours,
        method=Image.Quantize.FASTOCTREE,
        dither=Image.Dither.NONE,
    ).convert("RGBA")
    image.putalpha(alpha)
    return image


def _floorboards() -> Image.Image:
    floor = Image.open(FLOOR_SOURCE).convert("RGBA")
    floor = floor.resize(CANVAS_SIZE, Image.Resampling.LANCZOS)
    floor = ImageEnhance.Color(floor).enhance(1.04)
    floor = ImageEnhance.Contrast(floor).enhance(1.03)
    floor = ImageEnhance.Sharpness(floor).enhance(1.18)
    return _quantized(floor, 112, Image.new("L", CANVAS_SIZE, 255))


def _runner() -> Image.Image:
    source = Image.open(RUNNER_SOURCE).convert("RGBA")
    bounds = source.getchannel("A").getbbox()
    if bounds is None:
        raise ValueError("floor runner source has no visible pixels")
    runner = source.crop(bounds).resize(RUNNER_SIZE, Image.Resampling.LANCZOS)
    runner = ImageEnhance.Color(runner).enhance(1.03)
    runner = ImageEnhance.Contrast(runner).enhance(1.03)
    runner = ImageEnhance.Sharpness(runner).enhance(1.20)
    alpha = runner.getchannel("A").point(lambda value: 255 if value >= 88 else 0)
    runner = _quantized(runner, 112, alpha)
    canvas = Image.new("RGBA", CANVAS_SIZE, (0, 0, 0, 0))
    canvas.alpha_composite(runner, RUNNER_POSITION)
    return canvas


def _composite_chunk(room: Image.Image, position: tuple[int, int], names: list[str]) -> None:
    for name in names:
        path = PROJECT_ROOT / "art/props/shop" / name
        if not path.exists():
            continue
        layer = Image.open(path).convert("RGBA")
        if "light" in name:
            layer.putalpha(layer.getchannel("A").point(lambda value: value // 3))
        room.alpha_composite(layer, position)


def _save_preview(floor: Image.Image, runner: Image.Image) -> None:
    room = Image.open(BACKGROUND).convert("RGBA")
    room.alpha_composite(floor, ROOM_POSITION)
    room.alpha_composite(runner, ROOM_POSITION)
    _composite_chunk(room, (16, 0), [
        "cupboard_01_body.png", "cupboard_01_foreground.png", "cupboard_01_light.png",
    ])
    _composite_chunk(room, (80, -32), [
        "window_bays_01_rear_wall.png", "window_bays_01_window_body.png",
        "window_bays_01_curtain_foreground.png", "window_bays_01_rain_light.png",
    ])
    _composite_chunk(room, (208, 0), [
        "notice_door_storage_01_doorway_shadow.png", "notice_door_storage_01_body.png",
        "notice_door_storage_01_foreground.png", "notice_door_storage_01_light.png",
    ])
    _composite_chunk(room, (112, 48), [
        "consultation_desk_01_body.png", "consultation_desk_01_foreground.png",
        "consultation_desk_01_light.png",
    ])
    _composite_chunk(room, (16, 80), [
        "waiting_nook_01_ground.png", "waiting_nook_01_body.png",
        "waiting_nook_01_foreground.png", "waiting_nook_01_light.png",
    ])
    _composite_chunk(room, (288, 64), [
        "right_storage_01_ground.png", "right_storage_01_body.png",
        "right_storage_01_foreground.png", "right_storage_01_light.png",
    ])
    room.convert("RGB").save(PREVIEW_OUTPUT, optimize=True)


def main() -> None:
    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)
    floor = _floorboards()
    runner = _runner()
    floor.save(FLOOR_OUTPUT, optimize=True)
    runner.save(RUNNER_OUTPUT, optimize=True)
    _save_preview(floor, runner)
    print(f"saved {FLOOR_OUTPUT.relative_to(PROJECT_ROOT)} {CANVAS_SIZE}")
    print(f"saved {RUNNER_OUTPUT.relative_to(PROJECT_ROOT)} {CANVAS_SIZE}")
    print(f"saved {PREVIEW_OUTPUT.relative_to(PROJECT_ROOT)}")


if __name__ == "__main__":
    main()
