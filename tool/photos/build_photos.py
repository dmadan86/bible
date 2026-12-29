"""Makes the photos on the covers of Home from their originals.

    pip install pillow
    python tool/photos/build_photos.py

Originals are downloaded to build/photos once, and checked.
"""

import hashlib
import urllib.request
from pathlib import Path

from PIL import Image, ImageOps

ROOT = Path(__file__).resolve().parents[2]
COMMONS = 'https://upload.wikimedia.org/wikipedia/commons'

# The cover, 124 by 176, at the size it has on a sharp phone with large text.
SIZE = (558, 792)

# Name, address, checksum, and which part of the width is kept, from 0 to 1.
PHOTOS = [
    (
        'stars',
        f'{COMMONS}/7/7c/Starry_sky_over_rough_mountains_%28Unsplash%29.jpg',
        'a1b2abe319f38ffcc3854416496ee8316e077845a9c12b35003645e0ea8281bb',
        0.5,
    ),
    (
        'dusk',
        'https://upload.wikimedia.org/wikipedia/commons/7/72/Beach_at_dusk_%28Unsplash%29.jpg',
        'cadc747bf8664111836c9266fa0a74bdbd5c22358dcfbd1a44863caad6c404be',
        0.5,
    ),
    (
        'mountain',
        f'{COMMONS}/c/cb/Utah_Dunes_Landscape_-_West_Desert_District.jpg',
        '08786cf02088576bf95df9c7b941c8a358c6843e1702d3fe37c19597328ad589',
        0.5,
    ),
    (
        'storm',
        f'{COMMONS}/5/56/US_Navy_040504-N-1280S-006_A_rare_lightning_storm_as_'
        'seen_from_the_signal_bridge_at_night_aboard_the_aircraft_carrier_USS_'
        'George_Washington_%28CVN_73%29.jpg',
        '28514a7fbb4e998df9d1d164ce37f1736f2cc87ef64494b990b579ae9d8bb0a3',
        0.5,
    ),
]


def original(name, url, sha256):
    path = ROOT / 'build/photos' / f'{name}.jpg'
    if not path.exists():
        path.parent.mkdir(parents=True, exist_ok=True)
        request = urllib.request.Request(url, headers={'User-Agent': 'cover-photos/1.0'})
        with urllib.request.urlopen(request, timeout=60) as response:
            path.write_bytes(response.read())
    if hashlib.sha256(path.read_bytes()).hexdigest() != sha256:
        raise SystemExit(f'{path} is not the expected file')
    return path


def main():
    out = ROOT / 'assets/photos'
    out.mkdir(parents=True, exist_ok=True)
    for name, url, sha256, across in PHOTOS:
        with Image.open(original(name, url, sha256)) as photo:
            cover = ImageOps.fit(
                photo.convert('RGB'), SIZE, Image.Resampling.LANCZOS, centering=(across, 0.5)
            )
            cover.save(out / f'{name}.jpg', quality=82, optimize=True, progressive=True)


if __name__ == '__main__':
    main()
