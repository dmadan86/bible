import 'dart:convert';
import 'dart:typed_data';

import 'package:bible_app/bible/book.dart';
import 'package:bible_app/bible/reference.dart';
import 'package:bible_app/shell/navigation_item.dart';
import 'package:bible_app/user/backup.dart';
import 'package:bible_app/user/bookmark.dart';
import 'package:bible_app/user/reminders.dart';
import 'package:bible_app/user/user_database.dart';
import 'package:bible_app/user/verse_marks.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_device.dart';
import 'support/pump_app.dart';

const john = Reference(Book.john, 3, 16);
const psalm = Reference(Book.psalms, 23, 4);
const genesis = Reference(Book.genesis, 1, 1);
const red = BookmarkLook.color(MarkColor.red);
final prayer = BookmarkLook.lastCharacterOf('🙏')!;

UserDatabase memory() {
  final user = UserDatabase.memory();
  addTearDown(user.close);
  return user;
}

/// Through the file format and back.
Backup copy(UserDatabase user) =>
    Backup.decode(user.backup().encode(DateTime.now()));

Uint8List file(Map<String, Object?> json) => utf8.encode(jsonEncode(json));

void main() {
  test('everything comes back on another device, dates included', () {
    final old = memory()
      ..setHighlight(genesis, MarkColor.accent)
      ..setHighlight(psalm, MarkColor.teal)
      ..setBookmark(psalm, red)
      ..setBookmark(john, prayer)
      ..setNote(john, 'Naïve “quotes”\nand a second line 🙏')
      ..recordProgress(psalm);
    final fresh = memory();
    expect(fresh.restore(copy(old)), 5);
    expect(fresh.marks(), old.marks());
    expect(fresh.recentProgress(), [psalm]);
    // A second time there is nothing left to add.
    expect(fresh.restore(copy(old)), 0);
  });

  test('what was deleted is not in the file', () {
    final user = memory()
      ..setNote(john, 'private')
      ..setNote(john, '');
    final text = utf8.decode(user.backup().encode(DateTime.now()));
    expect(text, isNot(contains('private')));
    expect(text, isNot(contains('JHN')));
  });

  test('restoring brings back what was deleted and removes nothing', () {
    final user = memory()..setBookmark(john, red);
    final backup = copy(user);
    user
      ..removeBookmark(john)
      ..setNote(psalm, 'written since');
    expect(user.restore(backup), 1);
    expect(user.marks()[john]!.bookmark, red);
    expect(user.marks()[psalm]!.note, 'written since');
  });

  test('of two versions the one changed last stays', () {
    final user = memory()..setNote(john, 'first');
    final before = copy(user);
    user.setNote(john, 'second');
    final after = copy(user);
    expect(user.restore(before), 0);
    expect(user.marks()[john]!.note, 'second');

    final other = memory()..restore(before);
    expect(other.marks()[john]!.note, 'first');
    expect(other.restore(after), 1);
    expect(other.marks()[john]!.note, 'second');
  });

  test('refuses other files, and those of a later version', () {
    for (final bytes in [
      utf8.encode('hello'),
      Uint8List.fromList([0xff, 0xfe, 0x00]),
      Uint8List(0),
      file({'format': 'something else', 'version': 1}),
      utf8.encode('[]'),
    ]) {
      expect(() => Backup.decode(bytes), throwsFormatException);
    }
    expect(
      () => Backup.decode(file({'format': 'bible_app backup', 'version': 2})),
      throwsA(isA<NewerBackupException>()),
    );
  });

  test('leaves out entries that make no sense', () {
    Map<String, Object?> row(String place, {Object? added = 1, Object? look}) =>
        {'place': place, 'added': added, 'changed': 1, 'look': ?look};
    final backup = Backup.decode(
      file({
        'format': 'bible_app backup',
        'version': 1,
        'bookmarks': [
          row('JHN.3.16', look: 'not a colour'),
          row('JHN.99.1'),
          row('PSA.119.177'),
          row('PSA.23'),
          row('XXX.1.1'),
          row('GEN.1.1', added: 'yesterday'),
          row('GEN.1.2', added: -5),
          row('GEN.1.3', added: 9007199254740991),
          'nonsense',
          null,
        ],
        'notes': [row('JHN.3.16')],
        'highlights': 'nonsense',
        'reminders': [
          {'place': 'JHN.3.16', 'at': 'soon'},
        ],
      }),
    );
    expect(backup.bookmarks.single.place, john);
    expect(backup.bookmarks.single.value, isNull);
    expect(backup.notes, isEmpty);
    expect(backup.highlights, isEmpty);
    expect(backup.reminders, isEmpty);
  });

  test('a clock that ran ahead does not win for ever', () {
    final far = DateTime(2200).millisecondsSinceEpoch;
    final user = memory()
      ..restore(
        Backup(
          notes: [SavedMark(john, added: far, changed: far, value: 'old')],
        ),
      );
    expect(user.marks()[john]!.notedAt!.year, lessThan(2200));
    final backup = user.backup();
    user.setNote(john, 'new');
    expect(user.restore(backup), 0);
    expect(user.marks()[john]!.note, 'new');
  });

  Future<void> openBackup(WidgetTester tester) async {
    await tester.tap(find.widgetWithText(NavigationItem, 'Mine'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Backup and restore'));
    await tester.tap(find.text('Backup and restore'));
    await tester.pumpAndSettle();
  }

  Future<void> press(WidgetTester tester, String label) async {
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  testWidgets('saves a file and restores it, reminders included', (
    tester,
  ) async {
    final user = memory()
      ..setBookmark(john, prayer)
      ..setNote(psalm, 'He becomes thou')
      ..addReminder(john, DateTime.now().add(const Duration(days: 2)));
    final device = FakeDevice();
    await pumpApp(tester, user: user, device: device);
    await openBackup(tester);
    expect(find.text('No backup made on this device yet.'), findsOneWidget);
    await press(tester, 'Save a backup');
    expect(find.text('Backup saved.'), findsOneWidget);
    expect(
      device.files.keys.single,
      matches(r'^bible-backup-\d{4}-\d\d-\d\d\.json$'),
    );

    final other = FakeDevice()..files.addAll(device.files);
    final container = await pumpApp(tester, user: memory(), device: other);
    await openBackup(tester);
    await press(tester, 'Restore from a backup');
    expect(find.text('Brought back 2 marks and 1 reminder.'), findsOneWidget);
    expect(container.read(marksProvider)[john]!.bookmark, prayer);
    expect(find.bySemanticsLabel('Notes, 1'), findsOneWidget);
    expect(container.read(remindersProvider).single.verse, john);
    expect(other.scheduled.values.single, contains('For God so loved'));
  });

  testWidgets('a file with endless reminders sets no more than a phone holds', (
    tester,
  ) async {
    final user = memory();
    for (var i = 0; i < 90; i++) {
      user.addReminder(john, DateTime.now().add(Duration(days: 100 - i)));
    }
    final device = FakeDevice();
    await pumpApp(tester, user: user, device: device);
    await openBackup(tester);
    await press(tester, 'Save a backup');

    final other = FakeDevice()..files.addAll(device.files);
    final container = await pumpApp(tester, user: memory(), device: other);
    await openBackup(tester);
    await press(tester, 'Restore from a backup');
    final set = container.read(remindersProvider);
    expect(set, hasLength(64));
    // The soonest ones.
    expect(set.last.at.difference(DateTime.now()).inDays, lessThan(75));
  });

  testWidgets('says what went wrong', (tester) async {
    final device = FakeDevice(failing: true);
    await pumpApp(tester, device: device);
    await openBackup(tester);
    await press(tester, 'Save a backup');
    expect(find.text("The backup couldn't be saved."), findsOneWidget);
    device.files['holiday.jpg'] = Uint8List.fromList([0xff, 0xd8, 0xff]);
    await tester.ensureVisible(find.text('Backup and restore'));
    await tester.tap(find.text('Backup and restore'));
    await tester.pumpAndSettle();
    await press(tester, 'Restore from a backup');
    expect(find.text("That file isn't a backup of this app."), findsOneWidget);
  });
}
