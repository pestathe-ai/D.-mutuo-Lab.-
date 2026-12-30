/// IRS pubblicato da CasaNinja: una pagina, al massimo due volte al giorno.
/// Il sito ammette i lettori automatici (robots.txt) e indica come fonte
/// Il Sole 24 Ore. Se la pagina cambia si resta sulla stima BCE.
library;

import 'package:http/http.dart' as http;

import 'modelli.dart';

const fonteCasaNinja = 'CasaNinja';
final uriIrs = Uri.parse('https://casaninja.it/tassi/irs/3-anni');

const _mesi = [
  'gennaio', 'febbraio', 'marzo', 'aprile', 'maggio', 'giugno',
  'luglio', 'agosto', 'settembre', 'ottobre', 'novembre', 'dicembre',
];

LetturaIrs leggiPaginaIrs(String html, DateTime oggi) {
  final testo = html
      .replaceAll(RegExp(r'<(script|style)\b.*?</\1>', dotAll: true, caseSensitive: false), ' ')
      .replaceAll(RegExp(r'<!--.*?-->', dotAll: true), '')
      .replaceAll(RegExp(r'<[^>]*>'), ' ')
      .replaceAll('&nbsp;', ' ')
      .replaceAll(RegExp(r'\s+'), ' ');
  final d = RegExp(r'aggiorna(?:to|mento)\D{0,20}(\d{1,2}) ([a-z]+) (\d{4})',
          caseSensitive: false)
      .firstMatch(testo);
  final mese = d == null ? -1 : _mesi.indexOf(d.group(2)!.toLowerCase());
  if (mese < 0) throw const FormatException('IRS: data non trovata');
  final data = DateTime(int.parse(d!.group(3)!), mese + 1, int.parse(d.group(1)!));
  if (data.isAfter(oggi.add(const Duration(days: 1)))) {
    throw const FormatException('IRS: data nel futuro');
  }
  final valori = <int, double>{};
  for (final a in durateIrs) {
    final v = RegExp('IRS $a anni (-?\\d{1,2}[.,]\\d{1,3}) ?%', caseSensitive: false)
        .firstMatch(testo)
        ?.group(1);
    if (v == null) throw FormatException('IRS: manca la durata $a anni');
    valori[a] = double.parse(v.replaceAll(',', '.'));
  }
  if (valori.values.any((v) => v < -2 || v > 15)) {
    throw const FormatException('IRS: valori non plausibili');
  }
  return LetturaIrs(data: data, valori: valori, fonte: fonteCasaNinja);
}

/// Decide se la lettura nuova sostituisce quella salvata.
LetturaIrs scegliIrs(LetturaIrs vecchia, LetturaIrs nuova) {
  if (nuova.data.isBefore(vecchia.data)) return vecchia;
  final stessoGiorno = giorno(nuova.data) == giorno(vecchia.data);
  if (stessoGiorno && vecchia.fonte == fonteManuale) return vecchia;
  // Un salto enorme in pochi giorni è quasi certamente un errore di lettura.
  if (nuova.data.difference(vecchia.data).inDays <= 30 &&
      durateIrs.any((a) =>
          vecchia.valori[a] != null &&
          (nuova.valori[a]! - vecchia.valori[a]!).abs() > 1)) {
    throw const FormatException('IRS: salto non plausibile');
  }
  return nuova;
}

Future<LetturaIrs> scaricaIrs([http.Client? client]) async {
  final c = client ?? http.Client();
  try {
    final r = await c.get(uriIrs, headers: {
      'User-Agent': 'DMutuoLab/0.1 (app personale; una lettura al giorno)'
    }).timeout(const Duration(seconds: 30));
    if (r.statusCode != 200) throw http.ClientException('IRS ${r.statusCode}');
    return leggiPaginaIrs(r.body, DateTime.now());
  } finally {
    if (client == null) c.close();
  }
}
