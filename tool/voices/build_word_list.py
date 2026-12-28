"""Writes assets/voices/words.txt: how every word of the bundled Bibles sounds.

Voices that work from a word list leave out words that are not on it, so this
one has to hold them all. Sounds come, in this order, from by_hand.txt, from the
CMU Pronouncing Dictionary, from a known word plus an ending, and for the
remaining names from the g2p_en model (Apache-2.0), corrected by rules.

    pip install g2p_en==2.1.0
    python tool/voices/build_word_list.py

Reads build/voices/cmudict.dict, from https://github.com/cmusphinx/cmudict (BSD-2-Clause)
"""

import re
import sqlite3
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
WORK = ROOT / 'build/voices'
SOUNDS = {
    'AA': 'ɑː', 'AE': 'æ', 'AH': 'ʌ', 'AO': 'ɔː', 'AW': 'aʊ', 'AY': 'aɪ',
    'EH': 'ɛ', 'ER': 'ɜː', 'EY': 'eɪ', 'IH': 'ɪ', 'IY': 'iː', 'OW': 'oʊ',
    'OY': 'ɔɪ', 'UH': 'ʊ', 'UW': 'uː', 'B': 'b', 'CH': 'tʃ', 'D': 'd',
    'DH': 'ð', 'F': 'f', 'G': 'ɡ', 'HH': 'h', 'JH': 'dʒ', 'K': 'k', 'L': 'l',
    'M': 'm', 'N': 'n', 'NG': 'ŋ', 'P': 'p', 'R': 'ɹ', 'S': 's', 'SH': 'ʃ',
    'T': 't', 'TH': 'θ', 'V': 'v', 'W': 'w', 'Y': 'j', 'Z': 'z', 'ZH': 'ʒ',
}
UNSTRESSED = {'AH': 'ə', 'ER': 'ɚ', 'IY': 'i'}
# Little words that carry no weight in a sentence.
LIGHT = set(
    'a an the of to in and or but for from by at as is was be am are were it '
    'its he his him her she we us our you your they them their that than with '
    'on if so my me i shall will would can had has have do not nor unto'.split()
)
# Known word + ending. What is cut off, the sounds it adds, whether a silent e
# or a y may have been dropped.
ENDINGS = [
    ("'s", None), ("'", ()), ('eth', ('AH0', 'TH')), ('edst', ('D', 'S', 'T')),
    ('est', ('AH0', 'S', 'T')), ('ing', ('IH0', 'NG')), ('ed', 'ed'),
    ('ness', ('N', 'AH0', 'S')), ('less', ('L', 'AH0', 'S')),
    ('ly', ('L', 'IY0')), ('er', ('ER0',)), ('es', None), ('s', None),
]
HISS = {'S', 'Z', 'SH', 'ZH', 'CH', 'JH'}
DULL = {'P', 'T', 'K', 'F', 'TH'}


# The app writes numbers as words before it has them read.
NUMBERS = (
    'zero one two three four five six seven eight nine ten eleven twelve '
    'thirteen fourteen fifteen sixteen seventeen eighteen nineteen twenty '
    'thirty forty fifty sixty seventy eighty ninety hundred thousand million'
).split()


def bible_words():
    words = set(NUMBERS)
    for path in sorted((ROOT / 'assets/bible').glob('*.sqlite')):
        db = sqlite3.connect(f'file:{path.as_posix()}?mode=ro', uri=True)
        for (text,) in db.execute('SELECT text FROM verses'):
            # As the engine splits them: letters, with apostrophes inside.
            for word in re.findall(r"[^\W\d_]+(?:['’][^\W\d_]+)*", text):
                words.add(word.replace('’', "'").lower())
    return words


def dictionary(hand):
    known = {}
    for line in (WORK / 'cmudict.dict').read_text('utf-8').splitlines():
        word, *sounds = line.split(' #')[0].split()
        known.setdefault(word, sounds)
    known.update(hand)
    return known


def by_hand():
    lines = (ROOT / 'tool/voices/by_hand.txt').read_text('utf-8').splitlines()
    return {w: s for w, *s in (l.split() for l in lines if l and l[0] != '#')}


def plural(sounds):
    last = sounds[-1]
    if last in HISS:
        return ['AH0', 'Z']
    return ['S'] if last in DULL else ['Z']


def past(sounds):
    last = sounds[-1]
    if last in ('T', 'D'):
        return ['AH0', 'D']
    return ['T'] if last in DULL | HISS - {'Z', 'ZH', 'JH'} else ['D']


def sounds_of(word, known, bible):
    """The sounds of an English word, or of a known word plus an ending."""
    if word in known:
        return known[word]
    for ending, extra in ENDINGS:
        stem = word[: -len(ending)]
        if not word.endswith(ending) or len(stem) < 2:
            continue
        options = [stem]
        if ending not in ("'s", "'", 's'):
            options += [stem + 'e', stem[:-1] + 'y' if stem[-1] == 'i' else '']
            if len(stem) > 2 and stem[-1] == stem[-2]:
                options.append(stem[:-1])
        # Mak is a name in the dictionary, but maketh comes from make.
        options.sort(key=lambda option: option not in bible)
        for option in options:
            sounds = sounds_of(option, known, bible) if option else None
            if sounds:
                add = extra
                if extra is None:
                    add = plural(sounds)
                elif extra == 'ed':
                    add = past(sounds)
                return [*sounds, *add]
    # Two English words written as one, such as threshingfloor.
    for cut in range(len(word) - 4, 3, -1):
        if word[cut:] in COMMON:
            first = sounds_of(word[:cut], known, bible)
            second = known.get(word[cut:])
            if first and second:
                return [*first, *(s.replace('1', '0') for s in second)]
    return None


COMMON = set(
    'floor breast bread bearer bearers stool man men maid maiden servant '
    'servants land lands house houses fold score score side ward wards where '
    'with withal upon soever unto fore after stone stones wood cloth fruit '
    'fruits tops post posts burden piece pieces stand stands press presses '
    'field fields keeper keepers kindness suffering born right most time tide '
    'work works woman women child children master masters skin skins dove '
    'doves slayer father mother brother light night noon over under'.split()
)


def name(word, known, model):
    """A name, by a model that knows English spelling, with rules for Hebrew."""
    if word in known:
        return known[word]
    for ending, add in (
        ('ites', ['AY0', 'T', 'S']),
        ('ite', ['AY0', 'T']),
        ("'s", None),
    ):
        stem = word[: -len(ending)]
        if word.endswith(ending) and len(stem) > 2:
            sounds = name(stem, known, model)
            while add and len(sounds) > 3 and sounds[-1][-1].isdigit():
                sounds = sounds[:-1]
            return [*sounds, *(add or plural(sounds))]
    sounds = [s for s in model(re.sub('[^a-z]', '', word)) if s[0].isalpha()]
    if 'ch' in word:
        sounds = ['K' if s == 'CH' else s for s in sounds]
    for ending, add in (('iah', ['AY1', 'AH0']), ('ijah', ['AY1', 'JH', 'AH0'])):
        if re.search(f'[^aeiou]{ending}$', word):
            start = model(word[: -len(ending)])
            while len(start) > 1 and start[-1][-1].isdigit():
                start = start[:-1]
            sounds = [re.sub('[12]', '0', s) for s in start] + add
            if 'ch' in word:
                sounds = ['K' if s == 'CH' else s for s in sounds]
    if not any(s.endswith('1') for s in sounds):
        first = next(i for i, s in enumerate(sounds) if s[-1].isdigit())
        sounds[first] = sounds[first][:-1] + '1'
    return sounds


def written(word, sounds):
    out = ''
    for i, sound in enumerate(sounds):
        base, stress = (sound[:-1], sound[-1]) if sound[-1].isdigit() else (sound, '')
        if word in LIGHT:
            stress = '0' if stress else ''
        if stress in ('1', '2'):
            out += 'ˈ' if stress == '1' else 'ˌ'
        letters = SOUNDS[base]
        if stress == '0':
            letters = UNSTRESSED.get(base, letters)
        out += letters
    return ' '.join(out)


def main():
    from g2p_en import G2p

    model = G2p().predict
    known = dictionary(by_hand())
    lines, counts, guessed = [], {}, []
    bible = bible_words()
    for word in sorted(bible):
        plain = word.replace('æ', 'ae')
        source = 'known'
        sounds = known.get(word) or known.get(plain)
        if not sounds:
            source, sounds = 'built', sounds_of(plain, known, bible)
        if not sounds:
            source, sounds = 'name', name(plain, known, model)
            guessed.append(f'{word} {" ".join(sounds)}')
        counts[source] = counts.get(source, 0) + 1
        lines.append(f'{word} || {written(word, sounds)}')
    out = ROOT / 'assets/voices/words.txt'
    out.write_text('\n'.join(lines) + '\n', 'utf-8', newline='\n')
    # To look through: these are the ones that may sound wrong.
    (WORK / 'guessed.txt').write_text('\n'.join(guessed), 'utf-8')
    print(len(lines), 'words', counts, out.stat().st_size // 1024, 'KB')


if __name__ == '__main__':
    main()
