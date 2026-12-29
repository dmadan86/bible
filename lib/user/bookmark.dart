import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';

/// Colours to choose from for a bookmark or a highlight. All of them stand out on the dark
/// backgrounds. By day they are darker.
enum MarkColor {
  /// Follows the accent chosen for the app.
  accent('Theme colour', null),
  red('Red', Color(0xFFF2777A)),
  orange('Orange', Color(0xFFF0935A)),
  yellow('Yellow', Color(0xFFF7E06E)),
  green('Green', Color(0xFF8FD694)),
  teal('Teal', Color(0xFF4FC4B5)),
  blue('Blue', Color(0xFF6FA8F5)),
  purple('Purple', Color(0xFFB58CF0)),
  pink('Pink', Color(0xFFF08CC0)),
  white('White', Color(0xFFECEAE4));

  const MarkColor(this.label, this._color);

  /// Those that are easy to tell apart behind text, with either accent.
  static const highlighters = [accent, teal, blue, purple, pink, red];

  /// Reads [stored]. Whatever this version doesn't know is the accent.
  static MarkColor parse(String? stored) =>
      values.asNameMap()[stored] ?? accent;

  final String label;
  final Color? _color;

  /// Null for the accent, which is what a mark has without a colour.
  String? get stored => this == accent ? null : name;

  Color on(AppColors colors) =>
      _color == null ? colors.accent : colors.ink(_color);

  /// Close enough to the background to read text on.
  Color behindText(AppColors colors) => switch (_color) {
    null => colors.accentTint,
    final color => Color.alphaBlend(
      color.withValues(alpha: 0.24),
      colors.background,
    ),
  };
}

/// How a bookmark looks: a colour, or an emoji in place of the icon.
@immutable
class BookmarkLook {
  const BookmarkLook.color(this.color) : emoji = null;

  const BookmarkLook._emoji(String this.emoji) : color = MarkColor.accent;

  static const plain = BookmarkLook.color(MarkColor.accent);

  /// The last character of [text], or null when there is nothing to show.
  static BookmarkLook? lastCharacterOf(String text) {
    final trimmed = text.trim().characters;
    // A character can join any number of code points. No real one is this long.
    if (trimmed.isEmpty || trimmed.last.length > 40) return null;
    return BookmarkLook._emoji(trimmed.last);
  }

  /// Reads [stored]. Whatever this version doesn't know is a plain bookmark.
  factory BookmarkLook.parse(String? stored) {
    if (stored == null) return plain;
    final color = MarkColor.values.asNameMap()[stored];
    if (color != null) return BookmarkLook.color(color);
    return stored.characters.length == 1
        ? lastCharacterOf(stored) ?? plain
        : plain;
  }

  final MarkColor color;
  final String? emoji;

  /// Colour names have several letters and an emoji is one character, so the two
  /// can't be mistaken for each other.
  String? get stored => emoji ?? (this == plain ? null : color.name);

  /// For screen readers, which know the names of emoji.
  String get label => emoji ?? color.label;

  @override
  bool operator ==(Object other) =>
      other is BookmarkLook && other.color == color && other.emoji == emoji;

  @override
  int get hashCode => Object.hash(color, emoji);
}
