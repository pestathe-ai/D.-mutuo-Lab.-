import 'package:material_ui/material_ui.dart';

import '../core/calcoli.dart';
import '../core/formati.dart';
import '../core/modelli.dart';
import '../servizi.dart';
import 'app.dart';
import 'moduli.dart';
import 'pezzi.dart';

class PaginaMutuo extends StatefulWidget {
  const PaginaMutuo({super.key, required this.archivio, required this.oggi});
  final Archivio archivio;
  final DateTime oggi;
  @override
  State<PaginaMutuo> createState() => _PaginaMutuoState();
}

class _PaginaMutuoState extends State<PaginaMutuo> {
  final _extra = TextEditingController(text: '10.000');
  bool _durata = true;

  @override
  void dispose() {
    _extra.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.archivio.stato.mutuo!;
    final sit = situazione(m, widget.oggi);
    final p = piano(sit.debito, m.tan, sit.mesi);
    final modifica = TextButton(
        onPressed: () => apri(context, ModuloMutuo(archivio: widget.archivio)),
        child: const Text('Modifica'));
    if (p.isEmpty) {
      return ListView(padding: margine, children: [
        Sezione('Nessuna rata da pagare', azione: modifica),
      ]);
    }
    final extra = leggiEuro(_extra.text);
    final valido = extra != null && extra > 0;
    final e = valido
        ? estingui(m, sit, extra, riduciDurata: _durata)
        : null;
    final t = Theme.of(context).textTheme;
    return ListView(padding: margine, children: [
      Sezione(m.tipo == TipoTasso.fisso ? 'Tasso fisso' : 'Tasso variabile', prima: true,
          azione: modifica),
      Riga('Tasso (TAN)', perc(m.tan)),
      Riga('Rata', euroCent(sit.rataMensile)),
      Riga('Debito residuo', euro(sit.debito)),
      Riga('Interessi ancora da pagare', euro(totaleInteressi(p))),
      Riga('Mancano', durata(sit.mesi)),
      if (m.tipo == TipoTasso.variabile)
        const Nota('Il piano usa il tasso di oggi. Aggiornalo quando cambia la rata.'),
      const Sezione('Se versassi di più'),
      TextField(
        controller: _extra,
        keyboardType: TextInputType.number,
        decoration: InputDecoration(
          labelText: 'Versamento extra',
          suffixText: '€',
          errorText: valido ? null : 'Scrivi un importo, per esempio 10.000',
        ),
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: 12),
      SizedBox(
        width: double.infinity,
        child: SegmentedButton<bool>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: true, label: Text('Finisci prima')),
            ButtonSegment(value: false, label: Text('Rata più bassa')),
          ],
          selected: {_durata},
          onSelectionChanged: (x) => setState(() => _durata = x.first),
        ),
      ),
      const SizedBox(height: 8),
      if (e != null && e.mesi == 0)
        Riga('Mutuo estinto, interessi risparmiati', euro(e.interessiRisparmiati), forte: true)
      else if (e != null) ...[
        if (_durata)
          Riga('Finisci prima di', durata(sit.mesi - e.mesi))
        else
          Riga('Nuova rata', euroCent(e.nuovaRata)),
        Riga('Interessi risparmiati', euro(e.interessiRisparmiati), forte: true),
      ],
      const Nota('Per i mutui casa stipulati dal 2 febbraio 2007 non ci sono penali di estinzione anticipata.'),
      const Sezione('Piano anno per anno'),
      Table(
        columnWidths: const {0: FlexColumnWidth(0.8)},
        defaultVerticalAlignment: TableCellVerticalAlignment.middle,
        children: [
          _rigaTab(['Anno', 'Interessi', 'Capitale', 'Residuo'],
              t.bodySmall!.copyWith(fontWeight: FontWeight.w700)),
          for (final a in _perAnno(p))
            _rigaTab(a, t.bodyMedium!.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()])),
        ],
      ),
    ]);
  }

  List<List<String>> _perAnno(List<RigaPiano> p) {
    final primo = prossimaRata(widget.archivio.stato.mutuo!.giornoRata, widget.oggi);
    final anni = <int, List<double>>{};
    for (final r in p) {
      final anno = DateTime(primo.year, primo.month + r.numero - 1).year;
      final x = anni[anno] ??= [0, 0, 0];
      x[0] += r.interessi;
      x[1] += r.capitale;
      x[2] = r.residuo;
    }
    String n(double v) => perCampo(v.roundToDouble());
    return [
      for (final a in anni.entries) ['${a.key}', ...a.value.map(n)]
    ];
  }

  TableRow _rigaTab(List<String> v, TextStyle s) => TableRow(
        decoration: BoxDecoration(
            border: Border(
                bottom: BorderSide(
                    color: Theme.of(context).colorScheme.outlineVariant))),
        children: [
          for (final (i, x) in v.indexed)
            Padding(
              padding: EdgeInsets.fromLTRB(i == 0 ? 0 : 10, 10, 0, 10),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: i == 0 ? Alignment.centerLeft : Alignment.centerRight,
                child: Text(x, style: s, maxLines: 1),
              ),
            )
        ],
      );
}
