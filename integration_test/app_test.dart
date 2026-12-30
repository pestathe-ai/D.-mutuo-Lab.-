import 'dart:convert';

import 'package:d_mutuo_lab/core/bce.dart';
import 'package:d_mutuo_lab/core/modelli.dart';
import 'package:d_mutuo_lab/servizi.dart';
import 'package:d_mutuo_lab/ui/app.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('il lavoro periodico vero manda la notifica', (t) async {
    final p = await SharedPreferences.getInstance();
    await p.clear();
    final oggi = DateTime.now();
    final s = Stato(
      mutuo: Mutuo(debito: 124500, dataDebito: oggi, mesi: 246, tipo: TipoTasso.fisso,
          tan: 6, giornoRata: oggi.day),
      casa: const Immobile(valore: 210000, classe: 'B'),
      irs: LetturaIrs.iniziale,
    );
    await p.setString('stato', jsonEncode(s.toJson()));
    final a = await Archivio.apri();
    await t.pumpWidget(AppMutuo(archivio: a));
    await t.pumpAndSettle();
    expect(find.text('Chiedi la surroga'), findsOneWidget);
    debugPrint('SHOT:oggi');
    await t.pump(const Duration(seconds: 4));

    final n = FlutterLocalNotificationsPlugin();
    await n.cancelAll();
    await Workmanager().initialize(eseguiInBackground);
    await Workmanager().registerPeriodicTask('prova', 'prova',
        frequency: const Duration(minutes: 15),
        initialDelay: const Duration(seconds: 3));
    var attive = <ActiveNotification>[];
    for (var i = 0; i < 120; i++) {
      await Future<void>.delayed(const Duration(seconds: 1));
      attive = await n.getActiveNotifications();
      if (attive.where((x) => x.id == 1 || x.id == 2).length == 2) break;
    }
    await Workmanager().cancelAll();
    debugPrint('NOTIFICHE: ${attive.map((x) => '${x.id} ${x.title}: ${x.body}')}');
    expect(attive.map((x) => x.id), containsAll([1, 2]));
    debugPrint('SHOT:notifiche');
    await t.pump(const Duration(seconds: 5));
    await p.reload();
    debugPrint('BACKGROUND: ${p.getString(kErroriTassi)} IRS ${Archivio.leggi(p).irs.toJson()}');
    try {
      final c = await scaricaBce();
      debugPrint('PRIMOPIANO: ok ${c.date.length}');
    } catch (e) {
      debugPrint('PRIMOPIANO: $e');
    }
    expect(Archivio.leggi(p).irs.fonte, 'CasaNinja', reason: 'IRS letto in background');
    expect(Archivio.leggi(p).bce.vuota, isFalse, reason: 'dati BCE scaricati in background');
  });
}
