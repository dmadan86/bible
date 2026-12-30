"""Draws the app icon and the start screens of every platform.

    pip install pillow
    python tool/icon/build_icon.py

A book whose pages are waves, under a light. The shapes are written once, here,
in a square of 1024. The pictures for the stores go in build/store.
"""

import json
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
SIZE = 1024
SMOOTH = 4

SUN = (512, 322, 92, '#FFE2A6')
STROKE = 46
# From left to right, over the fold in the middle.
WAVE = [(186, 508), (300, 462), (430, 470), (512, 556), (594, 470), (724, 462), (838, 508)]
WAVES = [(0, '#F2B544'), (98, '#C48F32'), (196, '#8A6422')]

GLOW = [(0.0, (0x4A, 0x36, 0x10)), (0.55, (0x17, 0x11, 0x05)), (1.0, (0, 0, 0))]
GLOW_AT = (0.5, 0.36)
GLOW_RADIUS = 0.62


def curve(points):
    out = []
    for i in range(0, len(points) - 1, 3):
        a, b, c, d = points[i : i + 4]
        for step in range(97):
            t = step / 96
            u = 1 - t
            out.append(
                tuple(
                    u**3 * a[k] + 3 * u * u * t * b[k] + 3 * u * t * t * c[k] + t**3 * d[k]
                    for k in (0, 1)
                )
            )
    return out


def mark(size, scale=1.0):
    """The shapes alone, on nothing."""
    big = size * SMOOTH
    image = Image.new('RGBA', (big, big))
    draw = ImageDraw.Draw(image)

    def at(x, y):
        return tuple((big / 2) + (v - SIZE / 2) * scale * big / SIZE for v in (x, y))

    def dot(x, y, radius, color):
        cx, cy = at(x, y)
        r = radius * scale * big / SIZE
        draw.ellipse((cx - r, cy - r, cx + r, cy + r), fill=color)

    for down, color in WAVES:
        for x, y in curve(WAVE):
            dot(x, y + down, STROKE / 2, color)
    dot(*SUN)
    return image.resize((size, size), Image.LANCZOS)


def ground(width, height=None):
    """Black, with a glow behind the light."""
    height = height or width
    small = Image.new('RGB', (256, max(1, round(256 * height / width))))
    for y in range(small.height):
        for x in range(small.width):
            dx = (x + 0.5) / small.width - GLOW_AT[0]
            dy = ((y + 0.5) / small.height - GLOW_AT[1]) * height / width
            far = min(1.0, (dx * dx + dy * dy) ** 0.5 / GLOW_RADIUS)
            for (start, a), (end, b) in zip(GLOW, GLOW[1:]):
                if far <= end:
                    part = (far - start) / (end - start)
                    small.putpixel((x, y), tuple(round(p + (q - p) * part) for p, q in zip(a, b)))
                    break
    return small.resize((width, height), Image.BICUBIC)


def icon(size, corner=0.0, margin=0.0):
    """Without [corner] the picture is a full square with nothing see-through."""
    inner = round(size * (1 - 2 * margin))
    square = ground(inner)
    square.paste(mark(inner), (0, 0), mark(inner))
    if not corner:
        return square
    mask = Image.new('L', (inner * SMOOTH,) * 2)
    ImageDraw.Draw(mask).rounded_rectangle(
        (0, 0, inner * SMOOTH - 1, inner * SMOOTH - 1), radius=corner * inner * SMOOTH, fill=255
    )
    out = Image.new('RGBA', (size, size))
    edge = (size - inner) // 2
    out.paste(square, (edge, edge), mask.resize((inner, inner), Image.LANCZOS))
    return out


def save(image, path):
    path.parent.mkdir(parents=True, exist_ok=True)
    image.save(path, optimize=True)


def vector(name, colored):
    # Android shows the middle 72 of 108 and may cut that to a circle.
    path = 'M%s,%s C%s,%s %s,%s %s,%s C%s,%s %s,%s %s,%s'
    shapes = []
    for down, color in WAVES:
        line = path % tuple(v for x, y in WAVE for v in (x, y + down))
        shapes.append(
            f'        <path\n            android:pathData="{line}"\n'
            f'            android:strokeColor="{color if colored else "#FFFFFF"}"\n'
            f'            android:strokeWidth="{STROKE}"\n'
            '            android:strokeLineCap="round"\n'
            '            android:strokeLineJoin="round"/>'
        )
    x, y, r, color = SUN
    shapes.append(
        f'        <path\n            android:pathData="M{x - r},{y} a{r},{r} 0 1,1 {2 * r},0 a{r},{r} 0 1,1 {-2 * r},0Z"\n'
        f'            android:fillColor="{color if colored else "#FFFFFF"}"/>'
    )
    scale = 72 / SIZE
    text = (
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<!-- Made by tool/icon/build_icon.py. -->\n'
        '<vector xmlns:android="http://schemas.android.com/apk/res/android"\n'
        '    android:width="108dp"\n    android:height="108dp"\n'
        '    android:viewportWidth="108"\n    android:viewportHeight="108">\n'
        f'    <group\n        android:scaleX="{scale}"\n        android:scaleY="{scale}"\n'
        '        android:translateX="18"\n        android:translateY="18">\n'
        + '\n'.join(shapes)
        + '\n    </group>\n</vector>\n'
    )
    (ROOT / f'android/app/src/main/res/drawable/{name}.xml').write_text(
        text, encoding='utf-8', newline='\n'
    )


def android():
    res = ROOT / 'android/app/src/main/res'
    for folder, size in (('m', 48), ('h', 72), ('xh', 96), ('xxh', 144), ('xxxh', 192)):
        save(icon(size, 0.22, 0.04), res / f'mipmap-{folder}dpi/ic_launcher.png')
    vector('ic_launcher_foreground', True)
    vector('ic_launcher_monochrome', False)


def apple(folder):
    path = ROOT / folder
    for entry in json.loads((path / 'Contents.json').read_text())['images']:
        size = round(float(entry['size'].split('x')[0]) * int(entry['scale'][0]))
        # iOS cuts the corners by itself. macOS does not.
        picture = icon(size) if folder.startswith('ios') else icon(size, 0.225, 0.098)
        save(picture, path / entry['filename'])


def store():
    out = ROOT / 'build/store'
    save(icon(512), out / 'play-icon-512.png')
    banner = ground(1024, 500)
    picture = mark(420)
    banner.paste(picture, (60, 40), picture)
    font = ImageFont.truetype(str(ROOT / 'assets/fonts/literata/Literata.ttf'), 76)
    ImageDraw.Draw(banner).text((500, 262), 'Bible Waves', font=font, fill='#F5F1E8', anchor='lm')
    save(banner, out / 'play-banner-1024x500.png')


def main():
    android()
    apple('ios/Runner/Assets.xcassets/AppIcon.appiconset')
    apple('macos/Runner/Assets.xcassets/AppIcon.appiconset')
    launch = ROOT / 'ios/Runner/Assets.xcassets/LaunchImage.imageset'
    for scale, name in ((1, ''), (2, '@2x'), (3, '@3x')):
        save(mark(200 * scale), launch / f'LaunchImage{name}.png')
    icon(256, 0.22, 0.04).save(
        ROOT / 'windows/runner/resources/app_icon.ico',
        sizes=[(s, s) for s in (16, 24, 32, 48, 64, 128, 256)],
    )
    store()


if __name__ == '__main__':
    main()
