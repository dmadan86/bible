<h1 align="center">A quiet Bible reader</h1>

<p align="center">
  <a href="https://github.com/dmadan86/bible/actions/workflows/ci.yml"><img alt="Tests" src="https://img.shields.io/github/actions/workflow/status/dmadan86/bible/ci.yml?branch=main&label=tests&style=flat-square&labelColor=1f2328" /></a>
  <a href="https://github.com/dmadan86/bible/actions/workflows/e2e.yml"><img alt="End to end" src="https://img.shields.io/github/actions/workflow/status/dmadan86/bible/e2e.yml?branch=main&label=e2e&style=flat-square&labelColor=1f2328" /></a>
  <a href="https://github.com/dmadan86/bible/actions/workflows/build.yml"><img alt="Builds" src="https://img.shields.io/github/actions/workflow/status/dmadan86/bible/build.yml?branch=main&label=builds&style=flat-square&labelColor=1f2328" /></a>
  <a href="https://github.com/dmadan86/bible/actions/workflows/security.yml"><img alt="Security" src="https://img.shields.io/github/actions/workflow/status/dmadan86/bible/security.yml?branch=main&label=security&style=flat-square&labelColor=1f2328" /></a>
  <a href="https://scorecard.dev/viewer/?uri=github.com/dmadan86/bible"><img alt="OpenSSF Scorecard" src="https://img.shields.io/ossf-scorecard/github.com/dmadan86/bible?label=openssf&style=flat-square&labelColor=1f2328" /></a>
</p>

<p align="center">One Flutter app for iPhone, iPad, Android, macOS and Windows.<br/>Dark by default, works offline, the whole Bible in the box.</p>

<p align="center">
  <img src="docs/images/reader-amber.png" width="30%" alt="Psalm 23 in the reader, amber accent, with verse 4 selected" />
  <img src="docs/images/chapters-green.png" width="30%" alt="Choosing a chapter of Psalms, green accent" />
  <img src="docs/images/settings.png" width="30%" alt="Reading settings: scroll or swipe, text size, accent" />
</p>

> **Status: early development.** The app has no final name yet and is not in any store. Reading works. Home, Listen, Plans, Mine and Write are empty screens for now.

## Why this app?

- **Made for reading at night.** True black background, one accent colour, type set for long passages.
- **Offline.** Three complete translations are inside the app. Reading needs no account and no connection.
- **Scroll or swipe.** Read the Bible as one long page, or turn it a chapter at a time.
- **Honest text.** Every verse is checked against a second, independent edition when the databases are built, and no wording or punctuation is changed.

## Features

What works today:

- King James Version, World English Bible and Berean Standard Bible.
- Continuous scrolling or chapter swiping, chosen in settings.
- A chapter scrubber at the edge of the page.
- Poetry with hanging indents, psalm titles, section headings, and the divine name in small capitals.
- Text size from 14 to 28, on top of the system text size.
- Amber or green accent.
- Reopens where you stopped.
- A tab bar on phones and a side rail on tablets and desktops.

Next: the home screen, highlights and notes, search, then plans. The milestones are in [the build brief](docs/BUILD_BRIEF.md).

## Your data

Your place and settings are stored on your device. The app has no accounts, analytics, ads or network calls.

## The Bible text

| Translation | Verses | Licence |
| --- | --- | --- |
| King James Version | 31,102 | Public domain. In the United Kingdom, printing is governed by Crown letters patent. |
| World English Bible | 31,098 | Public domain. The name is a trademark of eBible.org. |
| Berean Standard Bible | 31,086 | Public domain. |

The World English Bible and the Berean Standard Bible leave a few verses to footnotes, so their counts are lower. The sources come from [eBible.org](https://ebible.org). Addresses, dates and checksums are in [`assets/bible/manifest.json`](assets/bible/manifest.json). The fonts, Literata and IBM Plex Sans, are under the SIL Open Font License; see [`assets/fonts/SOURCES.md`](assets/fonts/SOURCES.md).

## For developers

### Quick start

You need Flutter 3.50.4.

```sh
flutter pub get
flutter run
```

The databases are committed, so there is nothing to download first. To rebuild them:

```sh
dart run tool/download_sources.dart
dart run tool/build_bible_db.dart
```

The build stops if any verse differs from the second edition.

### Tests

```sh
flutter analyze
flutter test
```

| Kind | Where | What it covers |
| --- | --- | --- |
| Unit | `test/` | USFM parsing, references, copying databases |
| Content | `test/bible_content_test.dart` | Every chapter of every bundled translation, checksums, seed content |
| Widget | `test/reader_test.dart`, `test/app_shell_test.dart` | Both reading modes, picker, settings, large text, layout at each size |
| End to end | [`e2e/`](e2e/README.md) | The installed app on an Android phone, an Android tablet and an iPhone |

### Automation

| Workflow | What it does |
| --- | --- |
| CI | Format, analyze, all tests, coverage |
| Build | Release builds for Windows, macOS, iOS and Android, unsigned |
| E2E | Maestro flows on emulators and a simulator, on every push and nightly |
| Security | gitleaks, OSV, Trivy, zizmor and CodeQL |
| Scorecard | OpenSSF supply-chain checks |

## How it's built

| Folder | Contents |
| --- | --- |
| `lib/bible` | Books, references and read-only access to the databases |
| `lib/reader` | The reading screen |
| `lib/settings` | Saved settings |
| `lib/shell` | Tab bar and side rail |
| `lib/theme` | Colours and type, taken from the designs |
| `tool` | Downloads the sources and builds the databases |
| `docs/design` | The designs, which decide how screens look |

Riverpod for state, go_router for navigation, SQLite with full-text search for the text.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md). Report security problems privately, as described in [SECURITY.md](SECURITY.md).

## Licence

No licence has been chosen for the source code yet, so all rights are reserved for now. The Bible texts and fonts keep their own terms, listed above.
