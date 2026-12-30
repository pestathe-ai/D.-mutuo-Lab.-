/// Dati salvati dall'app. Tutto resta sul telefono.
library;

enum TipoTasso { fisso, variabile }

enum Aspetto { automatico, chiaro, scuro }

enum UsoCasa { primaCasa, secondaCasa, affitto }

enum StatoCasa { daRistrutturare, buono, ristrutturato }

enum TipoCasa { appartamento, villetta, villa, altro }

const classiEnergetiche = ['A4', 'A3', 'A2', 'A1', 'B', 'C', 'D', 'E', 'F', 'G'];
const durateIrs = [10, 15, 20, 25, 30];

/// La curva BCE comprende anche le durate brevi, per i tassi a termine.
const durateBce = [1, 2, 3, 5, ...durateIrs];

double _d(Object? v, [double def = 0]) => v is num ? v.toDouble() : def;
int _i(Object? v, [int def = 0]) => v is num ? v.toInt() : def;
T _e<T extends Enum>(List<T> valori, Object? nome, T def) =>
    valori.where((e) => e.name == nome).firstOrNull ?? def;
DateTime? _dt(Object? v) => v is String ? DateTime.tryParse(v) : null;
String giorno(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

class Mutuo {
  const Mutuo({
    required this.debito,
    required this.dataDebito,
    required this.mesi,
    required this.tipo,
    required this.tan,
    this.giornoRata = 1,
    this.detraibile = false,
    this.scadenzaPolizza,
  });

  /// Debito residuo alla data [dataDebito], con [mesi] rate ancora da pagare.
  final double debito;
  final DateTime dataDebito;
  final int mesi;
  final TipoTasso tipo;

  /// Tasso annuo nominale in percentuale (per il variabile: quello di oggi).
  final double tan;
  final int giornoRata;
  final bool detraibile;
  final DateTime? scadenzaPolizza;

  Map<String, Object?> toJson() => {
        'debito': debito,
        'dataDebito': giorno(dataDebito),
        'mesi': mesi,
        'tipo': tipo.name,
        'tan': tan,
        'giornoRata': giornoRata,
        'detraibile': detraibile,
        'scadenzaPolizza':
            scadenzaPolizza == null ? null : giorno(scadenzaPolizza!),
      };

  factory Mutuo.fromJson(Map<String, dynamic> j) => Mutuo(
        debito: _d(j['debito']),
        dataDebito: _dt(j['dataDebito']) ?? DateTime(2026),
        mesi: _i(j['mesi']),
        tipo: _e(TipoTasso.values, j['tipo'], TipoTasso.fisso),
        tan: _d(j['tan']),
        giornoRata: _i(j['giornoRata'], 1),
        detraibile: j['detraibile'] == true,
        scadenzaPolizza: _dt(j['scadenzaPolizza']),
      );
}

class Immobile {
  const Immobile({
    this.valore,
    this.mq,
    this.prezzoMq,
    this.comune = '',
    this.tipo = TipoCasa.appartamento,
    this.uso = UsoCasa.primaCasa,
    this.stato = StatoCasa.buono,
    this.classe,
  });

  /// Valore scritto a mano (perizia o stima). Se manca si usa mq x prezzo.
  final double? valore;
  final double? mq;
  final double? prezzoMq;
  final String comune;
  final TipoCasa tipo;
  final UsoCasa uso;
  final StatoCasa stato;
  final String? classe;

  double? get valoreStimato {
    if (valore != null && valore! > 0) return valore;
    if ((mq ?? 0) <= 0 || (prezzoMq ?? 0) <= 0) return null;
    final k = switch (stato) {
      StatoCasa.daRistrutturare => 0.85,
      StatoCasa.buono => 1.0,
      StatoCasa.ristrutturato => 1.10,
    };
    return mq! * prezzoMq! * k;
  }

  bool get green => classe != null && (classe!.startsWith('A') || classe == 'B');

  Map<String, Object?> toJson() => {
        'valore': valore,
        'mq': mq,
        'prezzoMq': prezzoMq,
        'comune': comune,
        'tipo': tipo.name,
        'uso': uso.name,
        'stato': stato.name,
        'classe': classe,
      };

  factory Immobile.fromJson(Map<String, dynamic> j) => Immobile(
        valore: j['valore'] == null ? null : _d(j['valore']),
        mq: j['mq'] == null ? null : _d(j['mq']),
        prezzoMq: j['prezzoMq'] == null ? null : _d(j['prezzoMq']),
        comune: j['comune'] as String? ?? '',
        tipo: _e(TipoCasa.values, j['tipo'], TipoCasa.appartamento),
        uso: _e(UsoCasa.values, j['uso'], UsoCasa.primaCasa),
        stato: _e(StatoCasa.values, j['stato'], StatoCasa.buono),
        classe:
            classiEnergetiche.contains(j['classe']) ? j['classe'] as String : null,
      );
}

const fonteManuale = 'inserita da te';

/// IRS letti dall'utente (o precaricati), per durata in anni.
class LetturaIrs {
  const LetturaIrs({required this.data, required this.valori, this.fonte = ''});
  final DateTime data;
  final Map<int, double> valori;
  final String fonte;

  Map<String, Object?> toJson() => {
        'data': giorno(data),
        'fonte': fonte,
        'valori': valori.map((k, v) => MapEntry('$k', v)),
      };

  factory LetturaIrs.fromJson(Map<String, dynamic> j) => LetturaIrs(
        data: _dt(j['data']) ?? iniziale.data,
        fonte: j['fonte'] as String? ?? '',
        valori: {
          for (final e in ((j['valori'] as Map?) ?? {}).entries)
            int.parse('${e.key}'): _d(e.value),
        },
      );

  static final iniziale = LetturaIrs(
    data: DateTime(2026, 12, 29),
    fonte: 'MutuiOnline',
    valori: const {10: 3.41, 15: 3.50, 20: 3.50, 25: 3.46, 30: 3.39},
  );
}

/// Curva ufficiale BCE (titoli di Stato AAA): data -> durata -> tasso.
class CurvaBce {
  const CurvaBce(this.serie);
  final Map<String, Map<int, double>> serie;

  bool get vuota => serie.isEmpty;
  List<String> get date => serie.keys.toList()..sort();

  /// Ultimo valore disponibile alla data indicata o prima.
  Map<int, double>? al(DateTime d) {
    final g = giorno(d);
    String? trovata;
    for (final k in serie.keys) {
      if (k.compareTo(g) <= 0 && (trovata == null || k.compareTo(trovata) > 0)) {
        trovata = k;
      }
    }
    return trovata == null ? null : serie[trovata];
  }

  Map<String, Object?> toJson() => serie.map(
      (k, v) => MapEntry(k, v.map((a, b) => MapEntry('$a', b))));

  factory CurvaBce.fromJson(Map<String, dynamic> j) => CurvaBce({
        for (final e in j.entries)
          e.key: {
            for (final x in (e.value as Map).entries)
              int.parse('${x.key}'): _d(x.value),
          }
      });
}

/// Una spesa legata alla casa o al mutuo.
class Spesa {
  const Spesa({
    required this.data,
    required this.voce,
    required this.categoria,
    required this.importo,
    this.detraibile = false,
  });
  final DateTime data;
  final String voce;
  final String categoria;
  final double importo;
  final bool detraibile;

  Map<String, Object?> toJson() => {
        'data': giorno(data),
        'voce': voce,
        'categoria': categoria,
        'importo': importo,
        'detraibile': detraibile,
      };
  factory Spesa.fromJson(Map<String, dynamic> j) => Spesa(
        data: _dt(j['data']) ?? DateTime(2026),
        voce: j['voce'] as String? ?? '',
        categoria: j['categoria'] as String? ?? 'Altro',
        importo: _d(j['importo']),
        detraibile: j['detraibile'] == true,
      );
}

const categorieSpesa = [
  'Assicurazione',
  'Banca',
  'Notaio e perizie',
  'Condominio',
  'Lavori',
  'Tasse',
  'Altro',
];

class Impostazioni {
  const Impostazioni({
    this.spreadBase = 0.30,
    this.scontoGreen = 0.15,
    this.extraSecondaCasa = 0.20,
    this.margineRinegozia = 0.25,
    this.minimoSurrogaMese = 30,
    this.minimoRinegoziaMese = 15,
    this.costiSurroga = 0,
    this.avvisoOccasione = true,
    this.avvisoRata = true,
    this.giorniPrimaRata = 3,
    this.avvisoIrs = true,
    this.avvisoPolizza = true,
    this.irsAutomatico = true,
    this.offertaTan,
    this.aspetto = Aspetto.automatico,
  });

  final double spreadBase;
  final double scontoGreen;
  final double extraSecondaCasa;
  final double margineRinegozia;

  /// Risparmio netto al mese da cui vale la pena muoversi.
  final double minimoSurrogaMese;
  final double minimoRinegoziaMese;
  final double costiSurroga;
  final bool avvisoOccasione;
  final bool avvisoRata;
  final int giorniPrimaRata;
  final bool avvisoIrs;
  final bool avvisoPolizza;
  final bool irsAutomatico;

  /// Preventivo vero di una banca: se c'è, vale più della stima.
  final double? offertaTan;
  final Aspetto aspetto;

  Map<String, Object?> toJson() => {
        'spreadBase': spreadBase,
        'scontoGreen': scontoGreen,
        'extraSecondaCasa': extraSecondaCasa,
        'margineRinegozia': margineRinegozia,
        'minimoSurrogaMese': minimoSurrogaMese,
        'minimoRinegoziaMese': minimoRinegoziaMese,
        'costiSurroga': costiSurroga,
        'avvisoOccasione': avvisoOccasione,
        'avvisoRata': avvisoRata,
        'giorniPrimaRata': giorniPrimaRata,
        'avvisoIrs': avvisoIrs,
        'avvisoPolizza': avvisoPolizza,
        'irsAutomatico': irsAutomatico,
        'offertaTan': offertaTan,
        'aspetto': aspetto.name,
      };

  factory Impostazioni.fromJson(Map<String, dynamic> j) => Impostazioni(
        spreadBase: _d(j['spreadBase'], 0.30),
        scontoGreen: _d(j['scontoGreen'], 0.15),
        extraSecondaCasa: _d(j['extraSecondaCasa'], 0.20),
        margineRinegozia: _d(j['margineRinegozia'], 0.25),
        minimoSurrogaMese: _d(j['minimoSurrogaMese'], 30),
        minimoRinegoziaMese: _d(j['minimoRinegoziaMese'], 15),
        costiSurroga: _d(j['costiSurroga']),
        avvisoOccasione: j['avvisoOccasione'] != false,
        avvisoRata: j['avvisoRata'] != false,
        giorniPrimaRata: _i(j['giorniPrimaRata'], 3),
        avvisoIrs: j['avvisoIrs'] != false,
        avvisoPolizza: j['avvisoPolizza'] != false,
        irsAutomatico: j['irsAutomatico'] != false,
        offertaTan: j['offertaTan'] == null ? null : _d(j['offertaTan']),
        aspetto: _e(Aspetto.values, j['aspetto'], Aspetto.automatico),
      );

  Impostazioni con(Map<String, Object?> cambi) =>
      Impostazioni.fromJson({...toJson(), ...cambi});
}

class Stato {
  const Stato({
    this.mutuo,
    this.casa = const Immobile(),
    required this.irs,
    this.bce = const CurvaBce({}),
    this.bceAggiornata,
    this.spese = const [],
    this.imp = const Impostazioni(),
  });

  final Mutuo? mutuo;
  final Immobile casa;
  final LetturaIrs irs;
  final CurvaBce bce;
  final DateTime? bceAggiornata;
  final List<Spesa> spese;
  final Impostazioni imp;

  static Stato get vuoto => Stato(irs: LetturaIrs.iniziale);

  Stato copia({
    Mutuo? mutuo,
    Immobile? casa,
    LetturaIrs? irs,
    CurvaBce? bce,
    DateTime? bceAggiornata,
    List<Spesa>? spese,
    Impostazioni? imp,
  }) =>
      Stato(
        mutuo: mutuo ?? this.mutuo,
        casa: casa ?? this.casa,
        irs: irs ?? this.irs,
        bce: bce ?? this.bce,
        bceAggiornata: bceAggiornata ?? this.bceAggiornata,
        spese: spese ?? this.spese,
        imp: imp ?? this.imp,
      );

  Map<String, Object?> toJson() => {
        'versione': 1,
        'mutuo': mutuo?.toJson(),
        'casa': casa.toJson(),
        'irs': irs.toJson(),
        'bce': bce.toJson(),
        'bceAggiornata': bceAggiornata?.toIso8601String(),
        'spese': spese.map((s) => s.toJson()).toList(),
        'imp': imp.toJson(),
      };

  factory Stato.fromJson(Map<String, dynamic> j) => Stato(
        mutuo: j['mutuo'] == null
            ? null
            : Mutuo.fromJson(j['mutuo'] as Map<String, dynamic>),
        casa: Immobile.fromJson((j['casa'] as Map<String, dynamic>?) ?? {}),
        irs: j['irs'] == null
            ? LetturaIrs.iniziale
            : LetturaIrs.fromJson(j['irs'] as Map<String, dynamic>),
        bce: CurvaBce.fromJson((j['bce'] as Map<String, dynamic>?) ?? {}),
        bceAggiornata: _dt(j['bceAggiornata']),
        spese: [
          for (final s in (j['spese'] as List?) ?? [])
            Spesa.fromJson(s as Map<String, dynamic>)
        ],
        imp: Impostazioni.fromJson((j['imp'] as Map<String, dynamic>?) ?? {}),
      );
}
