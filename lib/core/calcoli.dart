/// Conti del mutuo: puro Dart, senza telefono né rete.
library;

import 'dart:math';

import 'modelli.dart';

/// Rata mensile (ammortamento alla francese).
double rata(double capitale, double tan, int mesi) {
  if (mesi <= 0 || capitale <= 0) return 0;
  final i = tan / 1200;
  if (i.abs() < 1e-9) return capitale / mesi;
  return capitale * i / (1 - pow(1 + i, -mesi));
}

class RigaPiano {
  const RigaPiano(this.numero, this.interessi, this.capitale, this.residuo);
  final int numero;
  final double interessi;
  final double capitale;
  final double residuo;
}

List<RigaPiano> piano(double capitale, double tan, int mesi, {double? rataFissa}) {
  final r = rataFissa ?? rata(capitale, tan, mesi);
  final righe = <RigaPiano>[];
  var residuo = capitale;
  for (var n = 1; n <= mesi && residuo > 0.005; n++) {
    final interessi = residuo * tan / 1200;
    var quota = r - interessi;
    if (quota > residuo || n == mesi) quota = residuo;
    residuo -= quota;
    righe.add(RigaPiano(n, interessi, quota, max(0, residuo)));
  }
  return righe;
}

double totaleInteressi(List<RigaPiano> p) =>
    p.fold(0, (s, r) => s + r.interessi);

int _ultimoGiorno(int anno, int mese) => DateTime(anno, mese + 1, 0).day;

DateTime _scadenza(int anno, int mese, int giorno) {
  final base = DateTime(anno, mese);
  return DateTime(
      base.year, base.month, min(giorno, _ultimoGiorno(base.year, base.month)));
}

/// Prossima rata (oggi compreso).
DateTime prossimaRata(int giornoRata, DateTime oggi) {
  final o = DateTime(oggi.year, oggi.month, oggi.day);
  final q = _scadenza(o.year, o.month, giornoRata);
  return q.isBefore(o) ? _scadenza(o.year, o.month + 1, giornoRata) : q;
}

/// Rate scadute dopo [da] (escluso) e fino a [a] (compreso).
int ratePassate(DateTime da, DateTime a, int giornoRata) {
  final inizio = DateTime(da.year, da.month, da.day);
  final fine = DateTime(a.year, a.month, a.day);
  var n = 0;
  for (var m = 0;; m++) {
    final s = _scadenza(inizio.year, inizio.month + m, giornoRata);
    if (s.isAfter(fine)) return n;
    if (s.isAfter(inizio)) n++;
  }
}

/// Situazione del mutuo a oggi, scalando le rate già pagate.
class Situazione {
  const Situazione(this.debito, this.mesi, this.rataMensile);
  final double debito;
  final int mesi;
  final double rataMensile;
  double get anni => mesi / 12;
}

Situazione situazione(Mutuo m, DateTime oggi) {
  final r = rata(m.debito, m.tan, m.mesi);
  final n = min(ratePassate(m.dataDebito, oggi, m.giornoRata), m.mesi);
  if (n == 0) return Situazione(m.debito, m.mesi, r);
  final p = piano(m.debito, m.tan, m.mesi);
  final residuo = n > p.length ? 0.0 : p[n - 1].residuo;
  return Situazione(residuo, m.mesi - n, residuo <= 0 ? 0 : r);
}

/// Interpola fra le durate quotate; fuori intervallo usa l'estremo.
double interpola(Map<int, double> v, double anni) {
  final k = v.keys.toList()..sort();
  if (anni <= k.first) return v[k.first]!;
  if (anni >= k.last) return v[k.last]!;
  for (var i = 1; i < k.length; i++) {
    if (anni <= k[i]) {
      final t = (anni - k[i - 1]) / (k[i] - k[i - 1]);
      return v[k[i - 1]]! + t * (v[k[i]]! - v[k[i - 1]]!);
    }
  }
  return v[k.last]!;
}

/// IRS di oggi: ultima lettura vera + movimento della curva BCE da allora.
class IrsOggi {
  const IrsOggi(this.valori, {required this.stimato, this.dataBce});
  final Map<int, double> valori;
  final bool stimato;
  final String? dataBce;
}

IrsOggi irsOggi(LetturaIrs lettura, CurvaBce bce) {
  final prima = bce.al(lettura.data);
  if (bce.vuota || prima == null) return IrsOggi(lettura.valori, stimato: false);
  final ultima = bce.date.last;
  if (ultima.compareTo(giorno(lettura.data)) <= 0) {
    return IrsOggi(lettura.valori, stimato: false, dataBce: ultima);
  }
  final ora = bce.serie[ultima]!;
  return IrsOggi({
    for (final e in lettura.valori.entries)
      e.key: e.value +
          (ora[e.key] != null && prima[e.key] != null
              ? ora[e.key]! - prima[e.key]!
              : 0),
  }, stimato: true, dataBce: ultima);
}

/// Voce che compone il tasso ottenibile: serve per spiegarlo.
class VoceTasso {
  const VoceTasso(this.nome, this.punti);
  final String nome;
  final double punti;
}

class TassoOttenibile {
  const TassoOttenibile(this.voci, {this.daOfferta = false});
  final List<VoceTasso> voci;
  final bool daOfferta;
  double get tan => voci.fold(0, (s, v) => s + v.punti);
}

double? ltv(Stato s, double debito) {
  final v = s.casa.valoreStimato;
  return v == null ? null : debito / v * 100;
}

TassoOttenibile tassoOttenibile(Stato s, Situazione sit,
    {double spostamento = 0, bool ignoraOfferta = false}) {
  final offerta = s.imp.offertaTan;
  if (offerta != null && !ignoraOfferta) {
    return TassoOttenibile([VoceTasso('Preventivo della banca', offerta)],
        daOfferta: true);
  }
  final irs = interpola(irsOggi(s.irs, s.bce).valori, sit.anni) + spostamento;
  final l = ltv(s, sit.debito);
  return TassoOttenibile([
    VoceTasso('IRS per ${sit.anni.toStringAsFixed(0)} anni', irs),
    VoceTasso('Spread medio', s.imp.spreadBase),
    if (l != null && l <= 50) const VoceTasso('Debito sotto il 50% del valore', -0.10),
    if (l != null && l > 70) const VoceTasso('Debito oltre il 70% del valore', 0.10),
    if (s.casa.green) VoceTasso('Classe ${s.casa.classe}', -s.imp.scontoGreen),
    if (s.casa.uso != UsoCasa.primaCasa)
      VoceTasso('Non è la prima casa', s.imp.extraSecondaCasa),
  ]);
}

class Confronto {
  const Confronto(this.tan, this.rataNuova, this.alMese, this.interessi,
      this.detrazionePersa, this.costi);
  final double tan;
  final double rataNuova;

  /// Risparmio mensile sulla rata, a parità di durata.
  final double alMese;
  final double interessi;
  final double detrazionePersa;
  final double costi;
  double get netto => interessi - detrazionePersa - costi;
}

/// 19% sugli interessi, fino a 4.000 euro l'anno (abitazione principale).
double _detrazione(List<RigaPiano> p) {
  var tot = 0.0;
  for (var i = 0; i < p.length; i += 12) {
    final anno = p.skip(i).take(12).fold(0.0, (s, r) => s + r.interessi);
    tot += min(anno, 4000) * 0.19;
  }
  return tot;
}

Confronto confronta(Mutuo m, Situazione sit, double nuovoTan, double costi) {
  final prima = piano(sit.debito, m.tan, sit.mesi);
  final dopo = piano(sit.debito, nuovoTan, sit.mesi);
  final nuova = rata(sit.debito, nuovoTan, sit.mesi);
  return Confronto(
    nuovoTan,
    nuova,
    sit.rataMensile - nuova,
    totaleInteressi(prima) - totaleInteressi(dopo),
    m.detraibile ? _detrazione(prima) - _detrazione(dopo) : 0,
    costi,
  );
}

enum Esito { attendi, rinegozia, surroga }

class Verdetto {
  const Verdetto({
    required this.esito,
    required this.sit,
    required this.tasso,
    required this.surroga,
    required this.rinegozia,
    required this.motivi,
    required this.ltvOggi,
    this.irsSoglia,
    this.irsAttuale,
    this.fattibile = true,
    this.tanMassimo,
  });
  final Esito esito;
  final Situazione sit;
  final TassoOttenibile tasso;
  final Confronto surroga;
  final Confronto rinegozia;
  final List<String> motivi;
  final double? ltvOggi;

  /// Falso se per importo o valore della casa la surroga è difficile.
  final bool fattibile;

  /// Fino a questo TAN un preventivo di surroga vale la pena.
  final double? tanMassimo;

  /// Punti che la banca può chiedere in più prima che non convenga.
  double? get margine => tanMassimo == null ? null : tanMassimo! - tasso.tan;
  /// Quale strada confrontare: la surroga, o la rinegoziazione se è l'unica.
  bool get viaRinegozia => esito == Esito.rinegozia || !fattibile;
  Confronto get scelto => viaRinegozia ? rinegozia : surroga;
  bool get solido => (margine ?? -1) >= 0.25;

  /// IRS (sulla durata residua) sotto cui il risparmio supera la soglia.
  final double? irsSoglia;
  final double? irsAttuale;
}

/// Sotto queste misure molte banche non fanno surroghe.
const minimoSurroga = 50000.0;
const ltvMassimo = 80.0;

Esito _esito(
    Stato s, Situazione sit, Confronto sur, Confronto rin, bool fattibile) {
  if (fattibile && sur.netto / sit.mesi >= s.imp.minimoSurrogaMese) {
    return Esito.surroga;
  }
  return rin.netto / sit.mesi >= s.imp.minimoRinegoziaMese
      ? Esito.rinegozia
      : Esito.attendi;
}

/// IRS sulla durata residua sotto cui conviene surrogare o rinegoziare.
double? irsPerMuoversi(Stato s, Situazione sit) {
  final m = s.mutuo!;
  final l = ltv(s, sit.debito);
  final fattibile = sit.debito >= minimoSurroga && !(l != null && l > ltvMassimo);
  bool conviene(double sp) {
    final t = tassoOttenibile(s, sit, spostamento: sp, ignoraOfferta: true).tan;
    return _esito(s, sit, confronta(m, sit, t, s.imp.costiSurroga),
            confronta(m, sit, t + s.imp.margineRinegozia, 0), fattibile) !=
        Esito.attendi;
  }

  final base = interpola(irsOggi(s.irs, s.bce).valori, sit.anni);
  var basso = -base, alto = 15.0;
  if (!conviene(basso) || conviene(alto)) return null;
  for (var i = 0; i < 40; i++) {
    final x = (basso + alto) / 2;
    conviene(x) ? basso = x : alto = x;
  }
  return base + basso;
}

Verdetto? valuta(Stato s, DateTime oggi) {
  final m = s.mutuo;
  if (m == null) return null;
  final sit = situazione(m, oggi);
  if (sit.debito <= 0 || sit.mesi <= 0) return null;

  final tasso = tassoOttenibile(s, sit);
  final sur = confronta(m, sit, tasso.tan, s.imp.costiSurroga);
  final rin = confronta(m, sit, tasso.tan + s.imp.margineRinegozia, 0);
  final l = ltv(s, sit.debito);
  final motivi = <String>[];

  final troppoPiccolo = sit.debito < minimoSurroga;
  final ltvAlto = l != null && l > ltvMassimo;
  if (troppoPiccolo) {
    motivi.add('Il debito è sotto i 50.000 €: molte banche non fanno surroghe così piccole.');
  }
  if (ltvAlto) {
    motivi.add('Il debito supera l\'80% del valore della casa: la surroga è difficile da ottenere.');
  }
  if (l == null) {
    motivi.add('Manca il valore della casa: aggiungilo per una stima più precisa.');
  }
  if (m.tipo == TipoTasso.variabile) {
    motivi.add('Il confronto è fra il tuo variabile di oggi e un fisso: se l\'Euribor scende, il risparmio cala.');
  }

  final fattibile = !troppoPiccolo && !ltvAlto;
  final esito = _esito(s, sit, sur, rin, fattibile);

  // Il tasso più alto a cui un preventivo raggiunge ancora la soglia.
  double? massimo;
  bool basta(double t) =>
      confronta(m, sit, t, s.imp.costiSurroga).netto / sit.mesi >=
      s.imp.minimoSurrogaMese;
  if (basta(0)) {
    var lo = 0.0, hi = max(m.tan, 0.01);
    for (var i = 0; i < 40; i++) {
      final x = (lo + hi) / 2;
      basta(x) ? lo = x : hi = x;
    }
    massimo = lo;
  }

  return Verdetto(
    esito: esito,
    sit: sit,
    tasso: tasso,
    surroga: sur,
    rinegozia: rin,
    motivi: motivi,
    ltvOggi: l,
    irsSoglia: irsPerMuoversi(s, sit),
    irsAttuale: interpola(irsOggi(s.irs, s.bce).valori, sit.anni),
    fattibile: fattibile,
    tanMassimo: massimo,
  );
}

class Estinzione {
  const Estinzione(this.nuovaRata, this.mesi, this.interessiRisparmiati);
  final double nuovaRata;
  final int mesi;
  final double interessiRisparmiati;
}

/// Versamento extra: riduce la rata oppure la durata.
Estinzione estingui(Mutuo m, Situazione sit, double versamento,
    {required bool riduciDurata}) {
  final prima = totaleInteressi(piano(sit.debito, m.tan, sit.mesi));
  final nuovo = max(0.0, sit.debito - versamento);
  if (nuovo <= 0) return Estinzione(0, 0, prima);
  final p = riduciDurata
      ? piano(nuovo, m.tan, sit.mesi, rataFissa: sit.rataMensile)
      : piano(nuovo, m.tan, sit.mesi);
  return Estinzione(
    riduciDurata ? sit.rataMensile : rata(nuovo, m.tan, sit.mesi),
    p.length,
    prima - totaleInteressi(p),
  );
}
