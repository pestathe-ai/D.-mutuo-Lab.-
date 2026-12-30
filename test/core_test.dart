import 'dart:convert';

import 'package:d_mutuo_lab/core/avvisi.dart';
import 'package:d_mutuo_lab/core/bce.dart';
import 'package:d_mutuo_lab/core/calcoli.dart';
import 'package:d_mutuo_lab/core/formati.dart';
import 'package:d_mutuo_lab/core/irs_web.dart';
import 'package:d_mutuo_lab/core/modelli.dart';
import 'package:d_mutuo_lab/core/proiezioni.dart';
import 'package:flutter_test/flutter_test.dart';

final oggi = DateTime(2026, 12, 30);
Mutuo mutuo({double tan = 4.5, double debito = 120000, int mesi = 240,
        TipoTasso tipo = TipoTasso.fisso, bool detr = false, DateTime? pol}) =>
    Mutuo(debito: debito, dataDebito: oggi, mesi: mesi, tipo: tipo, tan: tan,
        giornoRata: 5, detraibile: detr, scadenzaPolizza: pol);
Stato stato(Mutuo m, {Immobile casa = const Immobile(valore: 200000), Impostazioni imp = const Impostazioni()}) =>
    Stato(mutuo: m, casa: casa, irs: LetturaIrs.iniziale, imp: imp);

void main() {
  test('rata e interessi', () {
    expect(rata(120000, 4.5, 240), closeTo(759.18, 0.01));
    expect(rata(120000, 0, 240), 500);
    final p = piano(120000, 4.5, 240);
    expect(p.length, 240);
    expect(p.last.residuo, closeTo(0, 0.01));
    expect(totaleInteressi(p), closeTo(759.18 * 240 - 120000, 2));
  });

  test('rate passate e scadenze a fine mese', () {
    expect(ratePassate(DateTime(2026, 1, 5), DateTime(2026, 4, 5), 5), 3);
    expect(ratePassate(DateTime(2026, 1, 5), DateTime(2026, 1, 30), 5), 0);
    expect(ratePassate(DateTime(2026, 1, 31), DateTime(2026, 2, 28), 31), 1);
    expect(prossimaRata(31, DateTime(2027, 2, 3)), DateTime(2027, 2, 28));
    expect(prossimaRata(5, oggi), DateTime(2027, 1, 5));
    final s = situazione(mutuo(), DateTime(2027, 12, 30));
    expect(s.mesi, 228);
    expect(s.debito, closeTo(piano(120000, 4.5, 240)[11].residuo, 0.01));
    expect(situazione(mutuo(mesi: 3), DateTime(2030)).debito, 0);
  });

  test('verdetti', () {
    final v = valuta(stato(mutuo()), oggi)!;
    expect(v.esito, Esito.surroga);
    expect(v.tasso.tan, closeTo(3.80, 0.001)); // 3,50 + 0,30, LTV 60%
    expect(v.surroga.netto, greaterThan(3000));
    expect(valuta(stato(mutuo(tan: 1.5)), oggi)!.esito, Esito.attendi);
    expect(valuta(stato(mutuo(), casa: const Immobile(valore: 130000)), oggi)!.esito,
        Esito.rinegozia); // LTV 92%
    expect(valuta(stato(mutuo(tan: 6, debito: 45000)), oggi)!.esito, Esito.rinegozia);
  });

  test('la soglia IRS è coerente col verdetto', () {
    final v = valuta(stato(mutuo(tan: 3.6)), oggi)!;
    expect(v.esito, Esito.attendi);
    expect(v.irsSoglia, lessThan(v.irsAttuale!));
    final giu = v.irsSoglia! - 0.01;
    final s = stato(mutuo(tan: 3.6)).copia(
        irs: LetturaIrs(data: oggi, valori: {for (final d in durateIrs) d: giu}));
    expect(valuta(s, oggi)!.esito, isNot(Esito.attendi));
    expect(v.margine, lessThan(0));
  });

  test('tasso massimo da accettare', () {
    final v = valuta(stato(mutuo()), oggi)!;
    double alMese(double t) =>
        confronta(mutuo(), v.sit, t, 0).netto / v.sit.mesi;
    expect(alMese(v.tanMassimo!), closeTo(30, 0.01));
    expect(v.solido, v.margine! >= 0.25);
  });

  test('proiezioni', () {
    CurvaBce curva(double Function(int) f, [double passo = 0]) => CurvaBce({
          for (var g = 0; g < 100; g++)
            giorno(DateTime(2026, 9, 1 + g)): {
              for (final a in durateBce) a: f(a) + (g.isEven ? passo : 0)
            }
        });
    // Curva piatta: nessun movimento atteso. Inclinata: attesi in salita.
    expect(attesaMercato(curva((_) => 3), 18, 2), closeTo(0, 1e-9));
    // s(t)=2+0.05t, 10 anni fra 1: (2.55*11-2.05)/10-2.5
    final att = attesaMercato(curva((a) => 2 + a * 0.05), 10, 1)!;
    expect(att, closeTo((2.55 * 11 - 2.05) / 10 - 2.5, 1e-9));
    // Salti alternati di 0,05: oscillazione annua circa 0,05*sqrt(252).
    expect(oscillazioneAnnua(curva((_) => 3, 0.05), 15), closeTo(0.794, 0.01));
    expect(oscillazioneAnnua(const CurvaBce({}), 15), isNull);
    expect(codaNormale(0), closeTo(0.5, 1e-6));
    expect(codaNormale(1.96), closeTo(0.025, 1e-4));

    final c = curva((a) => 2.5 + a * 0.03, 0.05);
    final p = proietta(stato(mutuo()).copia(bce: c), oggi, 1)!;
    expect(p.scenari.length, 4);
    expect(p.scenari.first.totale, greaterThan(p.scenari.last.totale));
    expect(p.costoAttesa, greaterThan(0));
    expect(p.caloCheRipaga, greaterThan(0));
    expect(p.probabilita, isNull);
    // Senza storia BCE resta solo lo scenario a tassi fermi.
    expect(proietta(stato(mutuo()), oggi, 1)!.scenari.length, 1);

    // Se la via è rinegoziare, gli scenari usano quel tasso e non la surroga.
    final r = stato(mutuo(), casa: const Immobile(valore: 130000)).copia(bce: c);
    final pr = proietta(r, oggi, 1)!, vr = valuta(r, oggi)!;
    expect(vr.esito, Esito.rinegozia);
    expect(pr.costoAttesa, greaterThan(0));
    expect(pr.scenari[2].totale, lessThan(vr.rinegozia.netto));

    int prob(double tan, int anni) =>
        proietta(stato(mutuo(tan: tan)).copia(bce: c), oggi, anni)!.probabilita!;
    expect(prob(3.6, 1), greaterThan(prob(2.5, 1)));
    expect(prob(1.0, 1), lessThanOrEqualTo(5));
    expect(proietta(stato(mutuo(mesi: 20)), oggi, 1), isNull);
  });

  test('caratteristiche della casa', () {
    double tan(Immobile c) => valuta(stato(mutuo(), casa: c), oggi)!.tasso.tan;
    final base = tan(const Immobile(valore: 200000));
    expect(tan(const Immobile(valore: 200000, classe: 'A1')), lessThan(base));
    expect(tan(const Immobile(valore: 200000, uso: UsoCasa.affitto)), greaterThan(base));
    expect(tan(const Immobile(valore: 300000)), lessThan(base));
    expect(const Immobile(mq: 80, prezzoMq: 2000, stato: StatoCasa.ristrutturato).valoreStimato,
        closeTo(176000, 0.01));
  });

  test('la detrazione riduce il risparmio, il preventivo vince sulla stima', () {
    final senza = valuta(stato(mutuo()), oggi)!.surroga.netto;
    final con = valuta(stato(mutuo(detr: true)), oggi)!.surroga.netto;
    expect(con, lessThan(senza));
    expect(con, greaterThan(senza * 0.8));
    final v = valuta(stato(mutuo(), imp: const Impostazioni(offertaTan: 2.95)), oggi)!;
    expect(v.tasso.tan, 2.95);
  });

  test('estinzione parziale', () {
    final m = mutuo();
    final s = situazione(m, oggi);
    final a = estingui(m, s, 20000, riduciDurata: false);
    final b = estingui(m, s, 20000, riduciDurata: true);
    expect(a.nuovaRata, closeTo(rata(100000, 4.5, 240), 0.01));
    expect(b.mesi, lessThan(240));
    expect(b.interessiRisparmiati, greaterThan(a.interessiRisparmiati));
    expect(estingui(m, s, 999999, riduciDurata: true).mesi, 0);
  });

  test('CSV BCE e IRS stimato', () {
    const h = 'KEY,FREQ,DATA_TYPE_FM,TIME_PERIOD,OBS_VALUE,TITLE';
    String r(int a, String d, double v) => 'YC.$a,B,SR_${a}Y,$d,$v,"Curva, spot"';
    final csv = [
      h,
      for (final a in durateBce) ...[r(a, '2026-12-29', 3.0), r(a, '2027-01-08', 2.8)],
    ].join('\r\n');
    final c = leggiCsvBce(csv);
    final i = irsOggi(LetturaIrs.iniziale, c);
    expect(i.stimato, isTrue);
    expect(i.valori[20], closeTo(3.30, 0.0001));
    expect(() => leggiCsvBce('errore'), throwsFormatException);
    expect(interpola(LetturaIrs.iniziale.valori, 5), 3.41);
    expect(interpola(LetturaIrs.iniziale.valori, 12.5), closeTo(3.455, 0.0001));
  });

  test('pagina IRS', () {
    String pagina(String v20, [String d = '29 dicembre 2026']) => '''
<script>IRS 20 Anni 9,999%</script><p>Aggiornato al <b>$d</b></p>
<a><span>IRS 10 Anni</span><span>3,370<!-- -->%</span></a><a>IRS 15 Anni <b>3,450%</b></a>
<a>IRS 20 Anni <b>$v20%</b></a><a>IRS 25 Anni 3,400 %</a><a>IRS 30 Anni 3,340%</a>''';
    final l = leggiPaginaIrs(pagina('3,450'), oggi);
    expect(l.data, DateTime(2026, 12, 29));
    expect(l.valori, {10: 3.37, 15: 3.45, 20: 3.45, 25: 3.40, 30: 3.34});
    expect(() => leggiPaginaIrs(pagina(''), oggi), throwsFormatException);
    expect(() => leggiPaginaIrs(pagina('34,5'), oggi), throwsFormatException);
    expect(() => leggiPaginaIrs(pagina('3,45', '29 dicembre 2027'), oggi), throwsFormatException);
    expect(scegliIrs(LetturaIrs.iniziale, l).valori[20], 3.45);
    final mia = LetturaIrs(data: l.data, valori: const {20: 3.6}, fonte: fonteManuale);
    expect(scegliIrs(mia, l), mia);
    expect(scegliIrs(LetturaIrs(data: DateTime(2026, 12, 30), valori: l.valori), l).data.day, 30);
    expect(() => scegliIrs(l, leggiPaginaIrs(pagina('5,45'), oggi)), throwsFormatException);
  });

  test('avvisi senza ripetizioni', () {
    final s = stato(mutuo(pol: DateTime(2027, 1, 20)));
    final quando = DateTime(2027, 1, 3);
    final a = avvisiDaMandare(s, quando, {});
    expect(a.map((x) => x.id), [1, 2, 4]);
    expect(avvisiDaMandare(s, quando, a.map((x) => x.chiave).toSet()), isEmpty);
    expect(avvisiDaMandare(s, DateTime(2027, 2, 10), {}).map((x) => x.id), contains(3));
    expect(avvisiDaMandare(Stato.vuoto, quando, {}), isEmpty);
  });

  test('salvataggio e numeri italiani', () {
    final s = stato(mutuo(pol: oggi)).copia(
        spese: [Spesa(data: oggi, voce: 'Polizza', categoria: 'Assicurazione', importo: 210.5)]);
    final t = jsonEncode(s.toJson());
    expect(jsonEncode(Stato.fromJson(jsonDecode(t) as Map<String, dynamic>).toJson()), t);
    expect(leggiEuro('120.000,50 €'), 120000.5);
    expect(leggiEuro('120.000'), 120000);
    expect(leggiEuro('ciao'), isNull);
    expect(leggiTasso('3,45%'), 3.45);
    expect(euro(1234.6), '1.235\u00A0€');
    expect(durata(25), '2 anni e 1 mese');
  });
}
