import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/calcoli.dart';
import '../core/formati.dart';
import '../servizi.dart';
import 'analisi.dart';
import 'app.dart';
import 'moduli.dart';
import 'pezzi.dart';

class PaginaOggi extends StatelessWidget {
  const PaginaOggi(
      {super.key, required this.archivio, required this.oggi, required this.vai});
  final Archivio archivio;
  final DateTime oggi;
  final ValueChanged<int> vai;

  @override
  Widget build(BuildContext context) {
    final s = archivio.stato;
    final v = valuta(s, oggi);
    final t = Theme.of(context);
    if (v == null) {
      return ListView(padding: margine, children: [
        Text('Mutuo finito', style: t.textTheme.headlineMedium),
        const SizedBox(height: 8),
        const Text('Secondo i dati inseriti non restano rate da pagare.'),
        const SizedBox(height: 24),
        OutlinedButton(
            onPressed: () => apri(context, ModuloMutuo(archivio: archivio)),
            child: const Text('Controlla i dati')),
      ]);
    }
    final conRinegozia = v.viaRinegozia;
    final c = v.scelto;
    final minimo =
        conRinegozia ? s.imp.minimoRinegoziaMese : s.imp.minimoSurrogaMese;
    final irs = irsOggi(s.irs, s.bce);
    final (titolo, testo) = switch (v.esito) {
      Esito.surroga => (
          'Chiedi la surroga',
          'Con un fisso intorno al ${perc(c.tan)} la rata scenderebbe di circa ${euro(c.alMese)} al mese: in tutto risparmieresti ${euro(c.netto)} netti.'
        ),
      Esito.rinegozia => (
          'Prova a rinegoziare',
          'Se la tua banca arrivasse al ${perc(c.tan)}, risparmieresti circa ${euro(c.alMese)} al mese: in tutto ${euro(c.netto)} netti.'
        ),
      Esito.attendi when c.netto <= 0 => (
          'Tieni il tuo mutuo',
          'Oggi otterresti circa il ${perc(c.tan)}, più del tuo ${perc(s.mutuo!.tan)}. Cambiare ti costerebbe di più.'
        ),
      Esito.attendi => (
          'Aspetta ancora',
          'Cambiando ora risparmieresti circa ${euro(c.netto / v.sit.mesi)} al mese, meno dei ${euro(minimo)} da cui ne vale la pena.'
        ),
    };
    final conviene = v.esito != Esito.attendi;
    final sfondo = conviene ? blu : t.colorScheme.surfaceContainerHigh;
    final sopra = conviene ? Colors.white : t.colorScheme.onSurface;

    return RefreshIndicator(
      onRefresh: () => archivio.aggiornaTassi(forza: true),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: margine,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
            decoration: BoxDecoration(
                color: sfondo, borderRadius: BorderRadius.circular(16)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(titolo, style: t.textTheme.headlineMedium?.copyWith(color: sopra)),
              const SizedBox(height: 8),
              Text(testo, style: t.textTheme.bodyLarge?.copyWith(color: sopra)),
              const SizedBox(height: 24),
              Righello(
                tuo: s.mutuo!.tan,
                ottenibile: v.tasso.tan,
                colore: sopra,
                evidenza: conviene
                    ? arancio
                    : t.colorScheme.tertiary,
              ),
            ]),
          ),
          if (conviene) ...[
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () => apri(context, Passi(verdetto: v)),
              icon: const Icon(Icons.checklist),
              label: Text(v.esito == Esito.surroga
                  ? 'Come fare la surroga'
                  : 'Come rinegoziare'),
            ),
          ],
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () =>
                apri(context, PaginaAnalisi(archivio: archivio, oggi: oggi)),
            icon: const Icon(Icons.query_stats),
            label: const Text('Analisi e proiezioni'),
          ),
          const Sezione('Quando ti avviso'),
          if (conviene)
            const Text('La soglia è già superata. Ti ricordo l\'occasione una volta al mese finché resta valida.')
          else if (v.tasso.daOfferta)
            const Text('Sto usando il tuo preventivo. Quando scade, torna alla stima nella pagina Tassi.')
          else if (v.irsSoglia == null)
            const Text('Con questo debito e questa durata il risparmio non può arrivare alla soglia che hai scelto. Puoi abbassarla nelle impostazioni.')
          else
            Text.rich(TextSpan(children: [
              const TextSpan(text: 'Quando l\'IRS per la tua durata scende al '),
              TextSpan(
                  text: perc(v.irsSoglia!),
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              TextSpan(
                  text: ' o meno. Oggi è al ${perc(v.irsAttuale!)}${irs.stimato ? ' (stima)' : ''}.'),
            ])),
          const Sezione('Prossima rata'),
          Riga(data(prossimaRata(s.mutuo!.giornoRata, oggi)),
              euroCent(v.sit.rataMensile), forte: true),
          Riga('Debito residuo', euro(v.sit.debito)),
          Riga('Mancano', durata(v.sit.mesi)),
          const Sezione('Come ho stimato il tasso'),
          for (final x in v.tasso.voci)
            Riga(x.nome,
                x == v.tasso.voci.first ? perc(x.punti) : punti(x.punti)),
          Riga('Tasso ottenibile', perc(v.tasso.tan), forte: true),
          for (final m in v.motivi) Nota(m),
          if (s.casa.valoreStimato == null)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                  onPressed: () => apri(context, ModuloCasa(archivio: archivio)),
                  child: const Text('Aggiungi i dati della casa')),
            ),
          const Nota(
              'È una stima, non un\'offerta: il tasso vero lo decide la banca. Se hai un preventivo, inseriscilo in Tassi.'),
          const SizedBox(height: 40),
          Text('un\'app Dom Studio',
              textAlign: TextAlign.center,
              style: t.textTheme.bodySmall?.copyWith(
                  fontFamily: 'Sora', color: t.colorScheme.onSurfaceVariant)),
        ],
      ),
    );
  }
}

/// I due tassi sulla stessa scala: la distanza è quello che puoi guadagnare.
class Righello extends StatelessWidget {
  const Righello(
      {super.key,
      required this.tuo,
      required this.ottenibile,
      required this.colore,
      required this.evidenza});
  final double tuo, ottenibile;
  final Color colore, evidenza;

  @override
  Widget build(BuildContext context) {
    final stile = Theme.of(context).textTheme.bodyMedium!.copyWith(color: colore);
    final forte = stile.copyWith(fontWeight: FontWeight.w700);
    final tuoPrima = tuo <= ottenibile;
    Widget voce(String nome, double v, CrossAxisAlignment a) => Column(
            crossAxisAlignment: a,
            children: [Text(perc(v), style: forte), Text(nome, style: stile)]);
    final voci = [
      voce('Il tuo tasso', tuo, tuoPrima ? CrossAxisAlignment.start : CrossAxisAlignment.end),
      voce('Ottenibile oggi', ottenibile, tuoPrima ? CrossAxisAlignment.end : CrossAxisAlignment.start),
    ];
    return Semantics(
      label: 'Il tuo tasso ${perc(tuo)}, ottenibile oggi ${perc(ottenibile)}',
      excludeSemantics: true,
      child: Column(children: [
        SizedBox(
          height: 28,
          width: double.infinity,
          child: CustomPaint(
              painter: _PittoreRighello(tuo, ottenibile, colore, evidenza)),
        ),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: tuoPrima ? voci : voci.reversed.toList(),
        ),
      ]),
    );
  }
}

class _PittoreRighello extends CustomPainter {
  _PittoreRighello(this.tuo, this.ott, this.colore, this.evidenza);
  final double tuo, ott;
  final Color colore, evidenza;

  @override
  void paint(Canvas c, Size z) {
    // Scala: almeno 2 punti, così una differenza piccola appare piccola.
    final centro = (tuo + ott) / 2;
    final meta = max(1.0, (tuo - ott).abs() / 2 * 1.15);
    double x(double v) => 8 + (v - centro + meta) / (2 * meta) * (z.width - 16);
    final y = z.height / 2;
    final linea = Paint()
      ..color = colore.withValues(alpha: 0.45)
      ..strokeWidth = 1.5;
    c.drawLine(Offset(0, y), Offset(z.width, y), linea);
    for (var v = ((centro - meta) * 4).ceil() / 4; v <= centro + meta; v += 0.25) {
      final intero = (v - v.roundToDouble()).abs() < 1e-6;
      final h = intero ? 7.0 : 3.5;
      c.drawLine(Offset(x(v), y - h), Offset(x(v), y + h), linea);
    }
    c.drawLine(
        Offset(x(tuo), y),
        Offset(x(ott), y),
        Paint()
          ..color = evidenza
          ..strokeWidth = 5);
    c.drawCircle(Offset(x(tuo), y), 8, Paint()..color = colore);
    c.drawCircle(Offset(x(ott), y), 8, Paint()..color = evidenza);
  }

  @override
  bool shouldRepaint(_PittoreRighello o) =>
      o.tuo != tuo || o.ott != ott || o.colore != colore || o.evidenza != evidenza;
}

class Passi extends StatelessWidget {
  const Passi({super.key, required this.verdetto});
  final Verdetto verdetto;

  @override
  Widget build(BuildContext context) {
    final v = verdetto;
    final surroga = v.esito == Esito.surroga;
    final t = Theme.of(context).textTheme;
    final passi = surroga
        ? [
            ('Chiedi il conteggio alla tua banca', 'Debito residuo aggiornato e copia del contratto. Dovrebbe risultare circa ${euro(v.sit.debito)}.'),
            ('Raccogli almeno tre preventivi', 'Punta a un fisso vicino al ${perc(v.tasso.tan)} per ${durata(v.sit.mesi)}. Confronta il TAEG, non solo il TAN.'),
            ('Mostrali alla tua banca', 'Prima di spostarti chiedi di rinegoziare: a volte basta e fai prima.'),
            ('Scegli e fai partire la surroga', 'Le banche si coordinano fra loro. Per legge perizia, istruttoria e notaio non sono a tuo carico.'),
            ('Controlla la polizza casa', 'Verifica se quella attuale resta valida con la nuova banca.'),
          ]
        : [
            ('Prepara i numeri', 'Il mercato oggi è intorno al ${perc(v.tasso.tan)}. Un preventivo scritto di un\'altra banca pesa più di una stima.'),
            ('Scrivi alla tua banca', 'Chiedi la rinegoziazione del tasso indicando la cifra a cui punti: ${perc(v.rinegozia.tan)}.'),
            ('Aspetta la proposta', 'La banca può rifiutare. L\'accordo si firma senza notaio.'),
            ('Aggiorna l\'app', 'Quando il tasso cambia, inserisci i nuovi dati in Mutuo.'),
          ];
    return Scaffold(
      appBar: AppBar(title: Text(surroga ? 'Fare la surroga' : 'Rinegoziare')),
      body: ListView(padding: margine, children: [
        for (final (i, p) in passi.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 24),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(
                  width: 32, child: Text('${i + 1}', style: t.titleLarge)),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(p.$1, style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text(p.$2, style: t.bodyLarge),
                ]),
              ),
            ]),
          ),
        const Nota('Informazioni generali: per il tuo caso senti la banca o un consulente.'),
      ]),
    );
  }
}
