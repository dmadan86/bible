import 'dart:io';

import 'package:integration_test/integration_test_driver.dart';

/// Writes the frame times as JSON and as a table, and fails when building
/// frames has become slow.
///
/// Only building is judged. An emulator on a server draws without a graphics
/// chip, so its drawing times say nothing about a phone.
Future<void> main() => integrationDriver(
  responseDataCallback: (data) async {
    await writeResponseData(data, testOutputFilename: 'performance');
    // A frame at 60 Hz has 16.7 ms for building and drawing together.
    const limit = 16.0;
    final table = StringBuffer()
      ..writeln(
        '| Scrolling | Frames | Build, typical | Build, 90th | Build, worst | Draw, 90th | Yardstick |',
      )
      ..writeln('| --- | --- | --- | --- | --- | --- | --- |');
    final slow = <String>[];
    for (final (key, name) in [('home', 'Home'), ('reader', 'Psalm 119')]) {
      final times = data![key] as Map<String, dynamic>;
      String ms(String field) =>
          '${(times[field] as num).toStringAsFixed(1)} ms';
      table.writeln(
        '| $name | ${times['frame_count']} '
        '| ${ms('average_frame_build_time_millis')} '
        '| ${ms('90th_percentile_frame_build_time_millis')} '
        '| ${ms('worst_frame_build_time_millis')} '
        '| ${ms('90th_percentile_frame_rasterizer_time_millis')} '
        '| ${(times['yardstick_millis'] as num).toStringAsFixed(2)} ms |',
      );
      final late = times['90th_percentile_frame_build_time_millis'] as num;
      if (late > limit) slow.add('$name takes $late ms to build a frame');
    }
    stdout.writeln(table);
    await File('$testOutputsDirectory/frames.md').writeAsString('$table');
    if (slow.isNotEmpty) {
      stderr.writeln('${slow.join('\n')}. The limit is $limit ms.');
      exit(1);
    }
  },
);
