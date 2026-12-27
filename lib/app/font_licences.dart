import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

void registerFontLicences() {
  LicenseRegistry.addLicense(() async* {
    for (final (family, directory) in const [
      ('Literata', 'literata'),
      ('IBM Plex Sans', 'ibm_plex_sans'),
    ]) {
      final text = await rootBundle.loadString(
        'assets/fonts/$directory/OFL.txt',
      );
      yield LicenseEntryWithLineBreaks([family], text);
    }
  });
}
