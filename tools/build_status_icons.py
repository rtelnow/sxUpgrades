from pathlib import Path
import sys

from PIL import Image, ImageDraw


ICON_SIZE = 64
LEFT_CROP = (94, 376, 574, 856)
RIGHT_CROP = (684, 376, 1164, 856)
RED = (227, 75, 75)
GREEN = (103, 184, 63)
GOLD = (230, 184, 62)


def normalize_color(image, color):
    image = image.convert("RGBA")
    pixels = image.load()
    for y in range(image.height):
        for x in range(image.width):
            red, green, blue, alpha = pixels[x, y]
            if alpha:
                pixels[x, y] = color + (alpha,)
    return image


def crop_icon(source, bounds, color):
    icon = source.crop(bounds)
    icon = icon.resize((ICON_SIZE, ICON_SIZE), Image.Resampling.LANCZOS)
    return normalize_color(icon, color)


def save_tga(image, path):
    image.save(path, format="TGA", compression=None)


def main():
    if len(sys.argv) != 3:
        raise SystemExit("usage: build_status_icons.py SOURCE OUTPUT_DIRECTORY")

    source_path = Path(sys.argv[1])
    output_directory = Path(sys.argv[2])
    output_directory.mkdir(parents=True, exist_ok=True)
    source = Image.open(source_path).convert("RGBA")

    missing = crop_icon(source, LEFT_CROP, RED)
    owned = crop_icon(source, RIGHT_CROP, GREEN)
    unknown = crop_icon(source, LEFT_CROP, GOLD)

    draw = ImageDraw.Draw(unknown)
    draw.arc((21, 13, 43, 35), 200, 500, fill=GOLD + (255,), width=4)
    draw.line((32, 35, 32, 44), fill=GOLD + (255,), width=4)
    draw.ellipse((29, 49, 35, 55), fill=GOLD + (255,))

    save_tga(missing, output_directory / "StatusMissing.tga")
    save_tga(owned, output_directory / "StatusOwned.tga")
    save_tga(unknown, output_directory / "StatusUnknown.tga")


if __name__ == "__main__":
    main()
