import 'breakpoints.dart';

/// Main navigation entries. Icon shapes are copied from docs/design.
enum Destination {
  home('Home', '/home', '<path d="M4 11l8-7 8 7v9h-5v-6H9v6H4z"/>'),
  read(
    'Read',
    '/read',
    '<path d="M4 5c3-1 5-1 8 1 3-2 5-2 8-1v14c-3-1-5-1-8 1-3-2-5-2-8-1z"/>'
        '<path d="M12 6v14"/>',
  ),
  write(
    'Write',
    '/write',
    '<path d="M4 20h4l10-10-4-4L4 16z"/><path d="M13 7l4 4"/>',
  ),
  listen(
    'Listen',
    '/listen',
    '<path d="M4 14v-2a8 8 0 0116 0v2"/>'
        '<rect x="3" y="14" width="4" height="6" rx="1.5"/>'
        '<rect x="17" y="14" width="4" height="6" rx="1.5"/>',
  ),
  plans('Plans', '/plans', '<path d="M5 6h14M5 12h14M5 18h9"/>'),
  mine(
    'Mine',
    '/mine',
    '<circle cx="12" cy="8" r="4"/><path d="M4 21a8 8 0 0116 0"/>',
  );

  const Destination(this.label, this.path, this._shapes);

  final String label;
  final String path;
  final String _shapes;

  String get svg =>
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" '
      'stroke="#fff" stroke-width="2" stroke-linecap="round" '
      'stroke-linejoin="round">$_shapes</svg>';

  /// Write needs the wide working pane, so only the expanded layout lists it.
  /// Plans stays out of sight until it has something to show.
  static List<Destination> visibleOn(ScreenSize size) => [
    for (final destination in values)
      if (destination != plans &&
          (destination != write || size == ScreenSize.expanded))
        destination,
  ];
}
