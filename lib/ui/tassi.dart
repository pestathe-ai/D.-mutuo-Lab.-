import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/calcoli.dart';
import '../core/formati.dart';
import '../core/modelli.dart';
import '../servizi.dart';
import 'app.dart';
import 'moduli.dart';
import 'pezzi.dart';

final sole24 = Uri.parse('https://mercati.ilsole24ore.com/tassi-e-valute/tassi/irs');

Future<void> apriSole(BuildContext c) async {
  final ok = await launchUrl(sole24, mode: LaunchMode.externalApplication)
      .catchError((_) => false);
  if (!ok && c.mounted) {
    ScaffoldMessenger.of(c).showSnackBar(
        const SnackBar(content: Text('Non riesco ad aprire il browser.')));
  }
}

class PaginaTassi extends StatelessWidget {
  const PaginaTassi({super.key, required this.archivio, required this.oggi});
  final Archivio archivio;
  final DateTime oggi;

  @override
  Widget build(BuildContext context) {
    final s = archivio.stato;
    final i = irsOggi(s.irs, s.bce);
    final v = valuta(s, oggi);
    final t = Theme.of(context);
    final storia = _storia(s, v?.sit.anni ?? 20);
    return RefreshIndicator(
      onRefresh: () => archivio.aggiornaTassi(forza: true),
      child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: margine,
          children: [
            Sezione(i.stimato ? 'IRS stimato oggi' : 'IRS', prima: true,
                azione: archivio.aggiornando
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : null),
            for (final d in durateIrs)
              if (i.valori[d] != null)
                Riga('$d anni', perc(i.valori[d]!),
                    nota: i.stimato ? 'letto: ${perc(s.irs.valori[d]!)}' : null),
            Nota(i.stimato
                ? 'Ultima lettura vera: ${data(s.irs.data)}${s.irs.fonte.isEmpty ? '' : ' (${s.irs.fonte})'}. Da allora seguo la curva ufficiale BCE, aggiornata al ${data(DateTime.parse(i.dataBce!))}.'
                : 'Lettura del ${data(s.irs.data)}${s.irs.fonte.isEmpty ? '' : ' (${s.irs.fonte})'}.'),
            if (archivio.erroreRete)
              const Nota('Non tutti i tassi sono aggiornati: uso gli ultimi salvati. Trascina in basso per riprovare.',
                  icona: Icons.wifi_off),
            const SizedBox(height: 16),
            OutlinedButton(
                onPressed: () => apri(context, ModuloIrs(archivio: archivio)),
                child: const Text('Inserisci l\'IRS a mano')),
            const SizedBox(height: 8),
            OutlinedButton.icon(
                onPressed: () => apriSole(context),
                icon: const Icon(Icons.open_in_new),
                label: const Text('Guarda l\'IRS sul Sole 24 Ore')),
            if (storia.length > 5) ...[
              const Sezione('Ultimo anno'),
              Text('IRS stimato per la durata che ti resta',
                  style: t.textTheme.bodyMedium
                      ?.copyWith(color: t.colorScheme.onSurfaceVariant)),
              const SizedBox(height: 12),
              Semantics(
                label: 'Da ${perc(storia.first.$2)} a ${perc(storia.last.$2)}',
                child: SizedBox(
                  height: 180,
                  child: CustomPaint(
                      size: Size.infinite,
                      painter: _Grafico(storia, v?.irsSoglia, t)),
                ),
              ),
            ],
            const Sezione('Hai un preventivo?'),
            Text(s.imp.offertaTan == null
                ? 'Inserisci il tasso proposto da una banca: vale più di ogni stima.'
                : 'Sto usando il preventivo al ${perc(s.imp.offertaTan!)} al posto della stima.'),
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: [
              OutlinedButton(
                  onPressed: () => apri(context, ModuloOfferta(archivio: archivio)),
                  child: Text(s.imp.offertaTan == null
                      ? 'Inserisci il preventivo'
                      : 'Modifica')),
              if (s.imp.offertaTan != null)
                TextButton(
                    onPressed: () => archivio
                        .salva(s.copia(imp: s.imp.con({'offertaTan': null}))),
                    child: const Text('Torna alla stima')),
            ]),
          ]),
    );
  }

  static List<(String, double)> _storia(Stato s, double durata) =>
      storiaIrs(s, durata);
}

/// IRS dell'ultimo anno, ricostruito dalla curva BCE sull'ultima lettura.
List<(String, double)> storiaIrs(Stato s, double durata) {
    // Gli IRS partono da 10 anni: sotto, la curva seguirebbe un'altra durata.
    final anni = max(durata, 10.0);
    final base = s.bce.al(s.irs.data);
    if (base == null) return const [];
    final scarto = interpola(s.irs.valori, anni) - interpola(base, anni);
    return [
      for (final d in s.bce.date) (d, interpola(s.bce.serie[d]!, anni) + scarto)
    ];
}

class _Grafico extends CustomPainter {
  _Grafico(this.p, this.soglia, this.t);
  final List<(String, double)> p;
  final double? soglia;
  final ThemeData t;

  @override
  void paint(Canvas c, Size z) {
    final cs = t.colorScheme;
    var lo = p.map((e) => e.$2).reduce(min), hi = p.map((e) => e.$2).reduce(max);
    // La soglia si mostra solo se è abbastanza vicina da non schiacciare la linea.
    final vicina = soglia != null && soglia! > lo - 1 && soglia! < hi + 1;
    if (vicina) {
      lo = min(lo, soglia!);
      hi = max(hi, soglia!);
    }
    final aria = max(0.05, (hi - lo) * 0.12);
    lo -= aria;
    hi += aria;
    const sx = 48.0, sotto = 24.0;
    final h = z.height - sotto, w = z.width - sx - 6;
    double y(double v) => h - (v - lo) / (hi - lo) * h;
    double x(int i) => sx + i / (p.length - 1) * w;
    void scrivi(String s, Offset o, {Color? col, TextAlign a = TextAlign.left}) {
      final tp = TextPainter(
          text: TextSpan(
              text: s,
              style: t.textTheme.bodySmall?.copyWith(color: col ?? cs.onSurfaceVariant)),
          textDirection: TextDirection.ltr)
        ..layout();
      tp.paint(c, a == TextAlign.right ? o - Offset(tp.width, 0) : o);
    }

    for (var k = 0; k <= 2; k++) {
      final v = lo + aria + (hi - lo - 2 * aria) * k / 2;
      c.drawLine(Offset(sx, y(v)), Offset(z.width, y(v)),
          Paint()..color = cs.outlineVariant);
      scrivi(perc(v), Offset(0, y(v) - 8));
    }
    if (vicina) {
      final pt = Paint()
        ..color = cs.tertiary
        ..strokeWidth = 1.5;
      for (var a = sx; a < z.width; a += 9) {
        c.drawLine(Offset(a, y(soglia!)), Offset(min(a + 5, z.width), y(soglia!)), pt);
      }
      scrivi('Soglia per cambiare', Offset(z.width, y(soglia!) - 20),
          col: cs.tertiary, a: TextAlign.right);
    }
    final path = Path()..moveTo(x(0), y(p[0].$2));
    for (var i = 1; i < p.length; i++) {
      path.lineTo(x(i), y(p[i].$2));
    }
    c.drawPath(
        path,
        Paint()
          ..color = cs.primary
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = 2.2);
    c.drawCircle(Offset(x(p.length - 1), y(p.last.$2)), 4.5, Paint()..color = cs.primary);
    scrivi(data(DateTime.parse(p.first.$1)), Offset(sx, h + 6));
    scrivi(data(DateTime.parse(p.last.$1)), Offset(z.width, h + 6), a: TextAlign.right);
  }

  @override
  bool shouldRepaint(_Grafico o) => o.p != p || o.soglia != soglia || o.t != t;
}
