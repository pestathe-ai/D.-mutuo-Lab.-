import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/calcoli.dart';
import '../core/formati.dart';
import '../core/proiezioni.dart';
import '../servizi.dart';
import 'pezzi.dart';
import 'tassi.dart';

class PaginaAnalisi extends StatefulWidget {
  const PaginaAnalisi({super.key, required this.archivio, required this.oggi});
  final Archivio archivio;
  final DateTime oggi;
  @override
  State<PaginaAnalisi> createState() => _PaginaAnalisiState();
}

class _PaginaAnalisiState extends State<PaginaAnalisi> {
  int _anni = 1;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Analisi e proiezioni')),
        body: SafeArea(
          child: ListenableBuilder(
              listenable: widget.archivio, builder: (c, _) => _corpo(c)),
        ),
      );

  String _segno(double v) => '${v < 0 ? '−' : ''}${euro(v.abs())}';

  String _punti(double v) => '${perc(v).replaceAll('%', '')} punti';

  Widget _corpo(BuildContext context) {
    final s = widget.archivio.stato;
    final v = valuta(s, widget.oggi);
    final t = Theme.of(context);
    if (v == null) {
      return ListView(padding: margine, children: const [
        Text('Non ci sono rate da analizzare.'),
      ]);
    }
    final rin = v.viaRinegozia;
    final c = v.scelto;
    final minimo = rin ? s.imp.minimoRinegoziaMese : s.imp.minimoSurrogaMese;
    final p = proietta(s, widget.oggi, _anni);
    final quando = _anni == 1 ? 'un anno' : '$_anni anni';

    final (titolo, testo) = switch (v.esito) {
      Esito.surroga when v.solido => (
          'Sì, e con margine',
          'La surroga conviene anche se la banca ti chiede fino a ${_punti(v.margine!)} più della mia stima.'
        ),
      Esito.surroga => (
          'Sì, ma di poco',
          'Basta che la banca chieda ${_punti(v.margine!)} più della mia stima e scendi sotto il minimo che hai scelto. Prima di decidere serve un preventivo.'
        ),
      Esito.rinegozia => (
          'Vale una richiesta',
          v.fattibile
              ? 'Per la surroga il risparmio è poco, ma chiedere alla tua banca costa solo una lettera.'
              : 'La surroga è difficile da ottenere, ma puoi chiedere un tasso migliore alla tua banca.'
        ),
      Esito.attendi when c.netto <= 0 => (
          'No, sei messo meglio così',
          'Il tuo tasso è più basso di quello che otterresti oggi.'
        ),
      Esito.attendi => (
          'Non ancora',
          'Il risparmio c\'è, ma è sotto il minimo di ${euro(minimo)} al mese.'
        ),
    };

    return ListView(padding: margine, children: [
      const Sezione('Oggi ne vale la pena?', prima: true),
      Text(titolo, style: t.textTheme.headlineMedium),
      const SizedBox(height: 8),
      Text(testo, style: t.textTheme.bodyLarge),
      const SizedBox(height: 12),
      Riga('Risparmio netto al mese', _segno(c.netto / v.sit.mesi), forte: true),
      Riga('In totale', _segno(c.netto), nota: 'Sulle ${v.sit.mesi} rate che restano'),
      if (c.detrazionePersa > 1)
        Riga('Detrazione persa', _segno(-c.detrazionePersa), nota: 'Già tolta dal risparmio'),
      if (v.fattibile && v.tanMassimo != null)
        Riga('Tasso massimo da accettare', perc(v.tanMassimo!),
            forte: true,
            nota: 'Con un preventivo di surroga sopra questo TAN non ne vale la pena'),
      const Sezione('E se aspettassi?'),
      SizedBox(
        width: double.infinity,
        child: SegmentedButton<int>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: 1, label: Text('1 anno')),
            ButtonSegment(value: 2, label: Text('2 anni')),
            ButtonSegment(value: 3, label: Text('3 anni')),
          ],
          selected: {_anni},
          onSelectionChanged: (x) => setState(() => _anni = x.first),
        ),
      ),
      const SizedBox(height: 16),
      if (p == null)
        const Text('Fra così tanto tempo il mutuo sarà quasi finito: cambiarlo non avrebbe senso.')
      else ...[
        Text(_attesa(v, p, quando), style: t.textTheme.bodyLarge),
        if (p.oscillazione != null) ...[
          const SizedBox(height: 20),
          Text('IRS per la durata che ti resta',
              style: t.textTheme.bodyMedium
                  ?.copyWith(color: t.colorScheme.onSurfaceVariant)),
          const SizedBox(height: 8),
          Semantics(
            label: 'Ultimo anno e fascia possibile fra $quando: da '
                '${perc(p.scenari.first.irs)} a ${perc(p.scenari.last.irs)}',
            child: SizedBox(
              height: 210,
              child: CustomPaint(
                size: Size.infinite,
                painter: _Ventaglio(
                    storiaIrs(s, v.sit.anni).map((e) => e.$2).toList(),
                    p, v.irsSoglia, t),
              ),
            ),
          ),
        ],
        const SizedBox(height: 16),
        Text('Quanto risparmieresti cambiando fra $quando',
            style: t.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
        for (final x in p.scenari)
          Riga(x.nome, x.alMese < 1 ? 'Niente' : '${euro(x.alMese)} al mese',
              nota: 'IRS ${perc(x.irs)}${x.alMese < 1 ? '' : ', ${euro(x.totale)} in tutto'}'),
        if (p.oscillazione == null)
          const Nota('Mancano i dati BCE dell\'ultimo anno: apri Tassi e trascina in basso per scaricarli.'),
      ],
      const Sezione('Come leggere le proiezioni'),
      const Text('Nessuno sa dove andranno i tassi: questi sono scenari, non previsioni.'),
      const Nota('La fascia segue le oscillazioni dell\'ultimo anno. Se restano simili, circa 2 volte su 3 l\'IRS finirà lì dentro.',
          icona: Icons.show_chart),
      const Nota('L\'attesa del mercato si ricava dalla curva ufficiale BCE. È quello che i prezzi di oggi incorporano, e spesso cambia.',
          icona: Icons.account_balance_outlined),
      const Nota('Spread, valore della casa e, se il tuo mutuo è variabile, il tasso che paghi restano fermi a oggi.'),
    ]);
  }

  String _attesa(Verdetto v, Proiezione p, String quando) {
    if (v.esito != Esito.attendi) {
      final costo = p.costoAttesa;
      if (costo == null || costo <= 0) {
        return 'Aspettare $quando, a tassi fermi, non ti costerebbe quasi nulla.';
      }
      final calo = p.caloCheRipaga;
      return 'Se i tassi restano fermi, rimandare di $quando ti costa circa ${euro(costo)}. '
          '${calo == null ? 'Nessun calo realistico ripagherebbe l\'attesa.' : 'Aspettare conviene solo se intanto l\'IRS scende di almeno ${_punti(calo)}.'}';
    }
    if (v.irsSoglia == null) {
      return 'Con il tuo debito e la tua durata il risparmio non arriva al minimo che hai scelto, nemmeno con tassi molto bassi.';
    }
    final base =
        'Oggi ti converrebbe muoverti con l\'IRS al ${perc(v.irsSoglia!)}, contro il ${perc(v.irsAttuale!)} attuale.';
    final pr = p.probabilita;
    if (pr == null) return base;
    return '$base ${pr < 5 ? 'Che succeda entro $quando è molto improbabile.' : 'Che succeda entro $quando ha circa $pr probabilità su 100, se i tassi oscillano come nell\'ultimo anno.'}';
  }
}

/// Ultimo anno a sinistra, fascia possibile a destra.
class _Ventaglio extends CustomPainter {
  _Ventaglio(this.storia, this.p, this.soglia, this.t);
  final List<double> storia;
  final Proiezione p;
  final double? soglia;
  final ThemeData t;

  @override
  void paint(Canvas c, Size z) {
    final cs = t.colorScheme;
    if (storia.length < 2 || p.oscillazione == null) return;
    final ora = storia.last;
    final centro = p.attesa ?? 0;
    double banda(double a) => p.oscillazione! * sqrt(a);
    double medio(double a) => ora + centro * a / p.anni;
    final fine = p.anni.toDouble();

    var lo = min(storia.reduce(min), medio(fine) - banda(fine));
    var hi = max(storia.reduce(max), medio(fine) + banda(fine));
    final vicina = soglia != null && soglia! > lo - 0.8 && soglia! < hi + 0.8;
    if (vicina) {
      lo = min(lo, soglia!);
      hi = max(hi, soglia!);
    }
    final aria = (hi - lo) * 0.08;
    lo -= aria;
    hi += aria;

    final scala = MediaQueryData.fromView(
            WidgetsBinding.instance.platformDispatcher.views.first)
        .textScaler;
    TextPainter tp(String s, [Color? col]) => TextPainter(
        text: TextSpan(
            text: s,
            style: t.textTheme.bodySmall
                ?.copyWith(color: col ?? cs.onSurfaceVariant)),
        textScaler: scala,
        textDirection: TextDirection.ltr)
      ..layout();
    final sx = tp(perc(hi)).width + 8;
    final sotto = tp('0').height + 8;
    final h = z.height - sotto, w = z.width - sx;
    final xOra = sx + w * (p.anni == 1 ? 0.5 : p.anni == 2 ? 0.38 : 0.3);
    double y(double v) => h - (v - lo) / (hi - lo) * h;
    double xf(double a) => xOra + a / fine * (z.width - xOra);

    for (var k = 0; k <= 2; k++) {
      final v = lo + aria + (hi - lo - 2 * aria) * k / 2;
      c.drawLine(Offset(sx, y(v)), Offset(z.width, y(v)),
          Paint()..color = cs.outlineVariant);
      final e = tp(perc(v));
      e.paint(c, Offset(0, y(v) - e.height / 2));
    }

    const passi = 24;
    final area = Path()..moveTo(xOra, y(ora));
    for (var i = 1; i <= passi; i++) {
      final a = fine * i / passi;
      area.lineTo(xf(a), y(medio(a) + banda(a)));
    }
    for (var i = passi; i >= 1; i--) {
      final a = fine * i / passi;
      area.lineTo(xf(a), y(medio(a) - banda(a)));
    }
    area.close();
    c.drawPath(area, Paint()..color = cs.primary.withValues(alpha: 0.16));

    void tratteggio(Offset a, Offset b, Color col, double sp) {
      final d = (b - a).distance;
      final u = (b - a) / d;
      final pt = Paint()
        ..color = col
        ..strokeWidth = sp;
      for (var q = 0.0; q < d; q += 9) {
        c.drawLine(a + u * q, a + u * min(q + 5, d), pt);
      }
    }

    tratteggio(Offset(xOra, y(ora)), Offset(z.width, y(medio(fine))), cs.primary, 2);
    final linea = Path()..moveTo(sx, y(storia.first));
    for (var i = 1; i < storia.length; i++) {
      linea.lineTo(sx + i / (storia.length - 1) * (xOra - sx), y(storia[i]));
    }
    c.drawPath(
        linea,
        Paint()
          ..color = cs.primary
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = 2.2);
    c.drawCircle(Offset(xOra, y(ora)), 4.5, Paint()..color = cs.primary);

    if (vicina) {
      tratteggio(Offset(sx, y(soglia!)), Offset(z.width, y(soglia!)), cs.tertiary, 1.5);
      final e = tp('Soglia per cambiare', cs.tertiary);
      final sopra = y(soglia!) - e.height - 2;
      e.paint(c, Offset(sx + 4, sopra < 0 ? y(soglia!) + 2 : sopra));
    }

    final oggi = tp('Oggi');
    oggi.paint(c, Offset(xOra - oggi.width / 2, h + 6));
    tp('Un anno fa').paint(c, Offset(sx, h + 6));
    final f = tp(p.anni == 1 ? 'Fra 1 anno' : 'Fra ${p.anni} anni');
    f.paint(c, Offset(z.width - f.width, h + 6));
  }

  @override
  bool shouldRepaint(_Ventaglio o) =>
      o.p != p || o.soglia != soglia || o.t != t || o.storia != storia;
}
