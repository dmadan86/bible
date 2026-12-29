"""Makes the pictures of the book pages from their originals.

    pip install pillow
    python tool/scenes/build_scenes.py

The originals go in build/scenes. They are up to 2720 pixels wide, and are not
kept in this repository.
"""

import hashlib
from pathlib import Path

from PIL import Image, ImageOps

ROOT = Path(__file__).resolve().parents[2]

# The page is at most 390 wide on a phone, and phones have up to 3 pixels to 1.
SCENE = (1200, 600)
HEADER = (1280, 960)
COVER = (496, 704)

# Name, checksum of the original, size, which part of the height is kept, from 0 to 1, and how
# much of the width is.
PICTURES = [
    (
        'genesis',
        '1c2d1797fccb095af4a0bff5555ba87b8523c5ca0a02b4969f4c6e276cec5a58',
        HEADER,
        0.5,
        1.0,
    ),
    (
        'genesis-eden',
        'e3489bea51ab0a8003934d3dc18b1b0e02e8bd55e8f7f36f9cf88647b2181ca9',
        SCENE,
        0.7,
        1.0,
    ),
    (
        'genesis-ark',
        'aff81a2e3bf326f7c3850cce73de36c7a84faf52181fdb7cc8fb4210666b256d',
        SCENE,
        0.3,
        1.0,
    ),
    (
        'genesis-stars',
        'f03b18f40c681c5011fc2b3a5706e84928f539c25c049fa870c89cf5a0d63081',
        SCENE,
        0.6,
        1.0,
    ),
    (
        'genesis-ladder',
        '0334836062b8cabf60be1df5a713f9f7c713e7b216950b88b797f122e3d78cdc',
        SCENE,
        0.4,
        1.0,
    ),
    (
        'genesis-joseph',
        '237602ff3ff302c17e55c160942c621539c2d99f6213cae17cd12969ad422542',
        SCENE,
        0.8,
        1.0,
    ),
    (
        'genesis-cover',
        '1c2d1797fccb095af4a0bff5555ba87b8523c5ca0a02b4969f4c6e276cec5a58',
        COVER,
        0.5,
        1.0,
    ),
    (
        'exodus',
        '995b1e9c58887925ed4f33b74d344d207def7b80c09efaab0f8058ce0c9a0073',
        HEADER,
        0.5,
        1.0,
    ),
    (
        'exodus-river',
        '905846149e929259a5e48b620d238f322c2ff0c884dd5b95e2f57e0abd33127d',
        SCENE,
        1.0,
        0.7,
    ),
    (
        'exodus-pharaoh',
        '73d2fac6504cfaab2a8d71bbd4c0e155427d16f91190444ffb28bc9a0090bff1',
        SCENE,
        0.8,
        1.0,
    ),
    (
        'exodus-sea',
        'aaa8cb2bcb600c50283aa15e181fd19895039c0bd260f69db024aad8c75508b4',
        SCENE,
        0.6,
        1.0,
    ),
    (
        'exodus-sinai',
        '7075768682c0208b15794da20a598dc3b9990efc2cbf0be56b22f43c98b2d8d0',
        SCENE,
        0.5,
        1.0,
    ),
    (
        'exodus-tabernacle',
        '85f9c0abfc8266c44680d02d12d6308e0a630143d83c3c5ebba551aff81c5f97',
        SCENE,
        0.6,
        1.0,
    ),
    (
        'exodus-cover',
        'aaa8cb2bcb600c50283aa15e181fd19895039c0bd260f69db024aad8c75508b4',
        COVER,
        0.5,
        1.0,
    ),
]


def main():
    originals = ROOT / 'build/scenes'
    out = ROOT / 'assets/scenes'
    out.mkdir(parents=True, exist_ok=True)
    by_checksum = {
        hashlib.sha256(path.read_bytes()).hexdigest(): path
        for path in originals.glob('*.png')
    }
    for name, sha256, size, down, width in PICTURES:
        path = by_checksum.get(sha256)
        if path is None:
            raise SystemExit(f'The original of {name} is not in {originals}')
        with Image.open(path) as original:
            side = round(original.width * (1 - width) / 2)
            picture = ImageOps.fit(
                original.convert('RGB').crop(
                    (side, 0, original.width - side, original.height)
                ),
                size,
                Image.Resampling.LANCZOS,
                centering=(0.5, down),
            )
            picture.save(out / f'{name}.jpg', quality=80, optimize=True, progressive=True)


if __name__ == '__main__':
    main()
