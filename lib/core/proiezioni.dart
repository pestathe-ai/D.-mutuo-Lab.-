/// Scenari futuri: non prevedono i tassi, dicono cosa succederebbe se.
library;

import 'dart:math';

import 'calcoli.dart';
import 'modelli.dart';

/// Quanto oscilla in un anno il tasso a [anni], dai movimenti giornalieri.
double? oscillazioneAnnua(CurvaBce c, double anni) {
  final date = c.date;
  if (date.length < 60) return null;
  final v = [for (final d in date) interpola(c.serie[d]!, anni)];
  final diff = [for (var i = 1; i < v.length; i++) v[i] - v[i - 1]];
  final media = diff.reduce((a, b) => a + b) / diff.length;
  final varianza =
      diff.fold(0.0, (s, x) => s + pow(x - media, 2)) / (diff.length - 1);
  return sqrt(varianza * 252);
}

/// Di quanto il mercato si aspetta che cambi il tasso a [anni] fra [fra] anni.
/// Tasso a termine implicito nella curva (tassi spot a capitalizzazione continua).
double? attesaMercato(CurvaBce c, double anni, int fra) {
  if (c.vuota || anni <= 0) return null;
  final u = c.serie[c.date.last]!;
  final corto = u[fra];
  if (corto == null || u[5] == null) return null;
  final termine = (interpola(u, anni + fra) * (anni + fra) - corto * fra) / anni;
  return termine - interpola(u, anni);
}

/// Probabilità che una variabile normale standard superi x (Abramowitz-Stegun).
double codaNormale(double x) {
  if (x < 0) return 1 - codaNormale(-x);
  final t = 1 / (1 + 0.2316419 * x);
  return exp(-x * x / 2) / sqrt(2 * pi) * t *
      (0.319381530 + t * (-0.356563782 +
          t * (1.781477937 + t * (-1.821255978 + t * 1.330274429))));
}

class Scenario {
  const Scenario(this.nome, this.irs, this.alMese, this.totale);
  final String nome;
  final double irs;

  /// Risparmio netto cambiando allora, per ogni mese che resta.
  final double alMese;
  final double totale;
}

class Proiezione {
  const Proiezione({
    required this.anni,
    required this.irsOra,
    required this.scenari,
    required this.oscillazione,
    required this.attesa,
    this.costoAttesa,
    this.caloCheRipaga,
    this.probabilita,
  });
  final int anni;
  final double irsOra;
  final List<Scenario> scenari;
  final double? oscillazione;
  final double? attesa;

  /// Quanto si perde aspettando se i tassi restano fermi.
  final double? costoAttesa;

  /// Di quanto deve scendere l'IRS perché aspettare renda quanto agire ora.
  final double? caloCheRipaga;

  /// Probabilità (0-100, a passi di 5) di toccare la soglia entro il periodo.
  final int? probabilita;
}

Proiezione? proietta(Stato s, DateTime oggi, int anni) {
  final v = valuta(s, oggi);
  final m = s.mutuo;
  if (v == null || m == null) return null;
  final poi = situazione(m, DateTime(oggi.year + anni, oggi.month, oggi.day));
  if (poi.mesi < 12 || poi.debito <= 0) return null;

  final irsPoi = interpola(irsOggi(s.irs, s.bce).valori, poi.anni);
  Confronto con(double sp) {
    final t = tassoOttenibile(s, poi, spostamento: sp);
    return confronta(
        m,
        poi,
        t.tan +
            (t.daOfferta ? sp : 0) +
            (v.viaRinegozia ? s.imp.margineRinegozia : 0),
        v.viaRinegozia ? 0 : s.imp.costiSurroga);
  }

  Scenario scenario(String nome, double sp) {
    final n = con(sp).netto;
    return Scenario(nome, irsPoi + sp, n / poi.mesi, n);
  }

  final sigma = oscillazioneAnnua(s.bce, poi.anni);
  final attesa = attesaMercato(s.bce, poi.anni, anni);
  final centro = attesa ?? 0;
  final banda = sigma == null ? null : sigma * sqrt(anni);

  double? costo, calo;
  final ora = v.scelto.netto;
  if (v.esito != Esito.attendi && ora > 0) {
    costo = ora - con(0).netto;
    if (con(0).netto >= ora) {
      calo = 0;
    } else if (con(-irsPoi - 1).netto >= ora) {
      var lo = -irsPoi - 1, hi = 0.0;
      for (var i = 0; i < 40; i++) {
        final x = (lo + hi) / 2;
        con(x).netto >= ora ? lo = x : hi = x;
      }
      calo = -lo;
    }
  }

  int? prob;
  if (v.esito == Esito.attendi && banda != null && banda > 0) {
    // Soglia a fine periodo: col tempo il debito cala e serve un tasso più basso.
    final soglia = irsPerMuoversi(s, poi);
    if (soglia == null) {
      prob = 0;
    } else {
      final d = irsPoi - soglia;
      final p = d <= 0 ? 1.0 : 2 * codaNormale(d / banda);
      prob = ((p * 20).round() * 5).clamp(0, 95);
    }
  }

  return Proiezione(
    anni: anni,
    irsOra: irsPoi,
    oscillazione: sigma,
    attesa: attesa,
    scenari: [
      if (banda != null) scenario('Tassi più bassi', centro - banda),
      if (attesa != null) scenario('Come si aspetta il mercato', attesa),
      scenario('Tassi fermi a oggi', 0),
      if (banda != null) scenario('Tassi più alti', centro + banda),
    ],
    costoAttesa: costo,
    caloCheRipaga: calo,
    probabilita: prob,
  );
}
