import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

/// Loads the fonts bundled with the Flutter SDK so layouts use real widths.
Future<void> loadSdkFonts() async {
  final packages =
      jsonDecode(
            File('.dart_tool/package_config.json').readAsStringSync(),
          )['packages']
          as List;
  final flutter = packages.firstWhere((p) => p['name'] == 'flutter');
  final sdk = Directory.fromUri(Uri.parse(flutter['rootUri'] as String))
      .parent
      .parent
      .path;
  for (final (family, file) in [
    ('Roboto', 'Roboto-Regular.ttf'),
    ('MaterialIcons', 'MaterialIcons-Regular.otf'),
  ]) {
    final bytes = File('$sdk/bin/cache/artifacts/material_fonts/$file')
        .readAsBytesSync();
    await (FontLoader(
      family,
    )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
  }
}
