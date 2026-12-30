#!/usr/bin/env python3
"""Generate the snow particle textures used by Terminus Console.

Ten 256px textures: white, ice blue, sakura pink, gold and dark, each with a
crisp and a softly blurred variant.  The colour choices follow SnowHelper's
feature set, but the drawings, shadows, glow and tints are original to this
project; no third-party snowflake asset is used.

Run from the console/ directory:
    python3 tools/gen_snow.py [--output app/plugins]

Requires Pillow.  The drawings, shadows, glow and dark variants are original
to this project; no third-party snowflake asset is used.
"""
import argparse
import math
from pathlib import Path

try:
    from PIL import Image, ImageChops, ImageDraw, ImageFilter
except ImportError as error:
    raise SystemExit("Pillow is required: python3 -m pip install Pillow") from error

SIZE = 512
OUTPUT_SIZE = 256


def make_mask():
    mask = Image.new("L", (SIZE, SIZE), 0)
    draw = ImageDraw.Draw(mask)
    center = SIZE / 2
    outer = 200

    def circle(xy, radius):
        x, y = xy
        draw.ellipse((x - radius, y - radius, x + radius, y + radius), fill=255)

    def arm(angle, length, width, branches):
        dx, dy = math.cos(angle), math.sin(angle)
        ex, ey = center + dx * length, center + dy * length
        draw.line((center, center, ex, ey), fill=255, width=width)
        circle((ex, ey), width / 2)
        circle((center, center), width / 2)
        for fraction, branch_length, branch_width in branches:
            bx, by = center + dx * length * fraction, center + dy * length * fraction
            for sign in (-1, 1):
                branch_angle = angle + sign * math.pi / 3
                ex2 = bx + math.cos(branch_angle) * branch_length
                ey2 = by + math.sin(branch_angle) * branch_length
                draw.line((bx, by, ex2, ey2), fill=255, width=branch_width)
                circle((ex2, ey2), branch_width / 2)
                circle((bx, by), branch_width / 2)

    for index in range(6):
        arm(index * math.pi / 3, outer, 14, [(0.52, 62, 10), (0.78, 42, 8)])

    points = []
    for index in range(6):
        angle = math.pi / 3 * index + math.pi / 6
        points.append((center + math.cos(angle) * 24, center + math.sin(angle) * 24))
    draw.polygon(points, fill=255)
    return mask


def save_variants(base, prefix, output):
    base.resize((OUTPUT_SIZE, OUTPUT_SIZE), Image.LANCZOS).save(
        output / f"{prefix}.png")
    base.filter(ImageFilter.GaussianBlur(4)).resize(
        (OUTPUT_SIZE, OUTPUT_SIZE), Image.LANCZOS
    ).save(output / f"{prefix}_soft.png")


def make_light(mask, body_rgb=(255, 255, 255)):
    outline = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    outline.putalpha(
        mask.filter(ImageFilter.MaxFilter(7))
        .filter(ImageFilter.GaussianBlur(1.2))
        .point(lambda value: int(value * 0.55)))

    shadow = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    shadow.putalpha(mask.point(lambda value: int(value * 0.92)))
    shadow = shadow.filter(ImageFilter.GaussianBlur(2.6))

    glow = Image.new("RGBA", (SIZE, SIZE), (200, 230, 255, 0))
    glow.putalpha(
        mask.filter(ImageFilter.GaussianBlur(8))
        .point(lambda value: int(value * 0.22)))

    flake = Image.new("RGBA", (SIZE, SIZE), body_rgb + (0,))
    flake.putalpha(mask)

    base = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    base.alpha_composite(outline)
    base.alpha_composite(shadow, (0, 4))
    base.alpha_composite(glow)
    base.alpha_composite(flake)
    return base


def make_dark(mask):
    shadow = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    shadow.putalpha(mask.point(lambda value: int(value * 0.55)))
    shadow = shadow.filter(ImageFilter.GaussianBlur(3))

    glow = Image.new("RGBA", (SIZE, SIZE), (210, 235, 255, 0))
    glow.putalpha(
        mask.filter(ImageFilter.GaussianBlur(8))
        .point(lambda value: int(value * 0.42)))

    dilated = mask.filter(ImageFilter.MaxFilter(9))
    rim = ImageChops.subtract(dilated, mask)
    rim = rim.point(lambda value: int(value * 0.55))
    rim = rim.filter(ImageFilter.GaussianBlur(1.0))
    rim_image = Image.new("RGBA", (SIZE, SIZE), (235, 245, 255, 0))
    rim_image.putalpha(rim)

    body = Image.new("RGBA", (SIZE, SIZE), (58, 58, 62, 0))
    body.putalpha(mask)

    base = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    base.alpha_composite(shadow, (0, 4))
    base.alpha_composite(glow)
    base.alpha_composite(rim_image)
    base.alpha_composite(body)
    return base


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--output", default=None,
                        help="output directory (default: app/plugins)")
    args = parser.parse_args()

    root = Path(__file__).resolve().parent.parent
    output = Path(args.output) if args.output else root / "app" / "plugins"
    output = output.expanduser().resolve()
    output.mkdir(parents=True, exist_ok=True)

    mask = make_mask()
    colors = [
        ("snowflake", None),
        ("snowflake_blue", (158, 217, 255)),
        ("snowflake_pink", (255, 184, 219)),
        ("snowflake_gold", (255, 214, 115)),
    ]
    for name, rgb in colors:
        image = make_light(mask) if rgb is None else make_light(mask, rgb)
        save_variants(image, name, output)
    save_variants(make_dark(mask), "snowflake_dark", output)
    print(f"wrote snow textures to {output}")


if __name__ == "__main__":
    main()
