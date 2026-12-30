"""Makes the pictures of the book pages, and of the covers on Home, from their originals.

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
]

# Book, checksum of the original, and which part of the width is kept, from 0 to 1.
COVERS = [
    ('genesis', '1c2d1797fccb095af4a0bff5555ba87b8523c5ca0a02b4969f4c6e276cec5a58', 0.5),
    ('exodus', 'aaa8cb2bcb600c50283aa15e181fd19895039c0bd260f69db024aad8c75508b4', 0.5),
    ('leviticus', '09163c5108d65a6b0c45dbfd97f0e25ce1b74054ebc9f16efa568d1ccd2c7b48', 0.5),
    ('numbers', 'd4d9ab998ed4ae699f9fa4d5ebb049a7f290f97d041f8bae745b29adc9ab94ff', 0.5),
    ('deuteronomy', 'da0e06fc9a9aed80c2eb3158d844f6dd77e16d91382502eeb29da770e6b20d7d', 0.5),
    ('joshua', '2bd8956edce3e17c8bd21d8016873a1ca624f1055da5b3c1a351e0af99e72738', 0.5),
    ('judges', 'b23736aa788cfd266b6205c91ca39c5126aaef28de68e96ab1828d1dc44ebef0', 0.5),
    ('ruth', '5f916f4e0ead6640060f9823c2ca084250cedc8d8af5dca8d9f358eb4492e20e', 0.5),
    ('firstSamuel', '02fe74b99a943c94b3d6302d7fc124857151beed068125bdb62585495eb28476', 0.5),
    ('secondSamuel', 'd0b58e31ea756bccddf6b3c7afe810a6f6eb9b8e20a21dedaf2f0c020872c433', 0.5),
    ('firstKings', '952d372b9ca1f9809ba576ee5c56cac1e8d0d5cb7c2c6a87741a5e075052b789', 0.5),
    ('secondKings', '499c227202946bd85d6a8db7790afbb43a6f164886857061572b1569d186c669', 0.5),
    ('firstChronicles', 'ab8776bc5aca9099c5564875ec4dc15636e18b9fc0d4a0d862d4cfb82022143b', 0.5),
    ('secondChronicles', '2ee3664bf163bc0fa1a265f89802698c1317dd3d71ff0e1cb9b3d96b630fc2d0', 0.5),
    ('ezra', '4e45063d33308ffd0df8caea16c30a71099f19046541f14ede99bda85c4eb507', 0.5),
    ('nehemiah', '79b64b666f1e9f492ed31a0425e8791a7f68462bc25c47f14777596dd1254edb', 0.37),
    ('esther', '63314c6c4c0a178f5a4e70c06303b8740b918dec2d0ea84ac3e2a3db5fe8c98a', 0.5),
    ('job', '975454db89776460f56b38d91d3490fb061ace17eeea2fb31819e9c6d9b71bdb', 0.5),
    ('psalms', '4893805c34c0d8b6b4faf40332bdac11a0497de238145256cd50f5170f4056aa', 0.5),
    ('proverbs', 'd0c5d67d7ad5acbe31ecf8556572f4e10ee098b5016c7aee1306b1eaaad65bfb', 0.5),
    ('ecclesiastes', '6d209227495ea3aa63595187dfb9c756c163568288abfc329faa844907b174f2', 0.5),
    ('songOfSolomon', '7e3e2c48aee1f780530084bada56a7cd1ede6778b9edf0e2ecf6080d23f9207a', 0.5),
    ('isaiah', '0cd89434087b588f88084609ddd761a77b18f9a15f31115b27a901a0efb2afbe', 0.5),
    ('jeremiah', '0a878c670cd23325427e23cf662743bc379bfef3825de0377a4447a7c5cdfe21', 0.42),
    ('lamentations', 'a8fbc72c41be8ae93dca12d3027a8ab5c062e3565f9c3d2a8d830b3fd49000b3', 0.5),
    ('ezekiel', '47e3245a05644b2c0b17497e5d477291bf156abb7b522b7b844c9eed53e5d417', 0.5),
    ('daniel', '203edb0527b0951300cb2364bdbb94d228832c1eee4a5174ee84f848683fdd8e', 0.5),
    ('hosea', 'd550967abb79f1e3b81470c577f06825c10ea95b1ac68cca3ac7cf115f593374', 0.5),
    ('joel', '769d94da2b585dd24a43ae67f774d5d4c10a33a1fc12dc520f106548110b5a37', 0.5),
    ('amos', 'a79418e8a2fb99b6b80bee6b3c0dadb2bf82056c03f4d0c77a14a8a40d838095', 0.5),
    ('obadiah', '9e8dd03e25096841d2136b5a0a3756bc4d21105523858e358203f89c16ed88c1', 0.5),
    ('jonah', '8aea99e2b191acaa5b2b7dd70253de9267841c914afca4c0aac2d9c72e632ab5', 0.5),
    ('micah', 'cf415c84a9bf9d9f0733b2f0a2e3491b48bf325c76a7a9f1d662b235386d8305', 0.5),
    ('nahum', '5c8f2a6546f4ec86442cf4e35b10e057017ee99ff52341916bdb299fe6898975', 0.5),
    ('habakkuk', 'd541d35f73228b07564c756711ae9821eff1c3838497950164287f9c96f98c88', 0.5),
    ('zephaniah', 'fff4330af74e681b8dccc83ffe930eed1cfa91340de127487bcf406117729a0d', 0.5),
    ('haggai', '4b1bf447297c07e3adffef797efcbb29395b3d0fd96e582d3b945a710cfb0201', 0.5),
    ('zechariah', 'bd821f3b488a90b56a5f525cb75c8b32c3ebdf515a651edc2050d6ddc3b9281a', 0.5),
    ('malachi', 'e620a9600f3f1a1982ee9951154986cf0fd7f33adc691028225a14570ce4e013', 0.5),
    ('matthew', 'd24f4158e599e865c9ac243f999c4235f3f0c889252e65af2938f66c4d0f3e25', 0.5),
    ('mark', 'c33de61e6d16f6b1617c3f99bfdc4fab1cf4833476015e88d262671ba83723b7', 0.5),
    ('luke', '3ee16725d010e8dbc5d38788403f8d0f79b5564db43f6e51f0507077b54d122c', 0.5),
    ('john', 'c0ba99f08cfdfcabcddad55ea8f112fba5be8e38d358802d9ee0ac362a054da2', 0.5),
    ('acts', '855e010df06f0542edcff0a6bf1dacd954dfacd14e990de805e90a402b310f0e', 0.5),
    ('romans', '29991f3cdfb9e32c062640003ce6350d13e0a884d689eb3565163b8bd7274ce9', 0.5),
    ('firstCorinthians', '542ccded18a9eae1d75732dfb52771e07e8ee5b7728cfec5b578ddc456be28d5', 0.5),
    ('secondCorinthians', '8108afd01416e52a5675b5aa44a88fcd5c3a2fa8fc2e13e4417c17d98a46461a', 0.5),
    ('galatians', '746f6ba9f307cdbe7c86f171a5f2b6382bb892b925ffc22610ef34a2022286d8', 0.5),
    ('ephesians', '49c6b9b0e61fb596c12ed38bb50a8804a044f16ab677da604a345dd6bbe08520', 0.5),
    ('philippians', 'f1644d92d3287c1e19ffec6ee526c585af0922e82970175df69ca3127a896fa4', 0.5),
    ('colossians', 'ea7c60fa7a0edcf9d8ddaf21ab233fae70c5647e7ba2531a00535c6f9e261343', 0.5),
    ('firstThessalonians', '5c3bfac06d23584b2d2df5baf49e1c265e3b544237022bc5152eec58b2c7f776', 0.5),
    ('secondThessalonians', '3ba4690791e15a37f98bbc9a6627012a10cca8886972b1d229e5596dd8122246', 0.5),
    ('firstTimothy', '8c6e6d9ed639e7cf5f9b2ff7248debab7fd06e78804edd192365386b8d06f7c1', 0.5),
    ('secondTimothy', '8b73c6de9219029125873e4010ba413309772587c15fd2c37357a06ef3f15dd2', 0.5),
    ('titus', '962aecb6c187c1ad5dd0bde8c844afb9df58a53c6ded47a4af2aad40ef754af0', 0.5),
    ('philemon', '56d36c098b04e56545c3c0f6918ef6bf2052a7fb7526366839b48fd359e59a0d', 0.5),
    ('hebrews', 'eb1bdb5873386e830c919b43accde0039eed505efd1274a1c30071035539ec97', 0.5),
    ('james', 'b6fb55ca12e13b290b94abf3283fbe2d2fefe9260ce1d91f20decc7c00901292', 0.5),
    ('firstPeter', '99be127575c0659d68e116f5f627b9ab2d8ce0c51583c7b87153ddda4c5d7e9d', 0.5),
    ('secondPeter', 'a52682f61e316dd326717b8a37a3e10f29c0baf4e33531fedb2d7e1796bc7769', 0.5),
    ('firstJohn', '69ae82054a9f5eb019ea290d10795793a524881571a08ba01326d0d17320b8b7', 0.5),
    ('secondJohn', '23ff9bebcfaa9899d651a7975d08c06fbd2ae05c02b4657a2a404bfc549cbe2c', 0.5),
    ('thirdJohn', 'd505d0d524504258a89999f724d93306e96dd08d8287fe3589cd9788c411322a', 0.5),
    ('jude', '77f17d8e0396e1f5da1dfb140d81c2950bec431590fda922c92435bf777d7139', 0.5),
    ('revelation', 'c7a0b550f18b53bb30158e477da06c074ff6eeb25487ab39993449b419864ef6', 0.5),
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
    covers = ROOT / 'assets/covers'
    covers.mkdir(parents=True, exist_ok=True)
    for name, sha256, across in COVERS:
        path = by_checksum.get(sha256)
        if path is None:
            raise SystemExit(f'The original of the cover {name} is not in {originals}')
        with Image.open(path) as original:
            picture = ImageOps.fit(
                original.convert('RGB'),
                COVER,
                Image.Resampling.LANCZOS,
                centering=(across, 0.5),
            )
            picture.save(covers / f'{name}.jpg', quality=80, optimize=True, progressive=True)


if __name__ == '__main__':
    main()
