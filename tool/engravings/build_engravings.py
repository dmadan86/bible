"""Makes the pictures of the book pages from Gustave Doré's engravings.

    pip install pillow
    python tool/engravings/build_engravings.py

Originals are downloaded to build/engravings once, and checked. The pictures
are grey; the app gives them their colour.
"""

import hashlib
import time
import urllib.request
from pathlib import Path

from PIL import Image, ImageOps

ROOT = Path(__file__).resolve().parents[2]
COMMONS = 'https://upload.wikimedia.org/wikipedia/commons'

# The page is at most 390 wide on a phone, and phones have up to 3 pixels to 1.
SCENE = (960, 600)
HEADER = (960, 900)

# Name, address, checksum, size, which part of the height is kept, from 0 to 1,
# how much of the width is, and how dark it stays: less than 1 is lighter.
ENGRAVINGS = [
    (
        'exodus',
        f'{COMMONS}/0/06/039.Moses_Comes_Down_from_Mount_Sinai.jpg',
        '61eae2adda364978d155ce40bcf90fe483f7c73613324d1732a7498b66131708',
        HEADER,
        0.1,
        1.0,
        1.0,
    ),
    (
        'exodus-river',
        f'{COMMONS}/7/79/030.The_Child_Moses_on_the_Nile.jpg',
        '84095d358a6571f3b0dbbb8305f447c84ace80f7efbe2ce7c52783fc19873731',
        SCENE,
        0.95,
        0.72,
        0.6,
    ),
    (
        'exodus-pharaoh',
        f'{COMMONS}/8/8c/032.Moses_and_Aaron_Appear_before_Pharaoh.jpg',
        '785c52af0c26cb0ec48552448ca03a30422232657920ec47bb496092603b290f',
        SCENE,
        0.8,
        1.0,
        1.0,
    ),
    (
        'exodus-sea',
        f'{COMMONS}/4/45/037.The_Egyptians_Drown_in_the_Sea.jpg',
        'f91a28d2b7595734a96e19725bbf1ac4aff21c613fa83ff06743d9ea040e7089',
        SCENE,
        0.4,
        1.0,
        0.9,
    ),
    (
        'exodus-sinai',
        f'{COMMONS}/8/88/038.The_Giving_of_the_Law_on_Mount_Sinai.jpg',
        'd679332e58a8b6a7e7234dd33e728f514a21168bc4e07412bbbb3ae0c6487ea6',
        SCENE,
        0.1,
        1.0,
        0.8,
    ),
    (
        'exodus-tablets',
        f'{COMMONS}/5/54/041A.Moses_Breaks_the_Tables_of_the_Law.jpg',
        '8538a21bc1cb8cd3befb53fc921a774b5cca50703f354652393991e3c0526f3f',
        SCENE,
        0.06,
        1.0,
        1.0,
    ),
]


def original(name, url, sha256):
    path = ROOT / 'build/engravings' / f'{name}.jpg'
    if not path.exists():
        path.parent.mkdir(parents=True, exist_ok=True)
        request = urllib.request.Request(url, headers={'User-Agent': 'engravings/1.0'})
        with urllib.request.urlopen(request, timeout=60) as response:
            path.write_bytes(response.read())
        # Wikimedia turns away anyone who asks too quickly.
        time.sleep(3)
    if hashlib.sha256(path.read_bytes()).hexdigest() != sha256:
        raise SystemExit(f'{path} is not the expected file')
    return path


def main():
    out = ROOT / 'assets/engravings'
    out.mkdir(parents=True, exist_ok=True)
    for name, url, sha256, size, down, width, dark in ENGRAVINGS:
        with Image.open(original(name, url, sha256)) as engraving:
            grey = engraving.convert('L')
            # Scans have pale edges, which would show as a line.
            edge = grey.width // 60
            grey = ImageOps.crop(grey, edge)
            side = round(grey.width * (1 - width) / 2)
            grey = grey.crop((side, 0, grey.width - side, grey.height))
            picture = ImageOps.fit(
                grey, size, Image.Resampling.LANCZOS, centering=(0.5, down)
            )
            # Scans differ in how dark they are.
            picture = ImageOps.autocontrast(picture, cutoff=(1, 1))
            picture = picture.point([round(255 * (i / 255) ** dark) for i in range(256)])
            picture.save(out / f'{name}.jpg', quality=72, optimize=True, progressive=True)


if __name__ == '__main__':
    main()
