import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:bible_app/content/content.dart';
import 'package:bible_app/content/content_files.dart';
import 'package:bible_app/content/content_pack.dart';
import 'package:bible_app/content/content_providers.dart';
import 'package:bible_app/home/cover_card.dart';
import 'package:bible_app/moments/moments.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../tool/publish_content.dart' show photosIn, readContent;
import 'support/fake_device.dart';
import 'support/pump_app.dart';

final _secret = List.generate(32, (i) => i);
const _notice = {
  'id': 'hello',
  'title': 'New verses',
  'text': 'There are more verses for you.',
  'until': '2100-01-01',
};

/// The content of the project with [changes].
Map<String, Object?> _content([Map<String, Object?> changes = const {}]) => {
  ...readContent(),
  ...changes,
};

/// Content that is online, without a network.
class _Online implements ContentFiles {
  _Online({this.online, this.kept});

  final Map<String, Object?>? online;
  final Map<String, Object?>? kept;
  int fetched = 0;

  @override
  Future<Content?> stored() async =>
      kept == null ? null : Content.fromJson(kept!);

  @override
  Future<Content?> fetch({
    required int version,
    required bool Function(String photo) isInApp,
  }) async {
    fetched++;
    final content = online == null ? null : Content.fromJson(online!);
    return content == null || content.version <= version ? null : content;
  }

  @override
  Future<String> pathOf(Photo photo) async => 'nowhere/${photo.file}';

  @override
  Future<void> tidy(Content content) async {}

  @override
  String get publicKey => '';
}

void main() {
  test('the content of the project is ready to be put online', () async {
    final json = _content();
    final pack = await ContentPack.seal(json, _secret);
    final content = Content.fromJson(ContentPack.open(pack));
    expect(content.version, json['version']);
    expect(content.moments.topics, isNotEmpty);
    expect(content.collections, isNotEmpty);
    expect(content.threads, isNotEmpty);
    expect(content.photos.keys.toSet(), photosIn(json));
    // Names that the app doesn't know would be passed over in silence.
    expect(content.off, hasLength((json['off']! as List<Object?>).length));
  });

  group('fetching', () {
    late HttpServer server;
    late Directory folder;
    late ContentFiles files;
    late Map<String, List<int>> online;
    late List<String> asked;
    final photo = utf8.encode('a picture');
    final photoName = '${sha256.convert(photo)}';

    Future<void> publish(
      Map<String, Object?> content, {
      List<int>? secret,
    }) async => online['/content.pack'] = await ContentPack.seal(
      content,
      secret ?? _secret,
    );

    Future<Content?> fetch([int version = 1]) =>
        files.fetch(version: version, isInApp: (name) => name != 'photos/new');

    setUp(() async {
      // The test framework answers every request itself otherwise.
      final overrides = HttpOverrides.current;
      HttpOverrides.global = null;
      addTearDown(() => HttpOverrides.global = overrides);
      online = {};
      asked = [];
      folder = Directory.systemTemp.createTempSync('content');
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((request) async {
        final body = online[request.uri.path];
        asked.add(request.uri.path);
        final response = request.response;
        if (body == null) {
          response.statusCode = HttpStatus.notFound;
        } else {
          final tag = '"${sha256.convert(body)}"';
          response.headers.set(HttpHeaders.etagHeader, tag);
          if (request.headers.value(HttpHeaders.ifNoneMatchHeader) == tag) {
            response.statusCode = HttpStatus.notModified;
          } else {
            response.add(body);
          }
        }
        await response.close();
      });
      files = ContentFiles(
        source: Uri.parse('http://127.0.0.1:${server.port}/'),
        publicKey: await ContentPack.publicKeyOf(_secret),
        folder: Directory('${folder.path}/content'),
      );
    });

    tearDown(() async {
      await server.close(force: true);
      folder.deleteSync(recursive: true);
    });

    test('keeps what is newer, and does not fetch it twice', () async {
      await publish(_content({'version': 2, 'notice': _notice}));
      expect((await fetch())!.notice!.title, 'New verses');
      expect((await files.stored())!.version, 2);
      expect(await fetch(2), isNull);
      await publish(_content({'version': 3}));
      expect((await fetch(2))!.version, 3);
      expect((await files.stored())!.version, 3);
    });

    test('takes nothing that was made with another key', () async {
      await publish(_content({'version': 9}), secret: List.filled(32, 7));
      await expectLater(fetch(), throwsFormatException);
      expect(await files.stored(), isNull);
    });

    test('takes nothing that was changed on the way', () async {
      await publish(_content({'version': 2}));
      final pack = online['/content.pack']!;
      for (final place in [0, 63, 64, pack.length ~/ 2, pack.length - 1]) {
        online['/content.pack'] = Uint8List.fromList(pack)..[place] ^= 1;
        await expectLater(fetch(), throwsFormatException);
      }
      online['/content.pack'] = pack.sublist(0, 40);
      await expectLater(fetch(), throwsFormatException);
      expect(await files.stored(), isNull);
    });

    test('never goes back to something older', () async {
      await publish(_content({'version': 4}));
      expect(await fetch(5), isNull);
      expect(await files.stored(), isNull);
    });

    test('stays as it was when something is missing', () async {
      await publish(_content({'version': 2}));
      await fetch();
      await publish(_content({'version': 3})..remove('threads'));
      await expectLater(fetch(2), throwsA(anything));
      final moments = {...readContent()['moments']! as Map<String, Object?>};
      moments['days'] = {'01-01': 'PSA.23.1'};
      await publish(_content({'version': 3, 'moments': moments}));
      await expectLater(fetch(2), throwsFormatException);
      expect((await files.stored())!.version, 2);
      online.clear();
      await expectLater(fetch(2), throwsA(isA<HttpException>()));
    });

    test('brings the pictures that the app does not have', () async {
      final entry = {'sha256': photoName, 'bytes': photo.length};
      final photos = {
        ...readContent()['photos']! as Map<String, Object?>,
        'photos/new': entry,
      };
      await publish(_content({'version': 2, 'photos': photos}));
      // Not there yet, so the content has to wait too.
      await expectLater(fetch(), throwsA(isA<HttpException>()));
      expect(await files.stored(), isNull);

      online['/photos/$photoName.jpg'] = photo;
      asked.clear();
      final content = (await fetch())!;
      expect(asked, ['/content.pack', '/photos/$photoName.jpg']);
      final path = await files.pathOf(content.photos['photos/new']!);
      expect(File(path).readAsBytesSync(), photo);

      await files.tidy(content);
      expect(File(path).existsSync(), isTrue);
      await files.tidy(Content.fromJson(_content()));
      expect(File(path).existsSync(), isFalse);
    });

    test('a picture can not name a place of its own', () {
      expect(
        () => Photo.fromJson(const {'sha256': '../../user', 'bytes': 1}),
        throwsFormatException,
      );
    });
  });

  group('in the app', () {
    Map<String, Object?> renamed(int version) {
      final json = _content({'version': version, 'notice': _notice});
      final moments = {...json['moments']! as Map<String, Object?>};
      final topics = [...moments['topics']! as List<Object?>];
      topics[0] = {
        ...topics[0]! as Map<String, Object?>,
        'title': 'A new section',
      };
      return {
        ...json,
        'moments': {...moments, 'topics': topics},
      };
    }

    testWidgets('newer content appears while it is open', (tester) async {
      final files = _Online(online: renamed(1000));
      final device = FakeDevice();
      await pumpApp(
        tester,
        device: device,
        overrides: [contentFilesProvider.overrideWithValue(files)],
      );
      expect(find.text('A new section'), findsNothing);
      expect(files.fetched, 0);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(files.fetched, 1);
      expect(find.text('New verses'), findsOneWidget);
      expect(find.text('A new section', skipOffstage: false), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Close this notice'));
      await tester.pumpAndSettle();
      expect(find.text('New verses'), findsNothing);

      // Coming back soon does not ask again, but coming back later does.
      Future<void> comeBack(Duration later) async {
        device.time = device.time.add(later);
        for (final state in [
          AppLifecycleState.inactive,
          AppLifecycleState.hidden,
          AppLifecycleState.paused,
          AppLifecycleState.hidden,
          AppLifecycleState.inactive,
          AppLifecycleState.resumed,
        ]) {
          tester.binding.handleAppLifecycleStateChanged(state);
        }
        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();
      }

      await comeBack(const Duration(hours: 1));
      expect(files.fetched, 1);
      await comeBack(const Duration(hours: 6));
      expect(files.fetched, 2);
      expect(find.text('New verses'), findsNothing);
    });

    testWidgets('kept content is used unless the app has newer', (
      tester,
    ) async {
      for (final (version, shown) in [
        (1000, findsOneWidget),
        (0, findsNothing),
      ]) {
        final container = await pumpApp(
          tester,
          overrides: [
            contentFilesProvider.overrideWithValue(
              _Online(kept: renamed(version)),
            ),
          ],
        );
        expect(find.text('A new section', skipOffstage: false), shown);
        expect(container.read(momentsProvider).requireValue.topics, isNotEmpty);
        await tester.pump(const Duration(seconds: 5));
      }
    });

    testWidgets('broken content on the device changes nothing', (tester) async {
      await pumpApp(
        tester,
        overrides: [
          contentFilesProvider.overrideWithValue(
            _Online(kept: const {'version': 1000}),
          ),
        ],
      );
      expect(find.byType(CoverCard), findsWidgets);
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('a notice ends by itself', (tester) async {
      final device = FakeDevice();
      await pumpApp(
        tester,
        device: device,
        overrides: [
          contentFilesProvider.overrideWithValue(
            _Online(
              kept: _content({
                'version': 1000,
                'notice': {..._notice, 'until': device.time.toIso8601String()},
              }),
            ),
          ),
        ],
      );
      expect(find.text('New verses'), findsNothing);
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('ads and languages can be turned off', (tester) async {
      final container = await pumpApp(
        tester,
        overrides: [
          contentFilesProvider.overrideWithValue(
            _Online(
              kept: _content({
                'version': 1000,
                'off': ['ads', 'languages', 'something-later'],
              }),
            ),
          ),
        ],
      );
      expect(container.read(offProvider), {Feature.ads, Feature.languages});
      expect(container.read(languagesOfferedProvider), isFalse);
      await tester.pump(const Duration(seconds: 5));
    });
  });
}
