import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../core/calcoli.dart';
import '../core/formati.dart';
import '../core/modelli.dart';
import '../servizi.dart';
import 'casa.dart';
import 'pezzi.dart';
import 'tassi.dart';

class _Campo extends StatelessWidget {
  const _Campo(this.c, this.nome,
      {this.aiuto, this.suffisso, this.valida, this.testo = false, this.cambia});
  final TextEditingController c;
  final String nome;
  final String? aiuto, suffisso;
  final String? Function(String)? valida;
  final bool testo;
  final VoidCallback? cambia;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 16),
        child: TextFormField(
          controller: c,
          keyboardType: testo
              ? TextInputType.text
              : const TextInputType.numberWithOptions(decimal: true),
          textInputAction: TextInputAction.next,
          autovalidateMode: AutovalidateMode.onUnfocus,
          decoration: InputDecoration(
              labelText: nome,
              helperText: aiuto,
              helperMaxLines: 3,
              errorMaxLines: 3,
              suffixText: suffisso),
          validator: valida == null ? null : (v) => valida!(v ?? ''),
          onChanged: cambia == null ? null : (_) => cambia!(),
        ),
      );
}

class _Data extends StatelessWidget {
  const _Data(this.nome, this.valore, this.scelta,
      {required this.da, required this.a, this.togli});
  final String nome;
  final DateTime? valore;
  final ValueChanged<DateTime> scelta;
  final DateTime da, a;
  final VoidCallback? togli;
  @override
  Widget build(BuildContext context) => ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(nome),
        subtitle: Text(valore == null ? 'Tocca per scegliere' : data(valore!)),
        trailing: valore != null && togli != null
            ? IconButton(
                tooltip: 'Togli la data', icon: const Icon(Icons.close), onPressed: togli)
            : const Icon(Icons.calendar_today_outlined),
        onTap: () async {
          var iniziale = valore ?? DateTime.now();
          if (iniziale.isBefore(da)) iniziale = da;
          if (iniziale.isAfter(a)) iniziale = a;
          final d = await showDatePicker(
              context: context, initialDate: iniziale, firstDate: da, lastDate: a);
          if (d != null) scelta(d);
        },
      );
}

class _Scelta<T> extends StatelessWidget {
  const _Scelta(this.nome, this.valori, this.valore, this.cambia, {super.key});
  final String nome;
  final Map<T, String> valori;
  final T? valore;
  final ValueChanged<T?> cambia;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 16),
        child: DropdownButtonFormField<T>(
          initialValue: valore,
          isExpanded: true,
          decoration: InputDecoration(labelText: nome),
          items: [
            for (final e in valori.entries)
              DropdownMenuItem(value: e.key, child: Text(e.value))
          ],
          onChanged: cambia,
        ),
      );
}

class _Modulo extends StatelessWidget {
  const _Modulo(this.titolo, this.chiave, this.figli, this.salva, {this.azioni});
  final String titolo;
  final GlobalKey<FormState> chiave;
  final List<Widget> figli;
  final Future<void> Function() salva;
  final List<Widget>? azioni;
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(titolo), actions: azioni),
        body: SafeArea(
          child: Form(
            key: chiave,
            child: SingleChildScrollView(
              padding: margine,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                ...figli,
                const SizedBox(height: 24),
                FilledButton(
                    onPressed: () {
                      if (chiave.currentState!.validate()) {
                        salva();
                      } else {
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                            content: Text('Controlla i campi segnati in rosso.')));
                      }
                    },
                    child: const Text('Salva')),
              ]),
            ),
          ),
        ),
      );
}

String? Function(String) _euroTra(double lo, double hi, String esempio,
        {bool facoltativo = false}) =>
    (s) {
      if (facoltativo && s.trim().isEmpty) return null;
      final v = leggiEuro(s);
      return v == null || v < lo || v > hi ? 'Scrivi un importo, per esempio $esempio' : null;
    };
String? Function(String) _tassoTra(double lo, double hi) => (s) {
      final v = leggiTasso(s);
      return v == null || v < lo || v > hi
          ? 'Scrivi un tasso fra ${perc(lo, 0)} e ${perc(hi, 0)}, per esempio 3,45'
          : null;
    };
String? Function(String) _interoTra(int lo, int hi) => (s) {
      final v = int.tryParse(s.trim());
      return v == null || v < lo || v > hi ? 'Scrivi un numero fra $lo e $hi' : null;
    };

class ModuloMutuo extends StatefulWidget {
  const ModuloMutuo({super.key, required this.archivio});
  final Archivio archivio;
  @override
  State<ModuloMutuo> createState() => _ModuloMutuoState();
}

class _ModuloMutuoState extends State<ModuloMutuo> {
  final _f = GlobalKey<FormState>();
  late final Mutuo? _m = widget.archivio.stato.mutuo;
  late final _sit = _m == null ? null : situazione(_m, DateTime.now());
  late final _debito = TextEditingController(
      text: _sit == null ? '' : perCampo((_sit.debito * 100).round() / 100));
  late final _mesi = TextEditingController(text: _sit == null ? '' : '${_sit.mesi}');
  late final _tan = TextEditingController(text: perCampo(_m?.tan, 2));
  late final _giorno =
      TextEditingController(text: _m == null ? '1' : '${_m.giornoRata}');
  late var _tipo = _m?.tipo ?? TipoTasso.fisso;
  late var _detr = _m?.detraibile ?? false;
  late var _pol = _m?.scadenzaPolizza;

  @override
  void dispose() {
    for (final c in [_debito, _mesi, _tan, _giorno]) {
      c.dispose();
    }
    super.dispose();
  }

  double? get _rata {
    final d = leggiEuro(_debito.text), t = leggiTasso(_tan.text);
    final m = int.tryParse(_mesi.text.trim());
    return d == null || t == null || m == null || m < 1 || m > 480 || t > 20
        ? null
        : rata(d, t, m);
  }

  Future<void> _salva() async {
    final nuovo = _m == null;
    final nav = Navigator.of(context);
    await widget.archivio.salva(widget.archivio.stato.copia(
        mutuo: Mutuo(
      debito: leggiEuro(_debito.text)!,
      dataDebito: DateTime.now(),
      mesi: int.parse(_mesi.text.trim()),
      tipo: _tipo,
      tan: leggiTasso(_tan.text)!,
      giornoRata: int.parse(_giorno.text.trim()),
      detraibile: _detr,
      scadenzaPolizza: _pol,
    )));
    if (nuovo) {
      await chiediPermessoNotifiche().catchError((_) => false);
      nav.pushReplacement(MaterialPageRoute(
          builder: (_) => ModuloCasa(archivio: widget.archivio)));
    } else {
      nav.pop();
    }
  }

  @override
  Widget build(BuildContext context) => _Modulo('Dati del mutuo', _f, [
        const SizedBox(height: 8),
        SegmentedButton<TipoTasso>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: TipoTasso.fisso, label: Text('Fisso')),
            ButtonSegment(value: TipoTasso.variabile, label: Text('Variabile')),
          ],
          selected: {_tipo},
          onSelectionChanged: (x) => setState(() => _tipo = x.first),
        ),
        _Campo(_debito, 'Debito residuo a oggi',
            suffisso: '€',
            aiuto: 'Il capitale ancora da restituire, senza interessi',
            valida: _euroTra(100, 5000000, '120.000'),
            cambia: () => setState(() {})),
        _Campo(_mesi, 'Rate mensili che mancano',
            aiuto: '20 anni sono 240 rate',
            valida: _interoTra(1, 480),
            cambia: () => setState(() {})),
        _Campo(_tan, 'Tasso attuale (TAN)',
            suffisso: '%',
            aiuto: _tipo == TipoTasso.variabile
                ? 'Euribor più spread dell\'ultima rata'
                : 'Lo trovi nel contratto o sull\'estratto',
            valida: _tassoTra(0, 20),
            cambia: () => setState(() {})),
        if (_rata != null)
          Nota('Rata calcolata: ${euroCent(_rata!)}. Se la tua è diversa di parecchio, ricontrolla i dati.',
              icona: Icons.calculate_outlined),
        _Campo(_giorno, 'Giorno del mese della rata', valida: _interoTra(1, 31)),
        const SizedBox(height: 8),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Detraggo gli interessi nel 730'),
          subtitle: const Text('Con interessi più bassi detrai meno: ne tengo conto'),
          value: _detr,
          onChanged: (x) => setState(() => _detr = x),
        ),
        _Data('Scadenza della polizza casa', _pol, (d) => setState(() => _pol = d),
            da: DateTime(2020), a: DateTime(2070),
            togli: () => setState(() => _pol = null)),
      ], _salva);
}

class ModuloCasa extends StatefulWidget {
  const ModuloCasa({super.key, required this.archivio});
  final Archivio archivio;
  @override
  State<ModuloCasa> createState() => _ModuloCasaState();
}

class _ModuloCasaState extends State<ModuloCasa> {
  final _f = GlobalKey<FormState>();
  late final _c = widget.archivio.stato.casa;
  late final _comune = TextEditingController(text: _c.comune);
  late final _valore = TextEditingController(text: perCampo(_c.valore));
  late final _mq = TextEditingController(text: perCampo(_c.mq));
  late final _pmq = TextEditingController(text: perCampo(_c.prezzoMq));
  late var _tipo = _c.tipo, _uso = _c.uso, _stato = _c.stato;
  late var _classe = _c.classe;

  @override
  void dispose() {
    for (final c in [_comune, _valore, _mq, _pmq]) {
      c.dispose();
    }
    super.dispose();
  }

  Immobile get _nuova => Immobile(
        valore: leggiEuro(_valore.text),
        mq: leggiEuro(_mq.text),
        prezzoMq: leggiEuro(_pmq.text),
        comune: _comune.text.trim(),
        tipo: _tipo,
        uso: _uso,
        stato: _stato,
        classe: _classe,
      );

  Future<void> _salva() async {
    final nav = Navigator.of(context);
    await widget.archivio.salva(widget.archivio.stato.copia(casa: _nuova));
    nav.pop();
  }

  @override
  Widget build(BuildContext context) {
    void r() => setState(() {});
    final v = _nuova.valoreStimato;
    return _Modulo('Dati della casa', _f, [
      const Text('Valore, uso e classe energetica cambiano il tasso che puoi ottenere.'),
      _Campo(_comune, 'Comune e zona', testo: true),
      _Scelta('Tipo', nomiTipo, _tipo, (x) => setState(() => _tipo = x!)),
      _Scelta('Uso', nomiUso, _uso, (x) => setState(() => _uso = x!)),
      _Scelta('Stato', nomiStato, _stato, (x) => setState(() => _stato = x!)),
      _Scelta<String?>(
          'Classe energetica',
          {null: 'Non la so', for (final c in classiEnergetiche) c: c},
          _classe,
          (x) => setState(() => _classe = x)),
      const Sezione('Quanto vale'),
      _Campo(_valore, 'Valore, se lo conosci',
          suffisso: '€',
          aiuto: 'Da perizia o valutazione. Altrimenti compila i due campi sotto.',
          valida: _euroTra(5000, 20000000, '200.000', facoltativo: true),
          cambia: r),
      _Campo(_mq, 'Superficie',
          suffisso: 'm²',
          valida: (s) => s.trim().isEmpty || (leggiEuro(s) ?? 0) >= 10
              ? null
              : 'Scrivi i metri quadri, per esempio 85',
          cambia: r),
      _Campo(_pmq, 'Prezzo della zona al metro quadro',
          suffisso: '€',
          aiuto: 'Lo trovi nelle quotazioni OMI dell\'Agenzia delle Entrate o sui portali immobiliari',
          valida: _euroTra(100, 30000, '2.200', facoltativo: true),
          cambia: r),
      if (v != null) Nota('Valore usato nei calcoli: ${euro(v)}', icona: Icons.home_outlined),
    ], _salva);
  }
}

class ModuloIrs extends StatefulWidget {
  const ModuloIrs({super.key, required this.archivio});
  final Archivio archivio;
  @override
  State<ModuloIrs> createState() => _ModuloIrsState();
}

class _ModuloIrsState extends State<ModuloIrs> {
  final _f = GlobalKey<FormState>();
  late final _c = {
    for (final d in durateIrs)
      d: TextEditingController(text: perCampo(widget.archivio.stato.irs.valori[d], 2))
  };
  var _data = DateTime.now();

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _Modulo('IRS di oggi', _f, [
        const Text('Copia i valori dal Sole 24 Ore. Serve solo se la lettura automatica non funziona.'),
        const SizedBox(height: 12),
        OutlinedButton.icon(
            onPressed: () => apriSole(context),
            icon: const Icon(Icons.open_in_new),
            label: const Text('Apri il Sole 24 Ore')),
        _Data('Data della lettura', _data, (d) => setState(() => _data = d),
            da: DateTime.now().subtract(const Duration(days: 60)), a: DateTime.now()),
        for (final e in _c.entries)
          _Campo(e.value, 'IRS ${e.key} anni', suffisso: '%', valida: _tassoTra(-2, 15)),
      ], () async {
        final nav = Navigator.of(context);
        await widget.archivio.salva(widget.archivio.stato.copia(
            irs: LetturaIrs(
          data: DateTime(_data.year, _data.month, _data.day),
          fonte: fonteManuale,
          valori: {for (final e in _c.entries) e.key: leggiTasso(e.value.text)!},
        )));
        nav.pop();
      });
}

class ModuloOfferta extends StatefulWidget {
  const ModuloOfferta({super.key, required this.archivio});
  final Archivio archivio;
  @override
  State<ModuloOfferta> createState() => _ModuloOffertaState();
}

class _ModuloOffertaState extends State<ModuloOfferta> {
  final _f = GlobalKey<FormState>();
  late final _t = TextEditingController(
      text: perCampo(widget.archivio.stato.imp.offertaTan, 2));
  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _Modulo('Preventivo', _f, [
        _Campo(_t, 'Tasso proposto (TAN)', suffisso: '%', valida: _tassoTra(0, 15),
            aiuto: 'Riferito alla stessa durata che ti resta'),
      ], () async {
        final nav = Navigator.of(context);
        final s = widget.archivio.stato;
        await widget.archivio.salva(
            s.copia(imp: s.imp.con({'offertaTan': leggiTasso(_t.text)})));
        nav.pop();
      });
}

class ModuloSpesa extends StatefulWidget {
  const ModuloSpesa({super.key, required this.archivio, this.spesa});
  final Archivio archivio;
  final Spesa? spesa;
  @override
  State<ModuloSpesa> createState() => _ModuloSpesaState();
}

class _ModuloSpesaState extends State<ModuloSpesa> {
  final _f = GlobalKey<FormState>();
  late final _voce = TextEditingController(text: widget.spesa?.voce);
  late final _imp = TextEditingController(text: perCampo(widget.spesa?.importo));
  late var _data = widget.spesa?.data ?? DateTime.now();
  late var _cat = categorieSpesa.contains(widget.spesa?.categoria)
      ? widget.spesa!.categoria
      : 'Assicurazione';
  late var _detr = widget.spesa?.detraibile ?? false;

  @override
  void dispose() {
    _voce.dispose();
    _imp.dispose();
    super.dispose();
  }

  Future<void> _scrivi(Spesa? nuova) async {
    final nav = Navigator.of(context);
    final s = widget.archivio.stato;
    await widget.archivio.salva(s.copia(spese: [
      for (final x in s.spese)
        if (!identical(x, widget.spesa)) x,
      ?nuova,
    ]));
    nav.pop();
  }

  @override
  Widget build(BuildContext context) => _Modulo(
          widget.spesa == null ? 'Nuova spesa' : 'Spesa', _f, [
        _Campo(_voce, 'Descrizione', testo: true,
            valida: (s) => s.trim().isEmpty ? 'Scrivi cosa hai pagato' : null),
        _Campo(_imp, 'Importo', suffisso: '€', valida: _euroTra(0.01, 9999999, '210,50')),
        _Scelta('Categoria', {for (final c in categorieSpesa) c: c}, _cat,
            (x) => setState(() => _cat = x!)),
        const SizedBox(height: 8),
        _Data('Data', _data, (d) => setState(() => _data = d),
            da: DateTime(2000), a: DateTime(2070)),
        SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Detraibile'),
            subtitle: const Text('Un promemoria per il CAF o il commercialista'),
            value: _detr,
            onChanged: (x) => setState(() => _detr = x)),
      ], () => _scrivi(Spesa(
            data: _data,
            voce: _voce.text.trim(),
            categoria: _cat,
            importo: leggiEuro(_imp.text)!,
            detraibile: _detr,
          )),
          azioni: widget.spesa == null
              ? null
              : [
                  IconButton(
                      tooltip: 'Elimina',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => _scrivi(null)),
                ]);
}

class PaginaImpostazioni extends StatelessWidget {
  const PaginaImpostazioni({super.key, required this.archivio});
  final Archivio archivio;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: archivio,
      builder: (context, _) {
        final s = archivio.stato, i = s.imp;
        final mesi =
            s.mutuo == null ? 0 : situazione(s.mutuo!, DateTime.now()).mesi;
        String alMese(double v) => '${euro(v)} al mese';
        void cambia(String k, Object v) =>
            archivio.salva(s.copia(imp: i.con({k: v})));
        Widget interruttore(String k, String t, String d, bool v) => SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(t),
            subtitle: Text(d),
            value: v,
            onChanged: (x) => cambia(k, x));
        return Scaffold(
          appBar: AppBar(title: const Text('Impostazioni')),
          body: ListView(padding: margine, children: [
            const Sezione('Aspetto', prima: true),
            SegmentedButton<Aspetto>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: Aspetto.automatico, label: Text('Automatico')),
                ButtonSegment(value: Aspetto.chiaro, label: Text('Chiaro')),
                ButtonSegment(value: Aspetto.scuro, label: Text('Scuro')),
              ],
              selected: {i.aspetto},
              onSelectionChanged: (x) => cambia('aspetto', x.first.name),
            ),
            const Nota('Automatico segue l\'impostazione del telefono.'),
            const Sezione('Notifiche'),
            interruttore('avvisoOccasione', 'Occasioni',
                'Quando conviene rinegoziare o surrogare', i.avvisoOccasione),
            interruttore('avvisoRata', 'Rata in arrivo',
                '${i.giorniPrimaRata} giorni prima', i.avvisoRata),
            interruttore('avvisoPolizza', 'Polizza casa',
                'Dal mese prima della scadenza', i.avvisoPolizza),
            interruttore('avvisoIrs', 'IRS da aggiornare',
                'Se manca una lettura da più di 10 giorni', i.avvisoIrs),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton(
                  onPressed: () async {
                    final m = ScaffoldMessenger.of(context);
                    final ok = await chiediPermessoNotifiche().catchError((_) => false);
                    if (ok) {
                      await notificaDiProva();
                    } else {
                      m.showSnackBar(const SnackBar(
                          content: Text('Notifiche bloccate: attivale nelle impostazioni di Android.')));
                    }
                  },
                  child: const Text('Manda una notifica di prova')),
            ),
            const Nota('Il controllo parte una volta al giorno. Android può ritardarlo di qualche ora per risparmiare batteria.'),
            const Sezione('Tassi'),
            interruttore('irsAutomatico', 'Leggi l\'IRS da solo',
                'Una volta al giorno da CasaNinja, che lo riprende dal Sole 24 Ore', i.irsAutomatico),
            const Sezione('Calcolo'),
            const Text('Da quale risparmio netto al mese vale la pena muoversi?'),
            _Cursore('Per la surroga', i.minimoSurrogaMese, 5, 150, 29, alMese,
                (v) => cambia('minimoSurrogaMese', v)),
            _Cursore('Per la rinegoziazione', i.minimoRinegoziaMese, 5, 100, 19, alMese,
                (v) => cambia('minimoRinegoziaMese', v)),
            if (mesi > 0)
              Nota('Sulle $mesi rate che ti restano sono ${euro(i.minimoSurrogaMese * mesi)} in totale per la surroga e ${euro(i.minimoRinegoziaMese * mesi)} per la rinegoziazione.'),
            _Cursore('Costi della surroga a tuo carico', i.costiSurroga, 0, 3000, 30,
                euro, (v) => cambia('costiSurroga', v)),
            _Cursore('Spread medio', i.spreadBase, 0, 2, 40, perc,
                (v) => cambia('spreadBase', v)),
            _Cursore('Sconto classe A o B', i.scontoGreen, 0, 0.5, 10, perc,
                (v) => cambia('scontoGreen', v)),
            _Cursore('Extra se non è la prima casa', i.extraSecondaCasa, 0, 1, 20, perc,
                (v) => cambia('extraSecondaCasa', v)),
            _Cursore('Quanto in più chiede la tua banca', i.margineRinegozia, 0, 1, 20,
                perc, (v) => cambia('margineRinegozia', v)),
            const Nota('Sono ipotesi di partenza, non dati di una banca. Correggile con i preventivi che ricevi.'),
            const Sezione('I tuoi dati'),
            const Text('Tutto resta su questo telefono. Salva una copia prima di cambiarlo.'),
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: [
              OutlinedButton(
                  onPressed: () => condividi(
                      'mutuo-copia.json', jsonEncode(archivio.stato.toJson())),
                  child: const Text('Salva una copia')),
              OutlinedButton(
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => Ripristino(archivio: archivio))),
                  child: const Text('Ripristina')),
            ]),
          ]),
        );
      });
}

class _Cursore extends StatefulWidget {
  const _Cursore(this.nome, this.valore, this.lo, this.hi, this.passi, this.mostra,
      this.salva);
  final String nome;
  final double valore, lo, hi;
  final int passi;
  final String Function(double) mostra;
  final ValueChanged<double> salva;
  @override
  State<_Cursore> createState() => _CursoreState();
}

class _CursoreState extends State<_Cursore> {
  double? _v;
  @override
  Widget build(BuildContext context) {
    final v = (_v ?? widget.valore).clamp(widget.lo, widget.hi);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(widget.nome)),
          const SizedBox(width: 12),
          Text(widget.mostra(v), style: const TextStyle(fontWeight: FontWeight.w700)),
        ]),
        Slider(
          value: v,
          min: widget.lo,
          max: widget.hi,
          divisions: widget.passi,
          semanticFormatterCallback: widget.mostra,
          onChanged: (x) => setState(() => _v = x),
          onChangeEnd: (x) {
            widget.salva((x * 1000).round() / 1000);
            _v = null;
          },
        ),
      ]),
    );
  }
}

class Ripristino extends StatefulWidget {
  const Ripristino({super.key, required this.archivio});
  final Archivio archivio;
  @override
  State<Ripristino> createState() => _RipristinoState();
}

class _RipristinoState extends State<Ripristino> {
  final _t = TextEditingController();
  String? _errore;
  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  Future<void> _vai() async {
    final nav = Navigator.of(context);
    try {
      final j = jsonDecode(_t.text) as Map<String, dynamic>;
      if (j['versione'] != 1 || j['mutuo'] == null) throw const FormatException();
      await widget.archivio.salva(Stato.fromJson(j));
      nav.pop();
    } catch (_) {
      setState(() => _errore =
          'Questo testo non è una copia valida. Apri il file mutuo-copia.json e copialo tutto.');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Ripristina')),
        body: ListView(padding: margine, children: [
          const Text('Apri il file della copia, seleziona tutto il testo e incollalo qui. I dati attuali verranno sostituiti.'),
          const SizedBox(height: 16),
          TextField(
              controller: _t,
              minLines: 6,
              maxLines: 12,
              decoration: InputDecoration(
                  labelText: 'Testo della copia', errorText: _errore, errorMaxLines: 3)),
          const SizedBox(height: 16),
          FilledButton(onPressed: _vai, child: const Text('Sostituisci i dati')),
        ]),
      );
}
