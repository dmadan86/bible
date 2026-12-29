# End-to-end tests

[Maestro](https://maestro.mobile.dev) flows that drive the installed app.

| Flow | What it proves |
| --- | --- |
| `tabs` | Every tab opens |
| `select-verse` | A verse can be selected and cleared |
| `choose-chapter` | The picker opens a chapter in another translation |
| `scroll-on` | Scrolling runs on into the next chapter |
| `another-language` | A Bible in Spanish downloads, opens and stays after a restart. Needs a build with `--dart-define=TRANSLATIONS_URL=...` |
| `open-book` | A book listed on Home opens its chapters, and a chapter opens in the reader |
| `settings-survive-restart` | Swipe mode, text size and place are kept after a restart |

With an emulator or simulator running:

```sh
flutter build apk --release
bash e2e/run.sh android build/app/outputs/flutter-apk/app-release.apk

flutter build ios --simulator --debug
bash e2e/run.sh ios build/ios/iphonesimulator/Runner.app
```

The script downloads a pinned, checksummed Maestro if it is not installed. Reports go to `e2e-report/`.
