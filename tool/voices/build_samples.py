"""Writes the samples in assets/voices/samples with the packs themselves.

    pip install sherpa-onnx==2.0.4 numpy
    python tool/voices/build_samples.py [pack ...]

Needs ffmpeg, and the unpacked packs in build/voices, each in a folder with
the name of its archive.
"""

import subprocess
import sys
import wave
from pathlib import Path

import numpy as np
import sherpa_onnx as so

ROOT = Path(__file__).resolve().parents[2]
WORDS = str(ROOT / 'assets/voices/words.txt')
TEXT = 'The Lord is my shepherd; I shall not want. He restoreth my soul.'


def file(folder, name):
    return str(next(folder.rglob(name)))


def model(pack, folder):
    if pack == 'supertonic':
        return so.OfflineTtsModelConfig(
            supertonic=so.OfflineTtsSupertonicModelConfig(
                duration_predictor=file(folder, 'duration_predictor.int8.onnx'),
                text_encoder=file(folder, 'text_encoder.int8.onnx'),
                vector_estimator=file(folder, 'vector_estimator.int8.onnx'),
                vocoder=file(folder, 'vocoder.int8.onnx'),
                tts_json=file(folder, 'tts.json'),
                unicode_indexer=file(folder, 'unicode_indexer.bin'),
                voice_style=file(folder, 'voice.bin'),
            )
        )
    common = {
        'model': file(folder, '*.onnx'),
        'tokens': file(folder, 'tokens.txt'),
        'lexicon': WORDS,
    }
    if pack in ('kitten', 'kitten-plus'):
        voices = file(folder, 'voices.bin')
        return so.OfflineTtsModelConfig(
            kitten=so.OfflineTtsKittenModelConfig(voices=voices, **common)
        )
    if pack == 'kokoro':
        voices = file(folder, 'voices.bin')
        return so.OfflineTtsModelConfig(
            kokoro=so.OfflineTtsKokoroModelConfig(voices=voices, **common)
        )
    return so.OfflineTtsModelConfig(vits=so.OfflineTtsVitsModelConfig(**common))


PACKS = {
    'kitten-plus': ('kitten-micro-en-v0_8', range(8)),
    'kristin': ('vits-piper-en_US-kristin-medium-int8', [0]),
    'cori': ('vits-piper-en_GB-cori-medium-int8', [0]),
    'kitten': ('kitten-nano-en-v0_8-int8', range(8)),
    'supertonic': ('sherpa-onnx-supertonic-3-tts-int8-2026-05-11', range(10)),
    'kokoro': ('kokoro-int8-en-v0_19', [0, 1, 3, 6, 7, 8, 9, 10]),
}


def main():
    out = ROOT / 'assets/voices/samples'
    out.mkdir(parents=True, exist_ok=True)
    for pack in sys.argv[1:] or PACKS:
        folder, voices = PACKS[pack]
        tts = so.OfflineTts(
            so.OfflineTtsConfig(model=model(pack, ROOT / 'build/voices' / folder))
        )
        for number in voices:
            config = so.GenerationConfig()
            config.sid = number
            if pack == 'supertonic':
                config.extra = {'lang': 'en'}
            text = TEXT if pack == 'supertonic' else TEXT.lower()
            audio = tts.generate(text, config)
            sound = np.clip(np.array(audio.samples), -1, 1) * 32767
            path = out / f'{pack}-{number}.wav'
            with wave.open(str(path), 'wb') as file_:
                file_.setnchannels(1)
                file_.setsampwidth(2)
                file_.setframerate(audio.sample_rate)
                file_.writeframes(sound.astype('<i2').tobytes())
            # The same loudness for all, so that none seems better for it.
            subprocess.run(
                ['ffmpeg', '-v', 'error', '-y', '-i', str(path), '-af',
                 'loudnorm=I=-18:TP=-2', '-ar', '24000', '-ac', '1',
                 '-b:a', '48k', str(path.with_suffix('.mp3'))],
                check=True,
            )
            path.unlink()


if __name__ == '__main__':
    main()
