"""Checks that every quote in assets/content/moments.json is in its book.

Usage: python -I tool/moments/check_quotes.py <folder>, where the folder has

  fc.epub  https://archive.org/download/FaithsChequebook/FaithsChequebook-CharlesSpurgeon.epub
  me.json  m_e.json of https://github.com/russianryebread/morning-and-evening

Both were downloaded on 2026-12-30.
"""

import hashlib
import html
import json
import re
import sys
import zipfile
from pathlib import Path

CHECKSUMS = {
    'fc.epub': 'b2cc712ecb308395b6bbd1d63ec32a36b1af53ffa161b29d7de1effffece9342',
    'me.json': '2d86c9b47026f65cf041fb4ed5dca03d844296928d589535d346371bfbe7063b',
}

# Where the electronic copy differs from the print of 1889, the print is quoted:
# https://archive.org/details/chequebookofbank00spur
PRINT = {
    'echoed our joy-notes and turned the world': 'echo our joy-notes and turn the world',
    'when even the body': 'when the body',
    'towards us': 'toward us',
}


def letters(text):
    return re.sub(r'[^a-z]', '', html.unescape(text).lower())


folder = Path(sys.argv[1])
for name, checksum in CHECKSUMS.items():
    if hashlib.sha256((folder / name).read_bytes()).hexdigest() != checksum:
        sys.exit(f'{name} is not the file that was quoted from.')

with zipfile.ZipFile(folder / 'fc.epub') as book:
    pages = [book.read(n).decode('utf-8') for n in sorted(book.namelist()) if n.endswith('html')]
cheque = letters(re.sub(r'<[^>]+>', ' ', ' '.join(pages)))
readings = letters(re.sub(r'\\[nrt]|<[^>]+>', ' ', json.dumps(json.loads((folder / 'me.json').read_text('utf-8')), ensure_ascii=False)))

moments = json.loads(Path('assets/content/moments.json').read_text('utf-8'))
missing = []
for verse, words in moments['words'].items():
    source = cheque if words['from'] == 'cheque' else readings
    text = words['text']
    if letters(text) in source:
        continue
    for printed, copied in PRINT.items():
        text = text.replace(printed, copied)
    if letters(text) not in source:
        missing.append(f"{verse}: {words['text']}")
print(f"{len(moments['words']) - len(missing)} of {len(moments['words'])} quotes found")
sys.exit('\n'.join(missing) or 0)
