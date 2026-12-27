# Contributing

1. Install the Flutter version in `.flutter-version` and run `flutter pub get`.
2. Read `docs/BUILD_BRIEF.md`. The files in `docs/design` decide how a screen looks.
3. Make your change with a test.
4. Run `dart format lib test tool`, `flutter analyze` and `flutter test`.
5. Open a pull request.

## Rules for the Bible text

- Never edit `assets/bible` by hand. Change the scripts in `tool` and rebuild.
- Never change the wording or punctuation of a translation.
- Add only texts that are in the public domain or under a Creative Commons licence, and record the source.

## Rules for dependencies

Check a package on pub.dev for its licence, maintenance and platform support before adding it, and note the licence in `pubspec.yaml`.
