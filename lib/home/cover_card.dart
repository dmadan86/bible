import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../bible/book.dart';
import '../bible/reference.dart';
import '../content/content_providers.dart';
import '../theme/app_colors.dart';
import '../theme/app_type.dart';
import '../theme/cover_colors.dart';

/// What is printed on and under a cover.
@immutable
class Cover {
  const Cover({
    required this.place,
    required this.label,
    required this.lettering,
    required this.caption,
    required this.tag,
    required this.meta,
    this.rank,
    this.photo,
    this._openAt,
  });

  /// The plain cover of a chapter: a psalm shows its number, any other chapter
  /// the name of its book.
  factory Cover.chapter(
    Reference place, {
    required String tag,
    required String meta,
    Reference? openAt,
  }) {
    final isPsalm = place.book == Book.psalms;
    return Cover(
      place: place,
      label: place.book.section.name.toUpperCase(),
      lettering: isPsalm ? '${place.chapter}' : place.book.title,
      caption: isPsalm ? place.book.title : 'Chapter ${place.chapter}',
      tag: tag,
      meta: meta,
      photo: photoOf(place.book),
      openAt: openAt,
    );
  }

  /// The picture on the cover of [book].
  static String photoOf(Book book) => 'covers/${book.name}';

  final Reference place;
  final String label;
  final String lettering;
  final String caption;
  final String tag;
  final String meta;
  final int? rank;

  /// A picture in place of plain cloth, such as `photos/stars`.
  final String? photo;
  final Reference? _openAt;

  /// Where the reader opens: the chapter, or one verse of it.
  Reference get openAt => _openAt ?? place;

  /// Everything on the cover, for screen readers, without repeats.
  String get description => {
    if (rank != null) 'Number $rank',
    place.title,
    if (caption != 'Chapter ${place.chapter}' && caption != place.book.title)
      caption,
    tag,
    meta,
  }.join(', ');
}

/// A typographic book cover with a tag and a line of detail under it.
class CoverCard extends StatelessWidget {
  const CoverCard({required this.cover, required this.onTap, super.key});

  static const width = 124.0;
  static const _height = 176.0;

  /// The whole card grows with the system text size, up to this much. Beyond
  /// it only the text under the cover does.
  static const _maxScale = 1.6;

  static double scaleOf(BuildContext context) => clampDouble(
    MediaQuery.textScalerOf(context).scale(16) / 16,
    1,
    _maxScale,
  );

  final Cover cover;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final scale = scaleOf(context);
    return Semantics(
      button: true,
      label: cover.description,
      excludeSemantics: true,
      onTap: onTap,
      child: SizedBox(
        width: width * scale,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8,
            children: [
              CoverFace(
                section: cover.place.book.section,
                label: cover.label,
                lettering: cover.lettering,
                caption: cover.caption,
                rank: cover.rank,
                photo: cover.photo,
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  cover.tag,
                  style: AppType.sans(
                    size: 12.5,
                    weight: FontWeight.w500,
                    color: colors.text,
                  ),
                ),
              ),
              Text(
                cover.meta,
                style: AppType.sans(size: 12, color: colors.textMuted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The cover itself, laid out at its design size and grown with the card.
class CoverFace extends ConsumerWidget {
  const CoverFace({
    required this.section,
    required this.lettering,
    required this.caption,
    this.label = '',
    this.rank,
    this.photo,
    super.key,
  });

  final Section section;
  final String label;
  final String lettering;
  final String caption;
  final int? rank;
  final String? photo;

  static double _letteringSize(String text) => switch (text.length) {
    <= 3 => 64,
    <= 5 => 38,
    _ => 27,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final path = ref.watch(
      contentProvider.select((content) => content.value?.photoPaths[photo]),
    );
    final cloth = photo == null
        ? CoverColors.of(section, AppColors.of(context))
        : CoverColors.onPhoto;
    final scale = CoverCard.scaleOf(context);
    final small = AppType.sans(
      size: 9.5,
      weight: FontWeight.w600,
      letterSpacing: 9.5 * 0.14,
      color: cloth.foreground,
    );
    final size = _letteringSize(lettering);
    return SizedBox(
      width: CoverCard.width * scale,
      height: CoverCard._height * scale,
      child: FittedBox(
        child: MediaQuery.withNoTextScaling(
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: cloth.background,
              borderRadius: BorderRadius.circular(6),
              image: photo == null
                  ? null
                  : DecorationImage(
                      // No larger in memory than on the screen.
                      image: ResizeImage(
                        path == null
                            ? AssetImage('assets/$photo.jpg')
                            : FileImage(File(path)) as ImageProvider,
                        height:
                            (CoverCard._height *
                                    scale *
                                    MediaQuery.devicePixelRatioOf(context))
                                .ceil(),
                      ),
                      fit: BoxFit.cover,
                    ),
            ),
            child: Container(
              width: CoverCard.width,
              height: CoverCard._height,
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
              // The shade lies on the photo, and under the lettering.
              decoration: BoxDecoration(
                gradient: photo == null
                    ? null
                    : label.isEmpty && rank == null
                    ? CoverColors.photoShadeBelow
                    : CoverColors.photoShade,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(label, style: small),
                      if (rank case final rank?)
                        Text('NO. $rank', style: small),
                    ],
                  ),
                  const Spacer(),
                  // Long names such as 1 Thessalonians shrink to the cover's width.
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.bottomLeft,
                    child: Text(
                      lettering.replaceFirst(' of ', ' of\n'),
                      style: AppType.serif(
                        size: size,
                        weight: FontWeight.w600,
                        height: 0.95,
                        letterSpacing: size * -0.01,
                        color: cloth.foreground,
                      ),
                    ),
                  ),
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(top: 6),
                    padding: const EdgeInsets.only(top: 6),
                    decoration: BoxDecoration(
                      border: Border(
                        top: BorderSide(color: cloth.foreground, width: 1.5),
                      ),
                    ),
                    child: Text(
                      caption,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppType.sans(
                        size: 11,
                        weight: FontWeight.w500,
                        color: cloth.foreground,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
