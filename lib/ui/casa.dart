import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/calcoli.dart';
import '../core/formati.dart';
import '../core/modelli.dart';
import '../servizi.dart';
import 'app.dart';
import 'moduli.dart';
import 'pezzi.dart';

const nomiUso = {
  UsoCasa.primaCasa: 'Ci abito',
  UsoCasa.secondaCasa: 'Seconda casa',
  UsoCasa.affitto: 'Affittata',
};
const nomiStato = {
  StatoCasa.daRistrutturare: 'Da ristrutturare',
  StatoCasa.buono: 'Buono stato',
  StatoCasa.ristrutturato: 'Ristrutturata',
};
const nomiTipo = {
  TipoCasa.appartamento: 'Appartamento',
  TipoCasa.villetta: 'Villetta',
  TipoCasa.villa: 'Villa',
  TipoCasa.altro: 'Altro',
};

Future<void> condividi(String nome, String testo) async {
  final d = await getTemporaryDirectory();
  final f = File('${d.path}/$nome');
  await f.writeAsString(testo);
  await SharePlus.instance.share(ShareParams(files: [XFile(f.path)]));
}

String csvSpese(List<Spesa> s) {
  String q(String x) => '"${x.replaceAll('"', '""')}"';
  return '\uFEFF${[
    'Data;Voce;Categoria;Importo;Detraibile',
    for (final x in s)
      '${data(x.data)};${q(x.voce)};${q(x.categoria)};'
          '${x.importo.toStringAsFixed(2).replaceAll('.', ',')};${x.detraibile ? 'sì' : 'no'}'
  ].join('\r\n')}';
}

class PaginaCasa extends StatelessWidget {
  const PaginaCasa({super.key, required this.archivio, required this.oggi});
  final Archivio archivio;
  final DateTime oggi;

  @override
  Widget build(BuildContext context) {
    final s = archivio.stato;
    final c = s.casa;
    final sit = situazione(s.mutuo!, oggi);
    final l = ltv(s, sit.debito);
    final spese = [...s.spese]..sort((a, b) => b.data.compareTo(a.data));
    final anni = <int, double>{};
    for (final x in spese) {
      anni[x.data.year] = (anni[x.data.year] ?? 0) + x.importo;
    }
    return ListView(padding: margine, children: [
      Sezione(c.comune.isEmpty ? 'Immobile' : c.comune, prima: true,
          azione: TextButton(
              onPressed: () => apri(context, ModuloCasa(archivio: archivio)),
              child: const Text('Modifica'))),
      Riga('Valore stimato',
          c.valoreStimato == null ? 'Da inserire' : euro(c.valoreStimato!),
          nota: c.valore == null && c.valoreStimato != null
              ? 'Metri quadri per prezzo della zona, corretto per lo stato'
              : null),
      if (l != null)
        Riga('Debito sul valore', perc(l, 0),
            nota: l > ltvMassimo
                ? 'Sopra l\'80% la surroga è difficile'
                : 'Entro l\'80%, il limite abituale per la surroga'),
      Riga('Classe energetica', c.classe ?? 'Da inserire',
          nota: c.green ? 'A o B: puoi chiedere i mutui green' : null),
      Riga('Tipo e uso', '${nomiTipo[c.tipo]}, ${nomiUso[c.uso]!.toLowerCase()}'),
      Riga('Stato', nomiStato[c.stato]!),
      Sezione('Spese e ricevute',
          azione: spese.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Esporta in CSV',
                  icon: const Icon(Icons.ios_share),
                  onPressed: () => condividi('spese-casa.csv', csvSpese(spese)))),
      if (spese.isEmpty)
        const Text('Segna qui polizza, perizie, notaio e lavori. A fine anno esporti l\'elenco per la dichiarazione.'),
      for (final a in anni.entries) Riga('Totale ${a.key}', euro(a.value), forte: true),
      for (final x in spese)
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(x.voce),
          subtitle: Text(
              '${data(x.data)}, ${x.categoria}${x.detraibile ? ', detraibile' : ''}'),
          trailing: Text(euroCent(x.importo),
              style: Theme.of(context).textTheme.bodyLarge),
          onTap: () => apri(context, ModuloSpesa(archivio: archivio, spesa: x)),
        ),
      const SizedBox(height: 16),
      Align(
        alignment: Alignment.centerLeft,
        child: OutlinedButton.icon(
          onPressed: () => apri(context, ModuloSpesa(archivio: archivio)),
          icon: const Icon(Icons.add),
          label: const Text('Aggiungi spesa'),
        ),
      ),
    ]);
  }
}
