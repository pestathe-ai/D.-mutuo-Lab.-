import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'servizi.dart';
import 'ui/app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    yield const LicenseEntryWithLineBreaks(
        ['Sora'], 'Copyright The Sora Project Authors. SIL Open Font License 1.1.');
  });
  final a = await Archivio.apri();
  runApp(AppMutuo(archivio: a));
  a.aggiornaTassi();
  try {
    await programmaControllo();
  } catch (e) {
    debugPrint('Controllo in background non disponibile: $e');
  }
}
