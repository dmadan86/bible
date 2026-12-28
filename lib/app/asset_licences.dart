import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

void registerAssetLicences() {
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
    for (final (name, file) in const [
      ('CMU Pronouncing Dictionary', 'cmudict'),
      ('ONNX Runtime', 'onnxruntime'),
      ('Supertonic voices', 'supertonic'),
    ]) {
      final text = await rootBundle.loadString(
        'assets/voices/licences/$file.txt',
      );
      yield LicenseEntryWithLineBreaks([name], text);
    }
  });
}
