/// Curva dei rendimenti dell'area euro dal portale dati ufficiale della BCE.
library;

import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';

import 'modelli.dart';
import 'radici.dart';

final uriBce = Uri.parse(
    'https://data-api.ecb.europa.eu/service/data/YC/B.U2.EUR.4F.G_N_A.SV_C_YM.'
    'SR_1Y+SR_2Y+SR_3Y+SR_5Y+SR_10Y+SR_15Y+SR_20Y+SR_25Y+SR_30Y?lastNObservations=260&format=csvdata');

/// Divide una riga CSV rispettando le virgolette.
List<String> _campi(String riga) {
  final out = <String>[];
  final b = StringBuffer();
  var dentro = false;
  for (var i = 0; i < riga.length; i++) {
    final c = riga[i];
    if (c == '"') {
      dentro = !dentro;
    } else if (c == ',' && !dentro) {
      out.add(b.toString());
      b.clear();
    } else {
      b.write(c);
    }
  }
  return out..add(b.toString());
}

CurvaBce leggiCsvBce(String csv) {
  final righe = csv.split(RegExp(r'\r?\n')).where((r) => r.isNotEmpty).toList();
  if (righe.length < 2) throw const FormatException('Risposta BCE vuota');
  final testa = _campi(righe.first);
  final iTipo = testa.indexOf('DATA_TYPE_FM');
  final iData = testa.indexOf('TIME_PERIOD');
  final iVal = testa.indexOf('OBS_VALUE');
  if (iTipo < 0 || iData < 0 || iVal < 0) {
    throw const FormatException('Formato BCE cambiato');
  }
  final serie = <String, Map<int, double>>{};
  for (final r in righe.skip(1)) {
    final c = _campi(r);
    if (c.length <= iVal) continue;
    final anni =
        int.tryParse(RegExp(r'^SR_(\d+)Y$').firstMatch(c[iTipo])?.group(1) ?? '');
    final v = double.tryParse(c[iVal]);
    if (anni == null || v == null) continue;
    (serie[c[iData]] ??= {})[anni] = v;
  }
  serie.removeWhere((_, v) => v.length < durateBce.length);
  if (serie.isEmpty) throw const FormatException('Nessun dato BCE');
  return CurvaBce(serie);
}

http.Client _clientBce() => IOClient(HttpClient(
    context: SecurityContext(withTrustedRoots: true)
      ..setTrustedCertificatesBytes(utf8.encode(radiciSectigo))));

Future<CurvaBce> scaricaBce([http.Client? client]) async {
  final c = client ?? _clientBce();
  try {
    final r = await c.get(uriBce).timeout(const Duration(seconds: 30));
    if (r.statusCode != 200) throw http.ClientException('BCE ${r.statusCode}');
    return leggiCsvBce(r.body);
  } finally {
    if (client == null) c.close();
  }
}
