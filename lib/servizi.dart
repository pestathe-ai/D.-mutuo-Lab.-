/// Salvataggio, notifiche e controllo giornaliero in background.
library;

import 'dart:convert';
import 'dart:ui';

import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';

import 'core/avvisi.dart';
import 'core/bce.dart';
import 'core/modelli.dart';

const _kStato = 'stato', _kMandati = 'avvisi_mandati';
const kErroreBce = 'errore_bce';
const compito = 'controllo-giornaliero';

class Archivio extends ChangeNotifier {
  Archivio(this._p, this._s);
  final SharedPreferences _p;
  Stato _s;
  Stato get stato => _s;
  bool aggiornando = false;
  bool erroreRete = false;

  static Stato leggi(SharedPreferences p) {
    final t = p.getString(_kStato);
    if (t == null) return Stato.vuoto;
    try {
      return Stato.fromJson(jsonDecode(t) as Map<String, dynamic>);
    } catch (_) {
      // Non sovrascrivere dati illeggibili: se ne tiene una copia.
      p.setString('${_kStato}_rotto', t);
      return Stato.vuoto;
    }
  }

  static Future<Archivio> apri() async {
    final p = await SharedPreferences.getInstance();
    return Archivio(p, leggi(p));
  }

  Future<void> salva(Stato s) async {
    _s = s;
    notifyListeners();
    await _p.setString(_kStato, jsonEncode(s.toJson()));
  }

  /// Scarica la curva BCE se quella salvata non è di oggi.
  Future<void> aggiornaTassi({bool forza = false}) async {
    if (aggiornando) return;
    final u = _s.bceAggiornata;
    if (!forza && u != null && DateTime.now().difference(u).inHours < 12) return;
    aggiornando = true;
    erroreRete = false;
    notifyListeners();
    try {
      final c = await scaricaBce();
      await salva(_s.copia(bce: c, bceAggiornata: DateTime.now()));
    } catch (_) {
      erroreRete = true;
    } finally {
      aggiornando = false;
      notifyListeners();
    }
  }
}

final _notifiche = FlutterLocalNotificationsPlugin();

Future<void> _preparaNotifiche() => _notifiche.initialize(
    settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_notifica')));

Future<void> _mostra(int id, String titolo, String testo) => _notifiche.show(
      id: id,
      title: titolo,
      body: testo,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          'mutuo',
          'Avvisi del mutuo',
          channelDescription: 'Occasioni, rate e scadenze',
          importance: Importance.high,
          priority: Priority.high,
          color: const Color(0xFF1D3A8A),
          styleInformation: BigTextStyleInformation(testo),
        ),
      ),
    );

Future<bool> chiediPermessoNotifiche() async {
  await _preparaNotifiche();
  return await _notifiche
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission() ??
      false;
}

Future<void> notificaDiProva() async {
  await _preparaNotifiche();
  await _mostra(99, 'Le notifiche funzionano',
      'Ti avviserò quando converrà muoversi.');
}

/// Il controllo vero e proprio: tassi nuovi, verdetto, avvisi.
Future<void> controlla() async {
  final p = await SharedPreferences.getInstance();
  await p.reload();
  var s = Archivio.leggi(p);
  if (s.mutuo == null) return;
  try {
    final c = await scaricaBce();
    // Rilegge: l'utente può aver modificato i dati durante lo scaricamento.
    await p.reload();
    s = Archivio.leggi(p).copia(bce: c, bceAggiornata: DateTime.now());
    await p.setString(_kStato, jsonEncode(s.toJson()));
    await p.remove(kErroreBce);
  } catch (e) {
    // Senza rete si usano gli ultimi tassi salvati; il motivo resta annotato.
    await p.setString(kErroreBce, '${DateTime.now().toIso8601String()} $e');
  }
  final mandati = p.getStringList(_kMandati) ?? [];
  final nuovi = avvisiDaMandare(s, DateTime.now(), mandati.toSet());
  if (nuovi.isEmpty) return;
  await _preparaNotifiche();
  for (final a in nuovi) {
    await _mostra(a.id, a.titolo, a.testo);
    mandati.add(a.chiave);
  }
  await p.setStringList(_kMandati,
      mandati.length > 100 ? mandati.sublist(mandati.length - 100) : mandati);
}

@pragma('vm:entry-point')
void eseguiInBackground() {
  Workmanager().executeTask((_, _) async {
    WidgetsFlutterBinding.ensureInitialized();
    DartPluginRegistrant.ensureInitialized();
    try {
      await controlla();
      return true;
    } catch (e) {
      debugPrint('Controllo fallito: $e');
      return false;
    }
  });
}

Future<void> programmaControllo() async {
  await Workmanager().initialize(eseguiInBackground);
  final o = DateTime.now();
  var alle9 = DateTime(o.year, o.month, o.day, 9);
  if (!alle9.isAfter(o)) alle9 = DateTime(o.year, o.month, o.day + 1, 9);
  await Workmanager().registerPeriodicTask(
    compito,
    compito,
    frequency: const Duration(hours: 24),
    initialDelay: alle9.difference(o),
    existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
  );
}
