import 'dart:io';
import 'dart:math';

import 'package:d_mutuo_lab/core/modelli.dart';
import 'package:d_mutuo_lab/servizi.dart';
import 'package:d_mutuo_lab/ui/app.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

final oggi = DateTime(2027, 1, 12);

/// Curva inventata, solo per le prove.
CurvaBce curva() {
  final m = <String, Map<int, double>>{};
  for (var i = 0; i < 250; i++) {
    final d = DateTime(2027, 1, 11 - i);
    if (d.weekday > 5) continue;
    final v = 3.1 + 0.25 * sin(i / 28) + 0.05 * sin(i / 3);
    m[giorno(d)] = {1: v - .6, 2: v - .55, 3: v - .5, 5: v - .35, 10: v - .1, 15: v, 20: v, 25: v - .04, 30: v - .1};
  }
  return CurvaBce(m);
}

Stato esempio(double tan, {double valore = 210000}) => Stato(
      mutuo: Mutuo(
          debito: 124500, dataDebito: DateTime(2026, 12, 30), mesi: 246,
          tipo: TipoTasso.fisso, tan: tan, giornoRata: 5, detraibile: true),
      casa: Immobile(comune: 'Comune di prova', valore: valore, classe: 'B'),
      irs: LetturaIrs.iniziale,
      bce: curva(),
      bceAggiornata: DateTime(2100),
      spese: [
        Spesa(data: DateTime(2026, 11, 3), voce: 'Polizza incendio', categoria: 'Assicurazione', importo: 214.5, detraibile: true),
        Spesa(data: DateTime(2026, 5, 20), voce: 'Perizia', categoria: 'Notaio e perizie', importo: 300),
      ],
    );

Future<Archivio> archivio(Stato s) async {
  SharedPreferences.setMockInitialValues({});
  final a = Archivio(await SharedPreferences.getInstance(), s);
  return a;
}

Future<void> _font() async {
  final radice = Platform.environment['FLUTTER_ROOT'] ?? '';
  Future<void> f(String fam, List<String> file) async {
    final l = FontLoader(fam);
    for (final x in file) {
      l.addFont(File(x).readAsBytes().then((b) => ByteData.view(b.buffer)));
    }
    await l.load();
  }
  final m = '$radice/bin/cache/artifacts/material_fonts';
  await f('Roboto', ['$m/Roboto-Regular.ttf', '$m/Roboto-Medium.ttf', '$m/Roboto-Bold.ttf']);
  await f('MaterialIcons', ['$m/MaterialIcons-Regular.otf']);
  await f('Sora', [for (final x in ['400Regular', '600SemiBold', '800ExtraBold']) 'assets/fonts/Sora_$x.ttf']);
}

void main() {
  setUpAll(_font);
  final foto = Platform.environment['FOTO'] == '1';

  Future<void> schermo(WidgetTester t, String nome, Stato s, int scheda,
      {bool scuro = false, double testo = 1, double alto = 915, double largo = 412}) async {
    t.view.physicalSize = Size(largo * 2, alto * 2);
    t.view.devicePixelRatio = 2;
    t.platformDispatcher.platformBrightnessTestValue =
        scuro ? Brightness.dark : Brightness.light;
    t.platformDispatcher.textScaleFactorTestValue = testo;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearAllTestValues);
    await t.pumpWidget(AppMutuo(archivio: await archivio(s), oggi: oggi, scheda: scheda));
    await t.runAsync(() async {
      for (final e in find.byType(Image).evaluate()) {
        await precacheImage((e.widget as Image).image, e);
      }
    });
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    if (foto) {
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('foto/$nome.png'));
    }
  }

  for (final (i, n) in ['oggi', 'mutuo', 'casa', 'tassi'].indexed) {
    testWidgets('schermata $n', (t) => schermo(t, n, esempio(4.6), i, alto: 1500));
    testWidgets('$n con testo grande su telefono piccolo',
        (t) => schermo(t, '${n}_grande', esempio(4.6), i, testo: 1.5, largo: 340, alto: 2000));
  }
  testWidgets('attendi, scuro', (t) => schermo(t, 'attendi_scuro', esempio(1.6), 0, scuro: true));
  testWidgets('tassi scuro', (t) => schermo(t, 'tassi_scuro', esempio(3.6), 3, scuro: true, alto: 1300));
  testWidgets('benvenuto', (t) async {
    await schermo(t, 'benvenuto', Stato.vuoto, 0);
    await t.tap(find.text('Inserisci il mutuo'));
    await t.pumpAndSettle();
    await t.tap(find.text('Salva'), warnIfMissed: true);
    await t.pumpAndSettle();
    expect(find.text('Scrivi un importo, per esempio 120.000'), findsOneWidget);
    if (foto) {
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('foto/modulo_errori.png'));
    }
  });

  testWidgets('modifica del mutuo: salva e aggiorna il verdetto', (t) async {
    await schermo(t, 'x', esempio(4.6), 1, alto: 1500);
    await t.tap(find.text('Modifica'));
    await t.pumpAndSettle();
    await t.enterText(find.widgetWithText(TextFormField, 'Tasso attuale (TAN)'), '1,5');
    await t.pumpAndSettle();
    await t.tap(find.text('Salva'));
    await t.pumpAndSettle();
    expect(find.text('1,50%'), findsOneWidget);
    await t.tap(find.text('Oggi'));
    await t.pumpAndSettle();
    expect(find.text('Tieni il tuo mutuo'), findsOneWidget);
  });

  testWidgets('spesa: aggiungi ed elimina', (t) async {
    await schermo(t, 'x', esempio(4.6), 2, alto: 1500);
    await t.tap(find.text('Aggiungi spesa'));
    await t.pumpAndSettle();
    await t.enterText(find.widgetWithText(TextFormField, 'Descrizione'), 'Caldaia');
    await t.enterText(find.widgetWithText(TextFormField, 'Importo'), '1.250,50');
    await t.tap(find.text('Salva'));
    await t.pumpAndSettle();
    expect(find.text('1.250,50\u00A0€'), findsOneWidget);
    await t.tap(find.text('Caldaia'));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Elimina'));
    await t.pumpAndSettle();
    expect(find.text('Caldaia'), findsNothing);
  });

  for (final (nome, tan, valore, scuro) in [
    ('conviene', 4.6, 210000.0, false),
    ('attendi', 3.7, 210000.0, true),
    ('lontano', 1.6, 210000.0, false),
    ('rinegozia', 4.8, 140000.0, false),
  ]) {
    testWidgets('analisi: $nome', (t) async {
      await schermo(t, 'x', esempio(tan, valore: valore), 0, alto: 1750, scuro: scuro);
      await t.tap(find.text('Analisi e proiezioni'));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      if (foto) {
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('foto/analisi_$nome.png'));
      }
      await t.tap(find.text('3 anni'));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    });
  }
  testWidgets('analisi con testo grande', (t) async {
    await schermo(t, 'x', esempio(4.6), 0, alto: 2400, largo: 340, testo: 1.5);
    await t.tap(find.text('Analisi e proiezioni'));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    if (foto) {
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('foto/analisi_grande.png'));
    }
  });

  testWidgets('impostazioni e passi si aprono', (t) async {
    await schermo(t, 'x', esempio(4.6), 0, alto: 1500);
    await t.tap(find.text('Come fare la surroga'));
    await t.pumpAndSettle();
    if (foto) {
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('foto/passi.png'));
    }
    await t.tap(find.byType(BackButton));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Impostazioni'));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    if (foto) {
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('foto/impostazioni.png'));
    }
  });

  testWidgets('si passa allo scuro dalle impostazioni', (t) async {
    await schermo(t, 'x', esempio(4.6), 0, alto: 1100);
    await t.tap(find.byTooltip('Impostazioni'));
    await t.pumpAndSettle();
    await t.tap(find.text('Scuro'));
    await t.pumpAndSettle();
    expect(Theme.of(t.element(find.text('Aspetto'))).brightness, Brightness.dark);
    final p = await SharedPreferences.getInstance();
    expect(Archivio.leggi(p).imp.aspetto, Aspetto.scuro);
    if (foto) {
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('foto/imp_scuro.png'));
    }
    await t.tap(find.byType(BackButton));
    await t.pumpAndSettle();
    for (final n in ['Oggi', 'Mutuo', 'Casa', 'Tassi']) {
      await t.tap(find.text(n));
      await t.pumpAndSettle();
      if (foto) {
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('foto/scuro_$n.png'));
      }
    }
    await t.tap(find.text('Mutuo'));
    await t.pumpAndSettle();
    await t.tap(find.text('Modifica'));
    await t.pumpAndSettle();
    if (foto) {
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('foto/scuro_modulo.png'));
    }
  });

  test('salvataggio su disco e dati rotti', () async {
    SharedPreferences.setMockInitialValues({});
    final a = await Archivio.apri();
    await a.salva(esempio(4.6));
    expect((await Archivio.apri()).stato.mutuo!.tan, 4.6);
    SharedPreferences.setMockInitialValues({'stato': '{rotto'});
    final p = await SharedPreferences.getInstance();
    expect(Archivio.leggi(p).mutuo, isNull);
    expect(p.getString('stato_rotto'), '{rotto');
  });
}
