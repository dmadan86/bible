import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../bible/reference.dart';
import '../device/frame_log.dart';
import 'user_database.dart';

/// Chapters the reader is in the middle of, last read first.
class ReadingProgress extends Notifier<List<Reference>> {
  @override
  List<Reference> build() => ref.watch(userDatabaseProvider).recentProgress();

  void record(Reference place) {
    final database = ref.read(userDatabaseProvider);
    FrameLog.time('save', () => database.recordProgress(place));
    FrameLog.time('recent', () => state = database.recentProgress());
  }
}

final readingProgressProvider =
    NotifierProvider<ReadingProgress, List<Reference>>(ReadingProgress.new);
