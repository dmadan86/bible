import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:bible_app/bible/bible_database.dart';
import 'package:bible_app/bible/canon.dart';
import 'package:bible_app/listen/listen_controller.dart';
import 'package:bible_app/settings/settings.dart';
import 'package:bible_app/shell/navigation_item.dart';
import 'package:bible_app/voices/pack_voice.dart';
import 'package:bible_app/voices/silence.dart';
import 'package:bible_app/voices/spoken_text.dart';
import 'package:bible_app/voices/voice_engine.dart';
import 'package:bible_app/voices/voice_files.dart';
import 'package:bible_app/voices/voice_pack.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'support/fake_device.dart';
import 'support/pump_app.dart';

class FakeEngine implements VoiceEngine {
  final made = <(String, double)>[];
  final asked = <String>[];
  bool closed = false;
  Object? problem;

  /// Makes nothing before this is done.
  Completer<void>? hold;

  /// Written in place of the text.
  List<int>? sound;

  @override
  Future<void> make(
    String text, {
    required int number,
    required double speed,
    required String path,
  }) async {
    asked.add(text);
    await hold?.future;
    if (problem case final problem?) throw problem;
    made.add((text, speed));
    File(path).writeAsBytesSync(sound ?? utf8.encode(text));
  }

  @override
  Future<void> close() async => closed = true;
}

final kristin = VoicePack.byId('kristin')!;
final kitten = VoicePack.byId('kitten')!;

void main() {
  group('what a voice gets to say', () {
    test('numbers become words', () {
      expect(
        inWords('603,550 men, 1,000 and 40 of 12, 105, 2000000'),
        'six hundred three thousand five hundred fifty men, one thousand and '
        'forty of twelve, one hundred five, two million',
      );
    });

    test('a verse is split where a reader would pause', () {
      const verse =
          'The LORD is my shepherd; I shall not want. He maketh me to lie '
          'down in green pastures: he leadeth me beside the still waters.';
      final pieces = piecesOf(verse, usesWordList: false);
      expect(pieces.length, greaterThan(1));
      expect(pieces.join(' '), verse);
    });

    test('marks that are not spoken are left out', () {
      expect(piecesOf('“Beth-el”—(the house) of God’s…', usesWordList: true), [
        "beth el, the house of god's…",
      ]);
      expect(piecesOf('— …', usesWordList: true), isEmpty);
    });

    test('every word of every translation is on the word list', () {
      final known = {
        for (final line in File('assets/voices/words.txt').readAsLinesSync())
          line.split(' || ').first,
      };
      final word = RegExp(r"[\p{L}\d]+(?:'\p{L}+)*", unicode: true);
      for (final id in ['kjv', 'web', 'bsb']) {
        final bible = BibleDatabase.open('assets/bible/$id.sqlite');
        final missing = <String>{};
        for (var i = 0; i < Canon.chapterCount; i++) {
          final place = Canon.chapterAt(i);
          for (final verse in bible.chapter(place.book, place.chapter).verses) {
            final spoken = ListenController.spokenText(verse);
            for (final piece in piecesOf(spoken, usesWordList: true)) {
              missing.addAll(
                word
                    .allMatches(piece)
                    .map((match) => match[0]!)
                    .where((word) => !known.contains(word)),
              );
            }
          }
        }
        bible.close();
        expect(missing, isEmpty, reason: id);
      }
    });
  });

  group('the packs', () {
    test('are complete, and every voice has a sample', () {
      expect({for (final pack in VoicePack.all) pack.id}.length, 6);
      expect(VoicePack.byId('kokoro')!.voices.last.kind, 'Male, British');
      for (final pack in VoicePack.all) {
        for (final file in pack.files) {
          expect(file.sha256, matches(RegExp(r'^[0-9a-f]{64}$')));
          expect(file.url, startsWith('https://'));
        }
        for (final voice in pack.voices) {
          expect(File('assets/${pack.sampleOf(voice)}').existsSync(), isTrue);
        }
      }
    });

    test('a choice survives being saved', () {
      for (final pack in VoicePack.all) {
        for (final voice in pack.voices) {
          final choice = VoiceChoice(pack, voice);
          expect(VoiceChoice.parse('$choice'), choice);
        }
      }
      for (final text in [
        null,
        '',
        'gone/1',
        'norman/0',
        'kitten/99',
        'kitten',
      ]) {
        expect(VoiceChoice.parse(text), isNull);
      }
    });
  });

  group('downloading', () {
    late Directory folder;
    late HttpServer server;
    late Map<String, List<int>> served;

    setUp(() async {
      // Tests of widgets answer every request with an error.
      HttpOverrides.global = null;
      folder = await Directory.systemTemp.createTemp('voices');
      served = {};
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((request) async {
        final content = served[request.uri.path];
        request.response.statusCode = content == null ? 404 : 200;
        request.response.add(content ?? const []);
        await request.response.close();
      });
    });
    tearDown(() async {
      await server.close(force: true);
      await folder.delete(recursive: true);
    });

    PackFile serve(String name, List<int> content, {String? hash}) {
      served['/$name'] = content;
      return PackFile(
        'http://${server.address.host}:${server.port}/$name',
        bytes: content.length,
        sha256: hash ?? '${sha256.convert(content)}',
      );
    }

    VoicePack pack(List<PackFile> files) => VoicePack(
      id: 'kitten',
      name: 'Test',
      model: VoiceModel.kitten,
      files: files,
      voices: const [PackVoiceInfo(0, 'One', female: true)],
      licence: '',
      licenceUrl: '',
    );

    test('saves plain files and tells how far it is', () async {
      final wanted = pack([
        serve('model.int8.onnx', List.filled(900000, 7)),
        serve('tokens.txt', [1, 2, 3]),
      ]);
      final files = DiskVoiceFiles(folder);
      final parts = await files.download(wanted).toList();
      expect(parts.last, 1);
      expect(parts, orderedEquals([...parts]..sort()));
      expect((await files.installed()).single.id, 'kitten');
      final model = File(p.join(folder.path, 'kitten', 'model.int8.onnx'));
      expect(model.lengthSync(), 900000);
      await files.delete(wanted);
      expect(await files.installed(), isEmpty);
    });

    test('takes only what is needed out of an archive', () async {
      final tar = Archive()
        ..addFile(ArchiveFile.bytes('pack/en-voice.onnx', [4, 5, 6]))
        ..addFile(ArchiveFile.bytes('pack/tokens.txt', [7]))
        ..addFile(ArchiveFile.bytes('../../outside.onnx.json', [8]))
        ..addFile(ArchiveFile.bytes('pack/espeak-ng-data/en_dict', [9]));
      final packed = BZip2Encoder().encodeBytes(TarEncoder().encodeBytes(tar));
      final files = DiskVoiceFiles(folder);
      await files
          .download(pack([serve('voice.tar.bz2', packed)]))
          .drain<void>();
      final saved = Directory(p.join(folder.path, 'kitten')).listSync();
      expect(
        saved.map((file) => p.basename(file.path)),
        unorderedEquals(['model.int8.onnx', 'tokens.txt']),
      );
      expect(folder.listSync().length, 1);
    });

    test('keeps nothing of a file that is wrong or missing', () async {
      final files = DiskVoiceFiles(folder);
      for (final wrong in [
        serve('tokens.txt', [1], hash: '0' * 64),
        const PackFile('http://127.0.0.1:1/x', bytes: 1, sha256: ''),
      ]) {
        await expectLater(
          files.download(pack([wrong])),
          emitsThrough(emitsError(anything)),
        );
      }
      expect(folder.listSync(), isEmpty);
    });

    test('clears up after a download that was cut short', () async {
      Directory(p.join(folder.path, 'kitten.part-1')).createSync();
      expect(await DiskVoiceFiles(folder).installed(), isEmpty);
      expect(folder.listSync(), isEmpty);
    });

    test('clears away a pack that is no longer offered', () async {
      for (final name in ['norman', 'kristin']) {
        Directory(p.join(folder.path, name)).createSync();
      }
      expect(await DiskVoiceFiles(folder).installed(), {kristin});
      expect(p.basename(folder.listSync().single.path), 'kristin');
    });
  });

  group('a downloaded voice', () {
    late Directory folder;
    late FakeEngine engine;
    late FakeClips clips;
    late PackVoice voice;
    late bool screenOn;

    setUp(() async {
      folder = await Directory.systemTemp.createTemp('spoken');
      engine = FakeEngine();
      clips = FakeClips();
      screenOn = false;
      voice = PackVoice(
        choice: VoiceChoice(kristin, kristin.voices.single),
        player: clips,
        load: () async => engine,
        workFolder: () async => folder,
        keepScreenOn: ({required enable}) async => screenOn = enable,
      );
    });
    tearDown(() => folder.delete(recursive: true));

    Future<void> until(bool Function() done) async {
      for (var i = 0; i < 200 && !done(); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      expect(done(), isTrue);
    }

    String heard(int i) => File(clips.played[i]).readAsStringSync();

    test('makes the next verse while this one is heard', () async {
      expect(await voice.start(1), isTrue);
      expect(screenOn, isTrue);
      final spoken = voice.speak('In the beginning.');
      voice.prepare('And the earth.');
      await until(() => clips.played.length == 1 && engine.made.length == 2);
      expect(heard(0), 'in the beginning.');
      clips.finish();
      await spoken;
      unawaited(voice.speak('And the earth.'));
      await until(() => clips.played.length == 2);
      expect(heard(1), 'and the earth.');
      expect(engine.made.length, 2);
      await voice.stop();
      expect(screenOn, isFalse);
    });

    test('tells how far it is, by the length of its sound', () async {
      // One second of sound, 16 bits at 8000 a second.
      final head = ByteData(44)
        ..setUint32(28, 16000, Endian.little)
        ..setUint32(40, 16000, Endian.little);
      engine.sound = [
        ...'RIFF'.codeUnits,
        ...head.buffer.asUint8List().skip(4),
      ];
      await voice.start(1);
      final parts = <double>[];
      final spoken = voice.speak('In the beginning.', onPart: parts.add);
      await until(() => parts.length >= 3);
      expect(parts, orderedEquals([...parts]..sort()));
      expect(parts.first, 0);
      expect(parts[1], inExclusiveRange(0, 0.6));
      clips.finish();
      await spoken;
      final count = parts.length;
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(parts.length, count);
    });

    test('says the same words again when a verse repeats them', () async {
      await voice.start(1);
      for (var i = 1; i <= 2; i++) {
        final spoken = voice.speak('His mercy endureth for ever.');
        await until(() => clips.played.length == i);
        expect(heard(i - 1), 'his mercy endureth for ever.');
        clips.finish();
        await spoken;
      }
    });

    test('is silent after stop, and starts anew at another speed', () async {
      await voice.start(1);
      final spoken = voice.speak('One verse. ${'Many words more. ' * 9}');
      await until(() => clips.played.isNotEmpty);
      await voice.stop();
      await spoken;
      expect(clips.played.length, 1);
      engine.made.clear();
      await voice.start(1.5);
      unawaited(voice.speak('One verse.'));
      await until(() => clips.played.length == 2);
      expect(engine.made, [('one verse.', 1.5)]);
    });

    test('makes what is wanted now before what no longer is', () async {
      final ready = engine.hold = Completer<void>();
      await voice.start(1);
      final spoken = voice.speak('First.');
      voice.prepare('Second.');
      await until(() => engine.asked.isNotEmpty);
      await voice.stop();
      unawaited(voice.speak('Eleventh.'));
      ready.complete();
      await spoken;
      await until(() => clips.played.isNotEmpty);
      expect(heard(0), 'eleventh.');
      expect(engine.asked, ['first.', 'eleventh.']);
    });

    test('has a verse ready before it is started', () async {
      voice.prepare('In the beginning.', speed: 1.25);
      await until(() => engine.made.isNotEmpty);
      expect(screenOn, isFalse);
      await voice.start(1.25);
      unawaited(voice.speak('In the beginning.'));
      await until(() => clips.played.isNotEmpty);
      expect(engine.made, [('in the beginning.', 1.25)]);
    });

    test('silence around the words is cut off', () {
      final sound = Float32List(3000)..fillRange(1000, 1500, 0.5);
      final cut = withoutSilence(sound, 1000);
      expect(cut.length, 50 + 499 + 250);
      expect(cut[49], 0);
      expect(cut[50], 0.5);
      expect(withoutSilence(Float32List(5), 1000).length, 5);
    });

    test('tells of a failure, and tries again later', () async {
      await voice.start(1);
      engine.problem = Exception('broken');
      await expectLater(voice.speak('One.'), throwsException);
      engine.problem = null;
      unawaited(voice.speak('One.'));
      await until(() => clips.played.length == 1);
    });

    test('gives its memory back', () async {
      await voice.start(1);
      await voice.close();
      expect(engine.closed, isTrue);
    });
  });

  group('the Voices sheet', () {
    late FakeDevice device;

    Future<ProviderContainer> open(
      WidgetTester tester, {
      Set<VoicePack> present = const {},
      Map<String, String> preferences = const {},
      double textScale = 1,
      Size size = phone,
    }) async {
      device = FakeDevice()..packs.present.addAll(present);
      final app = await pumpApp(
        tester,
        device: device,
        preferences: preferences,
        textScale: textScale,
        size: size,
      );
      await tester.tap(find.widgetWithText(NavigationItem, 'Listen'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Voices'));
      await tester.pumpAndSettle();
      return app;
    }

    String? chosen(ProviderContainer app) => app.read(settingsProvider).voice;

    testWidgets('plays a sample before anything is downloaded', (tester) async {
      await open(tester);
      await tester.tap(find.bySemanticsLabel('Hear Kristin'));
      await tester.pump();
      expect(device.clips.played, ['voices/samples/kristin-0.mp3']);
      expect(find.bySemanticsLabel('Stop Kristin'), findsOneWidget);
      device.clips.finish();
      await tester.pump();
      expect(find.bySemanticsLabel('Hear Kristin'), findsOneWidget);
    });

    testWidgets('downloads a voice and uses it', (tester) async {
      final app = await open(tester);
      await tester.tap(find.bySemanticsLabel('Download Kristin, 21 MB'));
      await tester.pump();
      device.packs.arriving[kristin]!.add(0.42);
      await tester.pump();
      await tester.pump();
      expect(find.text('Downloading, 42%'), findsOneWidget);
      unawaited(device.packs.arriving[kristin]!.close());
      await tester.pumpAndSettle();
      expect(find.text('DOWNLOADED'), findsOneWidget);
      expect(chosen(app), 'kristin/0');

      await tester.tap(find.byTooltip('More about Kristin'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete Kristin'));
      await tester.pumpAndSettle();
      expect(chosen(app), isNull);
      expect(find.text('DOWNLOADED'), findsNothing);
      expect(find.bySemanticsLabel('Download Kristin, 21 MB'), findsOneWidget);
    });

    testWidgets('a download can be cancelled, or fail', (tester) async {
      final app = await open(tester);
      await tester.tap(find.bySemanticsLabel('Download Kristin, 21 MB'));
      await tester.pump();
      await tester.tap(find.bySemanticsLabel('Cancel Kristin'));
      await tester.pumpAndSettle();
      expect(device.packs.cancelled, [kristin]);

      await tester.tap(find.bySemanticsLabel('Download Kristin, 21 MB'));
      await tester.pump();
      device.packs.arriving[kristin]!.addError(Exception('no network'));
      await tester.pumpAndSettle();
      expect(find.textContaining('could not be downloaded'), findsOneWidget);
      expect(find.bySemanticsLabel('Download Kristin, 21 MB'), findsOneWidget);
      expect(chosen(app), isNull);
    });

    testWidgets('every voice of a pack can be heard before it is here', (
      tester,
    ) async {
      await open(tester);
      expect(find.text('Bella'), findsNothing);
      await tester.tap(find.text('Kitten'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Hear Kitten, Bella'));
      await tester.pump();
      expect(device.clips.played, ['voices/samples/kitten-1.mp3']);
      expect(find.bySemanticsLabel('Stop Kitten, Bella'), findsOneWidget);
      device.clips.finish();
      await tester.pumpAndSettle();
    });

    testWidgets('a pack opens when it arrives, and one voice can be chosen', (
      tester,
    ) async {
      final app = await open(tester);
      await tester.tap(find.bySemanticsLabel('Download Kitten, 28 MB'));
      await tester.pump();
      unawaited(device.packs.arriving[kitten]!.close());
      await tester.pumpAndSettle();
      expect(chosen(app), isNull);
      await tester.tap(find.text('Bruno'));
      await tester.pumpAndSettle();
      expect(chosen(app), 'kitten/2');
      expect(find.text('Bruno · 28 MB'), findsOneWidget);
      await tester.tap(find.text('Device voice'));
      await tester.pumpAndSettle();
      expect(chosen(app), isNull);
    });

    testWidgets('fits large text on a small phone', (tester) async {
      await open(
        tester,
        present: {kitten},
        textScale: 2,
        size: const Size(320, 640),
      );
      await tester.ensureVisible(find.text('Kitten'));
      await tester.tap(find.text('Kitten'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}
