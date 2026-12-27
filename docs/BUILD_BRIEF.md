# Bible app: build brief

Written 28 Dec 2026 for a Claude Code session on Madan's desktop. Read this whole file before writing code. Nothing in it has been built or run yet; it is a plan plus a design reference.

## 1. What we are building

A Bible app for iPhone, Android phones, iPad, Android tablets, Windows and macOS, from one codebase.

Product position (from the competitor research): a calm, reading-first Bible with study depth one tap away. The chosen design is **Version B, "Night watch"**, and the chosen anchor screen is **B · Phone · Home**: a dark home dashboard of typographic covers arranged in shelves.

Working app name: not decided. Use `[APP NAME]` in UI strings and `bible_app` as the package name until Madan gives one. Ask him for the name and the bundle identifier before any store setup.

## 2. Design reference

Everything in `docs/design/` is the source of truth for look and layout.

- `B-Home.dc.html`: the Home dashboard. **Build this first.**
- `B-Phone.dc.html`: the reading screen.
- `B-Tablet.dc.html`: reading plus the "thread" view (two panes).
- `B-Desktop.dc.html`: reader beside a study writer (three columns).
- `B-Home-Green.dc.html`, `B-Phone-Green.dc.html`: the same screens with a green accent, kept as an alternate theme.
- `png/`: rendered previews of the same screens.

How to read a `.dc.html` file: the layout is the markup inside `<x-dc>`. Every size, colour and spacing is an inline `style`, in CSS pixels, which map 1:1 to Flutter logical pixels. `{{ name }}` holes are filled from the `renderVals()` function in the `<script>` at the bottom; the arrays there (`s1` to `s4`, `nodes`) are the sample data. Copy numeric values exactly. Do not round them to a 4 or 8 grid.

All copy in the designs is sample content: plan times, journal text, "Top 10 in India" order, reading progress.

### Design tokens (amber theme, the default)

| Token | Value | Use |
| --- | --- | --- |
| background | `#000000` | app background, tab bar |
| surface | `#1C1D20` | chips, round buttons, audio bar, verse action bar |
| surface-2 | `#0E0F11` | side panes on tablet and desktop |
| hairline | `#26272B` | dividers, tab bar top border |
| text | `#ECEAE4` | primary text |
| text-dim | `#C4C1B8` | unselected verses |
| text-muted | `#A3A199` | labels, meta, inactive tabs |
| accent | `#F2B544` | active tab, selected verse number, primary buttons |
| on-accent | `#1A1300` | text and icons on accent |
| accent-tint | `#2A2110` | selected verse background |

Cover colours by section of the Bible (background / text): Poetry `#F2B544` / `#1A1300`, Gospel `#8E2B2B` / `#FBEDE2`, Prophet `#1F5E5A` / `#E6F3EF`, Letter `#2F3E8C` / `#E8ECFB`. Law, History, Acts and Revelation have no colour yet: propose four more that differ in lightness as well as hue, and show Madan before using them.

Green alternate theme: accent `#7CCB5B`, on-accent `#0B1A06`, accent-tint `#18250F`, background `#0E0E0E` with a soft radial glow `#1C3511` at the top centre. Poetry covers use the accent colour, so they turn green in this theme.

Implement colours as a `ThemeExtension` so the accent can be switched without touching widgets.

### Type

- Scripture, titles, cover lettering: **Literata** (weights 400, 500, 600).
- Interface: **IBM Plex Sans** (400, 500, 600).
- Both are SIL Open Font Licence. Bundle the font files in the app; do not fetch them at runtime.

### Components to build once and reuse

1. **Cover card**, 124 × 176, radius 6. Top: section label, 9.5 px, weight 600, letter-spacing 0.14 em. Bottom: big lettering in Literata 600 (64 px for up to 3 characters, 38 px for 4 to 5, 27 px for longer), then a 1.5 px rule and an 11 px caption. Under the card: a tag chip (surface, radius 6, 12.5 px) and a 12 px muted meta line. The ranked variant shows `NO. n` at top right.
2. **Shelf**: optional 14 px muted eyebrow, 20 px weight-600 title, optional chevron, then a horizontal list with 20 px leading padding and 12 px gaps. The third card is deliberately cut off by the screen edge.
3. **Hero banner**: 330 × 204, radius 14, horizontally paged, next banner peeking.
4. **Tab bar**: Home, Read, Listen, Plans, Mine. Bottom bar on phones, a 76 px rail on tablet and desktop. The desktop design shows Write in the rail in place of Plans; on desktop, show all six (Home, Read, Write, Listen, Plans, Mine) and confirm with Madan.
5. **Verse line block**: verse number in a hanging 18 px column, text broken into poetic lines, turnover lines indented. Unselected verses use text-dim; the selected verse gets accent-tint, radius 10.
6. **Verse action bar**: eight icon buttons in one row: highlight, note, compare, study, bookmark, remind, add to calendar, share. Madan asked for bookmark, calendar, reminder, notes and share by name; none of them may be dropped.
7. **Chapter scrubber**: thin vertical track on the right edge with first and last chapter numbers and a dot for the current position.
8. **Thread timeline**: vertical line with one node per passage, current passage enlarged and filled.

Accessibility is part of the design: every icon button needs a semantic label, touch targets are at least 44 × 44, text must respect the system text-scale setting, and contrast must stay at 4.5:1 or better.

## 3. Tech stack

- **Flutter**, latest stable. It was 3.50 in November 2026; run `flutter --version` and use whatever stable is current. Impeller has been the default renderer on desktop since 3.47.
- **Dart** with sound null safety and strict lints (`flutter_lints` or stricter).
- **SQLite** on device, through `drift` with a SQLite build that includes FTS5.
- State: Riverpod. Routing: `go_router`. These are suggestions; if you prefer others, say why first.
- Reminders: local notifications. Calendar: write to the system calendar. Share: system share sheet, plus an image card of the verse.
- Updates: Shorebird code push for Dart-only fixes, added at the packaging milestone.

Package names and versions in this brief come from memory. **Check each one on pub.dev before adding it**: confirm it is maintained, supports all five targets, and note its licence.

Performance targets, to be measured, not assumed: cold start under 2 seconds on a mid-range Android phone, no dropped frames when scrolling Home or a long chapter, and resident memory reported in the milestone notes for phone and desktop.

## 4. Content and licences

Only bundle text we are allowed to bundle.

| Content | Source | Licence | When |
| --- | --- | --- | --- |
| King James Version | eBible.org | Public domain (Crown rights apply inside the UK; flag this to Madan) | v1 |
| World English Bible | eBible.org (`engwebp`) | Public domain; the name is a trademark of eBible.org | v1 |
| Berean Standard Bible | eBible.org (`engbsb`) | Public domain | v1 |
| Cross-references | OpenBible.info, about 340,000 rows | CC BY, attribution required | v1 |
| Hebrew and Greek tagged text, lexicons | STEPBible-Data on GitHub | CC BY 4.0, attribution required | later |
| Hindi, Tamil, Telugu and others | Indian Revised Version, eBible.org or VachanOnline | CC BY-SA 4.0 | later |
| NIV, ESV, NLT and other modern versions | API.Bible or YouVersion Platform | Licensed, online only, terms differ for commercial use | later, needs Madan's decision |

Rules:

- Download sources with a script in `tool/`, never by hand, and record the URL, date and checksum of each file.
- Do not alter the wording or punctuation of any translation.
- Build an in-app "Sources and licences" screen from a single manifest, and keep it accurate.
- Re-read each licence at its source before shipping. This table is a summary, not legal advice.

### Text pipeline

Write `tool/build_bible_db.dart` that converts USFM into one SQLite file per translation:

- `books(id, usfm_code, name, section, chapter_count)`
- `verses(book_id, chapter, verse, text, lines_json)`
- `verses_fts` (FTS5 over `text`)

`lines_json` holds the poetic line breaks used by the verse line block. Take them from USFM poetry markers (`\q1`, `\q2`) where the source has them. The World English Bible has them. **Open question:** the KJV source may be marked as prose; if so, propose a rule to Madan (for example, break poetry books at colons and semicolons) and show ten sample verses before applying it.

Ship one translation inside the app and make the others downloadable.

### User data

Tables: `bookmarks`, `highlights`, `notes`, `reading_progress`, `reminders`, `plans`, `plan_days`. Anchor every record to book, chapter and verse, **not** to a translation, so notes and highlights follow the reader across versions. Give every row a UUID, `updated_at`, `deleted_at` and `device_id` now, so sync can be added later without a migration.

### Home shelves

- **Pick up where you left off**: from `reading_progress`, most recent first.
- **Curated shelf** (for example "Psalms for the night"): from `assets/content/collections.json`.
- **Because you read X**: cross-references of the last chapter read, grouped by target chapter and ranked by vote count.
- **Top 10 in India this week**: needs real aggregate data from a server. Build the shelf behind a feature flag and leave it **off**. Do not ship an invented ranking.
- **Hero banner**: from `assets/content/threads.json`.

Seed files for both are in `assets/content/`.

## 5. Layout by screen size

| Width | Navigation | Layout |
| --- | --- | --- |
| under 600 | bottom tab bar | single column |
| 600 to 1099 | 76 px rail | reader plus one side pane (448 px) |
| 1100 and up | 76 px rail | reader (about 470 px) plus a wide working pane |

On desktop, add keyboard navigation: arrow keys move between verses, Enter adds the selected verse to the study document, Ctrl or Cmd K opens search.

## 6. Out of scope for the first version

Accounts and sync, AI answers, audio, licensed modern translations, the study writer's export, payments. Leave clean seams for them; do not build them.

## 7. Milestones

Stop at the end of each milestone, show Madan what works, and wait for his go-ahead.

- **M0 · Scaffold.** Run `flutter doctor` and report what is missing on this machine. Create the project for iOS, Android, macOS and Windows. Theme, fonts, lints, a CI workflow that runs analyze and tests. Empty five-tab shell.
- **M1 · Text.** Download script, USFM to SQLite pipeline with tests, reading screen for any book and chapter with the verse line block and scrubber.
- **M2 · Home.** Cover card, shelf, hero banner, the three live shelves. Match `B-Home.dc.html` side by side with `png/B-Home.png`.
- **M3 · Verse actions.** Highlight, note, bookmark, share (text and image card), reminder, add to calendar.
- **M4 · Search and threads.** Full-text search, cross-reference import, thread view.
- **M5 · Large screens.** Tablet and desktop layouts, keyboard navigation.
- **M6 · Packaging.** Icons, store metadata drafts, release builds for each platform, Shorebird, sources-and-licences screen. Building for Windows needs a Windows machine and for iOS or macOS a Mac: say which targets this machine can produce.

## 8. Working rules

- Ask before anything that costs money, creates an account, publishes, or touches a store.
- Never commit keys or signing files.
- Run `flutter analyze` and `flutter test` before saying a milestone is done, and report the actual results.
- Widget tests for the cover card, shelf and verse line block; unit tests for the USFM parser and reference parsing.
- If the design and this brief disagree, the design files win. If something is missing from both, ask rather than invent.

## 9. Decisions still open for Madan

1. App name and bundle identifier.
2. Amber or green as the default accent.
3. Line-break rule for KJV poetry.
4. Which translation ships inside the app.
5. First audience, first market and languages, and tradition (Protestant, Catholic or both).
6. Backend choice for sync, when that milestone comes.

## 10. Where the thinking came from

- Competitor research and product direction: https://claude.ai/artifact/LpaoCHGqMHF7MY8CD6oPq7
- Design canvas with all versions: https://claude.ai/artifact/UmXKXWzYCu21ULSLFagwcd
