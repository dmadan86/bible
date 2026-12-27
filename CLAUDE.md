# Bible app

Read `docs/BUILD_BRIEF.md` in full before doing anything. It holds the product decision, the tech stack, the data sources and their licences, and the milestones.

Short version:

- Flutter app for iOS, Android, iPad, Android tablets, macOS and Windows. One codebase.
- Chosen design: Version B "Night watch". Anchor screen: `docs/design/B-Home.dc.html`. Previews in `docs/design/png/`.
- Design files win over the brief. Copy sizes and colours exactly from the inline styles.
- Bundle only public-domain or Creative Commons Bible text, downloaded by script, with an accurate licences screen.
- Work one milestone at a time (M0 to M6). Stop and show Madan at the end of each.
- Ask before anything that costs money, creates an account or publishes.
- Verify every package on pub.dev before adding it. Versions in the brief are from memory.
- Report real results of `flutter analyze` and `flutter test`. Do not claim a milestone is done without them.

Start with M0: run `flutter doctor`, report what is missing on this machine, then scaffold.
