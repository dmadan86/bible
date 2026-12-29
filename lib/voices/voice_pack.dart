import 'package:flutter/foundation.dart';

/// How a pack is loaded by the engine.
enum VoiceModel { supertonic, kitten, kokoro, piper }

/// One file of a pack, at an address that never changes its content.
@immutable
class PackFile {
  const PackFile(this.url, {required this.bytes, required this.sha256});

  final String url;
  final int bytes;
  final String sha256;

  String get name => url.substring(url.lastIndexOf('/') + 1);

  /// Holds the files of the pack in one folder, and has to be unpacked.
  bool get isArchive => name.endsWith('.tar.bz2');
}

/// A voice of a pack, by its number in the model.
@immutable
class PackVoiceInfo {
  const PackVoiceInfo(
    this.number,
    this.name, {
    required this.female,
    this.british = false,
  });

  final int number;
  final String name;
  final bool female;
  final bool british;

  String get kind =>
      '${female ? 'Female' : 'Male'}${british ? ', British' : ''}';
}

/// Voices that can be downloaded and then work without a connection.
@immutable
class VoicePack {
  const VoicePack({
    required this.id,
    required this.name,
    required this.model,
    required this.files,
    required this.voices,
    required this.licence,
    required this.licenceUrl,
    this.forAnAd = false,
  });

  final String id;
  final String name;
  final VoiceModel model;
  final List<PackFile> files;
  final List<PackVoiceInfo> voices;
  final String licence;
  final String licenceUrl;

  /// Can be downloaded after watching an ad, where there are ads.
  final bool forAnAd;

  int get bytes => files.fold(0, (sum, file) => sum + file.bytes);

  String get size => '${(bytes / 1e6).round()} MB';

  /// These voices only say words from `assets/voices/words.txt`.
  bool get usesWordList => model != VoiceModel.supertonic;

  String sampleOf(PackVoiceInfo voice) =>
      'voices/samples/$id-${voice.number}.mp3';

  static VoicePack? byId(String id) =>
      all.where((pack) => pack.id == id).firstOrNull;

  static const _kitten =
      'https://huggingface.co/csukuangfj2/kitten-nano-en-v0_8-int8/resolve/'
      '90dfe12687f7822a90e5afc5931b536ba6caf22a';
  static const _supertonic =
      'https://huggingface.co/csukuangfj2/'
      'sherpa-onnx-supertonic-3-tts-int8-2026-05-11/resolve/'
      'cca5a0e6c96e1d2c720986bf7e75fcc81dee3ae4';
  static const _archives =
      'https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models';

  static const _kittenVoices = [
    PackVoiceInfo(0, 'Jasper', female: false),
    PackVoiceInfo(1, 'Bella', female: true),
    PackVoiceInfo(2, 'Bruno', female: false),
    PackVoiceInfo(3, 'Luna', female: true),
    PackVoiceInfo(4, 'Hugo', female: false),
    PackVoiceInfo(5, 'Rosie', female: true),
    PackVoiceInfo(6, 'Leo', female: false),
    PackVoiceInfo(7, 'Kiki', female: true),
  ];

  static const all = [
    VoicePack(
      id: 'kitten-plus',
      name: 'Kitten Plus',
      model: VoiceModel.kitten,
      files: [
        PackFile(
          '$_archives/kitten-micro-en-v0_8.tar.bz2',
          bytes: 44423643,
          sha256:
              '85faaea7511ca9d1d2f251fed0a4553b'
              'df0d1ee046102fa60ddd8046c751f76f',
        ),
      ],
      voices: _kittenVoices,
      licence: 'Apache License 2.0, KittenML',
      licenceUrl: 'https://huggingface.co/KittenML/kitten-tts-micro-0.8',
    ),
    VoicePack(
      id: 'kristin',
      name: 'Kristin',
      model: VoiceModel.piper,
      files: [
        PackFile(
          '$_archives/vits-piper-en_US-kristin-medium-int8.tar.bz2',
          bytes: 20882061,
          sha256:
              '16289d7ee8e6b2311a0a0af6531a55f4'
              '98f82499644a1bb6fddb991fe6fa950c',
        ),
      ],
      voices: [PackVoiceInfo(0, 'Kristin', female: true)],
      licence: 'Public domain recordings, Piper voice by Bryce Beattie',
      licenceUrl:
          'https://huggingface.co/rhasspy/piper-voices/blob/main/'
          'en/en_US/kristin/medium/MODEL_CARD',
    ),
    VoicePack(
      id: 'cori',
      name: 'Cori',
      model: VoiceModel.piper,
      files: [
        PackFile(
          '$_archives/vits-piper-en_GB-cori-medium-int8.tar.bz2',
          bytes: 20768736,
          sha256:
              '169ca8aff3adb271f009a4924c99928a'
              '811dbf2b52eaca2dbb460e8c34478c93',
        ),
      ],
      voices: [PackVoiceInfo(0, 'Cori', female: true, british: true)],
      licence: 'Public domain recordings, Piper voice by Bryce Beattie',
      licenceUrl: 'https://brycebeattie.com/files/tts/',
    ),
    VoicePack(
      id: 'kitten',
      name: 'Kitten',
      model: VoiceModel.kitten,
      files: [
        PackFile(
          '$_kitten/model.int8.onnx',
          bytes: 24370878,
          sha256:
              '0ba1e21eda9c8bcc4a70ada7e0d27fef'
              'c9ba775aaa037547248ec71f9a3d9b7d',
        ),
        PackFile(
          '$_kitten/voices.bin',
          bytes: 3276800,
          sha256:
              'd520519c4a3519d44fcfcd943ed0b1e3'
              'c5da5cee0eea501d922fac1a93cd24dc',
        ),
        PackFile(
          '$_kitten/tokens.txt',
          bytes: 1064,
          sha256:
              '934a4188addc7665dd3410256bb62216'
              '9242357fbb99d840d9351209b486dabb',
        ),
      ],
      voices: _kittenVoices,
      licence: 'Apache License 2.0, KittenML',
      licenceUrl: 'https://huggingface.co/KittenML/kitten-tts-nano-0.8-int8',
    ),
    VoicePack(
      id: 'supertonic',
      name: 'Supertonic',
      model: VoiceModel.supertonic,
      files: [
        PackFile(
          '$_supertonic/duration_predictor.int8.onnx',
          bytes: 3700147,
          sha256:
              'c3eb91414d5ff8a7a239b7fe9e34e7e2'
              'bf8a8140d8375ffb14718b1c639325db',
        ),
        PackFile(
          '$_supertonic/text_encoder.int8.onnx',
          bytes: 36416150,
          sha256:
              'c7befd5ea8c3119769e8a6c1486c4edc'
              '6a3bc8365c67621c881bbb774b9902ff',
        ),
        PackFile(
          '$_supertonic/vector_estimator.int8.onnx',
          bytes: 78400833,
          sha256:
              '20cd86fa5c6effedfda0e7cffe5b0569'
              'ca401c440a0c3a1d72bf39286c0db3fd',
        ),
        PackFile(
          '$_supertonic/vocoder.int8.onnx',
          bytes: 25991073,
          sha256:
              'e923d60f53f95eb1ce235f1dc33ec56d'
              '9c057823c96fa6f8acf98f32b0da6152',
        ),
        PackFile(
          '$_supertonic/voice.bin',
          bytes: 517168,
          sha256:
              '67d5209b0ee8ce6c74105ffbe12fe6a7'
              '628aea3b4ba2fcb308a4a67938a93ce8',
        ),
        PackFile(
          '$_supertonic/unicode_indexer.bin',
          bytes: 262144,
          sha256:
              '8402ca48e5189a8950138580b0fff64d'
              'b6f072f24ac07cd54ba8b2fbb9883b30',
        ),
        PackFile(
          '$_supertonic/tts.json',
          bytes: 8253,
          sha256:
              '42078d3aef1cd43ab43021f3c54f47d2'
              'd75ceb4e75f627f118890128b06a0d09',
        ),
      ],
      voices: [
        PackVoiceInfo(0, 'Voice 1', female: true),
        PackVoiceInfo(1, 'Voice 2', female: true),
        PackVoiceInfo(2, 'Voice 3', female: true),
        PackVoiceInfo(3, 'Voice 4', female: true),
        PackVoiceInfo(4, 'Voice 5', female: true),
        PackVoiceInfo(5, 'Voice 6', female: false),
        PackVoiceInfo(6, 'Voice 7', female: false),
        PackVoiceInfo(7, 'Voice 8', female: false),
        PackVoiceInfo(8, 'Voice 9', female: false),
        PackVoiceInfo(9, 'Voice 10', female: false),
      ],
      licence:
          'OpenRAIL-M, Supertone Inc. You may not use it to harm, deceive or '
          'imitate people',
      licenceUrl:
          'https://huggingface.co/Supertone/supertonic-3/blob/main/LICENSE',
      forAnAd: true,
    ),
    VoicePack(
      id: 'kokoro',
      name: 'Kokoro',
      model: VoiceModel.kokoro,
      files: [
        PackFile(
          '$_archives/kokoro-int8-en-v0_19.tar.bz2',
          bytes: 103248205,
          sha256:
              'c9f0dd393615805b0bab050c340834d5'
              'e684e732aec91c0e860cd30e982c08bd',
        ),
      ],
      voices: [
        PackVoiceInfo(0, 'Kokoro', female: true),
        PackVoiceInfo(1, 'Bella', female: true),
        PackVoiceInfo(3, 'Sarah', female: true),
        PackVoiceInfo(6, 'Michael', female: false),
        PackVoiceInfo(7, 'Emma', female: true, british: true),
        PackVoiceInfo(8, 'Isabella', female: true, british: true),
        PackVoiceInfo(9, 'George', female: false, british: true),
        PackVoiceInfo(10, 'Lewis', female: false, british: true),
      ],
      licence: 'Apache License 2.0, hexgrad',
      licenceUrl: 'https://huggingface.co/hexgrad/Kokoro-82M',
    ),
  ];
}

/// A pack and one of its voices, as it is remembered in the settings.
@immutable
class VoiceChoice {
  const VoiceChoice(this.pack, this.voice);

  final VoicePack pack;
  final PackVoiceInfo voice;

  /// Null for the voice of the device, and for one that is no longer offered.
  static VoiceChoice? parse(String? text) {
    final parts = (text ?? '').split('/');
    if (parts.length != 2) return null;
    final pack = VoicePack.byId(parts.first);
    final voice = pack?.voices
        .where((voice) => '${voice.number}' == parts.last)
        .firstOrNull;
    return voice == null ? null : VoiceChoice(pack!, voice);
  }

  @override
  String toString() => '${pack.id}/${voice.number}';

  @override
  bool operator ==(Object other) =>
      other is VoiceChoice && other.toString() == toString();

  @override
  int get hashCode => toString().hashCode;
}
