<h1 align="center">Bible Waves</h1>

<p align="center">
  <a href="https://github.com/dmadan86/bible/actions/workflows/ci.yml"><img alt="Tests" src="https://img.shields.io/github/actions/workflow/status/dmadan86/bible/ci.yml?branch=main&label=tests&style=flat-square&labelColor=1f2328" /></a>
  <a href="https://github.com/dmadan86/bible/actions/workflows/e2e.yml"><img alt="End to end" src="https://img.shields.io/github/actions/workflow/status/dmadan86/bible/e2e.yml?branch=main&label=e2e&style=flat-square&labelColor=1f2328" /></a>
  <a href="https://github.com/dmadan86/bible/actions/workflows/build.yml"><img alt="Builds" src="https://img.shields.io/github/actions/workflow/status/dmadan86/bible/build.yml?branch=main&label=builds&style=flat-square&labelColor=1f2328" /></a>
  <a href="https://github.com/dmadan86/bible/actions/workflows/security.yml"><img alt="Security" src="https://img.shields.io/github/actions/workflow/status/dmadan86/bible/security.yml?branch=main&label=security&style=flat-square&labelColor=1f2328" /></a>
  <a href="https://codecov.io/gh/dmadan86/bible"><img alt="Coverage" src="https://img.shields.io/codecov/c/github/dmadan86/bible?branch=main&label=coverage&style=flat-square&labelColor=1f2328" /></a>
  <a href="https://sonarcloud.io/summary/new_code?id=dmadan86_bible"><img alt="Quality gate" src="https://sonarcloud.io/api/project_badges/measure?project=dmadan86_bible&metric=alert_status" /></a>
  <a href="https://scorecard.dev/viewer/?uri=github.com/dmadan86/bible"><img alt="OpenSSF Scorecard" src="https://img.shields.io/ossf-scorecard/github.com/dmadan86/bible?label=openssf&style=flat-square&labelColor=1f2328" /></a>
</p>

<p align="center">One Flutter app for iPhone, iPad, Android, macOS and Windows.<br/>Dark by default, works offline, the whole Bible in the box.</p>

<p align="center">
  <img src="docs/images/home-amber.png" width="30%" alt="Home: a banner, recent chapters, psalms for the night, and chapters linked to the last one read" />
  <img src="docs/images/reader-amber.png" width="30%" alt="Psalm 23 in the reader, amber accent, with verse 4 selected" />
  <img src="docs/images/settings.png" width="30%" alt="Reading settings: scroll or swipe, text size, accent" />
</p>

> **Status: early development.** The app is not in any store yet. Home, reading, listening and Mine work. Write is an empty screen for now, and Plans is hidden.

## Why this app?

- **Made for reading at night.** True black background, one accent colour, type set for long passages.
- **Offline.** Three complete translations are inside the app. Reading needs no account and no connection.
- **Scroll or swipe.** Read the Bible as one long page, or turn it a chapter at a time.
- **Honest text.** Every verse is checked against a second, independent edition when the databases are built, and no wording or punctuation is changed.

## Features

What works today:

- A home screen with the chapters you are in the middle of, psalms for the night, and chapters linked to the last one you read.
- King James Version, World English Bible and Berean Standard Bible.
- Continuous scrolling or chapter swiping, chosen in settings.
- A chapter scrubber at the edge of the page.
- Poetry with hanging indents, psalm titles, section headings, and the divine name in small capitals.
- Highlight, bookmark or write a note on a verse. They follow you across translations. Bookmarks can have their own colour or emoji.
- Back up what you have made to a file, and restore it on any device.
- Reminders for a verse, and events for your calendar.
- Share a verse as text or as a picture.
- Text size from 14 to 28, on top of the system text size.
- Amber or green accent.
- Reopens where you stopped.
- A verse for every morning and evening on Home, and as a notification for those who want one, with special days such as Easter worked out on the device.
- Verses for 24 moments of life, such as working in tech, sickness, divorce, sadness and joy, many with words of Charles Spurgeon. `assets/content/moments.json` holds them, and `tool/moments/check_quotes.py` checks the quotes against his books.
- A tab bar on phones and a side rail on tablets and desktops.

Next: search, then plans. The milestones are in [the build brief](docs/BUILD_BRIEF.md).

## Your data

Your place, the chapters you have read, your highlights, bookmarks, notes and reminders, and your settings are stored on your device. You need no account, and the app has no analytics.

On phones and tablets the app shows ads from Google AdMob: one labelled card at the end of Home, at most twice a day and never in the first three days, and an ad that you can choose to watch to download the Supertonic voices. Ads are rated for everyone and not personalised, and the Android app does not ask for the advertising ID. Google does receive what it needs to send an ad, such as your IP address, but never what you read, mark or write. `lib/ads` holds all of it. A build has ads only with `--dart-define=AD_CARD_UNIT=<id> --dart-define=AD_REWARDED_UNIT=<id>`.

Listen can use voices that you choose to download. They come from GitHub and Hugging Face, are checked against a known checksum, and then speak on your device without a connection. `lib/voices/voice_pack.dart` lists them with their licences, and `tool/voices` holds the scripts that make their word list and samples.

Releases can send crash reports to [Sentry](https://sentry.io), and do so only after you turn that on in the reading settings. A report says where in the code the app stopped and on what kind of device. It leaves out the text of the error, since that could quote a note, and crashes outside the app's own Dart code are not reported at all. Builds without a `SENTRY_DSN` can't send anything, and that includes the ones made from this repository as it is: `flutter build <target> --dart-define=SENTRY_DSN=<address>` adds it.

## New content without a release

The verses for each day, the sections, the shelves and threads on Home and a notice can change without a new release. An app built with `--dart-define=CONTENT_URL=https://.../` looks there at most every six hours. It takes a pack only if it is signed with the key of Bible Waves, newer than what it has and complete; otherwise, and without a connection, it keeps what it has. A pack holds no code. It can turn ads and the list of other languages off, never anything on.

1. Change the files in `assets/content`. `online.json` holds the notice and what is turned off. A new cover photo goes into `assets/photos` under a name of its own.
2. `dart run tool/publish_content.dart <key file>` raises the version, runs the content tests, and signs the pack.
3. `bash tool/upload_content.sh` puts it online. Commit the changes, so that the next release starts from them.

The secret key is not in this repository. Whoever has it can change what readers see, and without it a new key needs a new release.

## The Bible text

| Translation | Verses | Licence |
| --- | --- | --- |
| King James Version | 31,102 | Public domain. In the United Kingdom, printing is governed by Crown letters patent. |
| World English Bible | 31,098 | Public domain. The name is a trademark of eBible.org. |
| Berean Standard Bible | 31,086 | Public domain. |

More languages can be downloaded in the app: 410 translations in 288 languages, 136 of them whole Bibles. All come from [eBible.org](https://ebible.org) and are in the public domain or under CC BY or CC BY-SA. Those for non-commercial use only, or that may not be changed, are left out. `tool/download_world.dart` fetches the sources, and `tool/build_world.dart` compares every chapter with the plain-text edition of eBible.org and only lists a translation in [`assets/bible/world.json`](assets/bible/world.json) when no words are missing. The app needs the address of the packed files when it is built: `--dart-define=TRANSLATIONS_URL=https://.../`. Without it, the button for more languages stays hidden.

The World English Bible and the Berean Standard Bible leave a few verses to footnotes, so their counts are lower. The sources come from [eBible.org](https://ebible.org). Addresses, dates and checksums are in [`assets/bible/manifest.json`](assets/bible/manifest.json). The fonts, Literata and IBM Plex Sans, are under the SIL Open Font License; see [`assets/fonts/SOURCES.md`](assets/fonts/SOURCES.md). The photos on the covers are free of copyright; see [`assets/photos/SOURCES.md`](assets/photos/SOURCES.md).

## Links between verses

"Because you read" uses the [cross references of OpenBible.info](https://www.openbible.info/labs/cross-references/), licensed under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Links with no positive votes are left out, and verses are stored under this app's own numbers. The links are ranked by reader votes: they are suggestions, not commentary. The address, date and checksum are in [`assets/links/manifest.json`](assets/links/manifest.json).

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
dart run tool/build_links_db.dart
```

The build stops if any verse differs from the second edition.

On Windows, the notification package needs Visual Studio 2022 with "Desktop development with C++" and the C++ ATL component.

### Tests

```sh
flutter analyze
flutter test
```

| Kind | Where | What it covers |
| --- | --- | --- |
| Unit | `test/` | USFM and link parsing, references, copying databases, saved progress |
| Content | `test/bible_content_test.dart`, `test/links_test.dart` | Every chapter of every bundled translation, every link, checksums, seed content |
| Widget | `test/home_test.dart`, `test/reader_test.dart`, `test/verse_actions_test.dart`, `test/app_shell_test.dart` | Home shelves, verse actions, both reading modes, picker, settings, large text, layout at each size |
| Performance | `test/performance_test.dart`, `integration_test/`, `e2e/performance.sh` | Work done per screen and query limits on every pull request; cold start, memory and frame times on an Android emulator |
| End to end | [`e2e/`](e2e/README.md) | The installed app on an Android phone, an Android tablet and an iPhone |

### Automation

| Workflow | What it does |
| --- | --- |
| CI | Format, analyze, all tests, coverage sent to Codecov, SonarQube Cloud scan |
| Build | Release builds for Windows, macOS, iOS and Android, unsigned |
| E2E | Maestro flows on emulators and a simulator, and performance on an emulator, on every push and nightly |
| Release | Started by hand from `main`: tests, builds and signs the Android app, and puts it on a testing track of Google Play |
| Release for iPhone | Started by hand from `main`: tests, builds and signs the app for iPhone and iPad, and can send it to TestFlight |
| Security | gitleaks, OSV, Trivy, zizmor and CodeQL |
| Scorecard | OpenSSF supply-chain checks |

### Releases

`gh workflow run release.yml -f track=internal` builds the app bundle and uploads it to internal testing as a draft. With `track=none`, the default, it only builds. It never publishes to production; a person does that in the Play Console.

The workflow runs in the GitHub environment `play-store`, which only `main` can use. The environment holds the upload key as `UPLOAD_KEYSTORE` (base64) and `UPLOAD_KEYSTORE_PASSWORD`. Google recognises the workflow by its identity, so there is no key for the Play account: the variables `PLAY_IDENTITY_PROVIDER` and `PLAY_SERVICE_ACCOUNT` name both sides. `TRANSLATIONS_URL`, `ADMOB_APP`, `AD_CARD_UNIT` and `AD_REWARDED_UNIT` are variables, and `SENTRY_DSN` is a secret. All other builds are signed with a debug key.

A build has ads only when it is given both units. `--dart-define=TEST_ADS=true` shows Google's test ads instead. Signing in by email is offered with `EMAIL_LOGIN=true`, once the account service has a mail service of its own.

`release-ios.yml` does the same for iPhone and iPad, in the environment `app-store`. It needs a key for App Store Connect with the role App Manager: the file as the secret `APP_STORE_KEY`, and the variables `APP_STORE_KEY_ID`, `APP_STORE_ISSUER` and `APPLE_TEAM`. Apple makes the certificate and signs in its cloud. Ads have their own variables there: `ADMOB_APP_IOS`, `AD_CARD_UNIT_IOS` and `AD_REWARDED_UNIT_IOS`.

`python tool/icon/build_icon.py` draws the icon and start screens of every platform, and `python tool/site/build_site.py` makes the web pages that the stores ask for, from the privacy policy in the app.

## How it's built

| Folder | Contents |
| --- | --- |
| `lib/account` | Signing in and the profile |
| `lib/backend` | The only code that knows the account service |
| `lib/bible` | Books, references and read-only access to the databases |
| `lib/content` | What was put together by hand, and how newer content arrives |
| `lib/device` | Notifications, calendar and share sheet of the system |
| `lib/home` | The home screen |
| `lib/links` | Links between verses |
| `lib/reader` | The reading screen |
| `lib/settings` | Saved settings |
| `lib/shell` | Tab bar and side rail |
| `lib/theme` | Colours and type, taken from the designs |
| `lib/user` | What the reader has done, in its own database |
| `tool` | Downloads the sources and builds the databases |
| `docs/design` | The designs, which decide how screens look |

Riverpod for state, go_router for navigation, SQLite with full-text search for the text.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md). Report security problems privately, as described in [SECURITY.md](SECURITY.md).

## Licence

No licence has been chosen for the source code yet, so all rights are reserved for now. The Bible texts and fonts keep their own terms, listed above.
