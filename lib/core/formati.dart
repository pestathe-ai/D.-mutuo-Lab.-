import 'package:intl/intl.dart';

final _euro = NumberFormat('#,##0', 'it_IT');
final _euroCent = NumberFormat('#,##0.00', 'it_IT');

String euro(double v) => '${_euro.format(v.round() == 0 ? 0 : v)}\u00A0€';
String euroCent(double v) => '${_euroCent.format(v)}\u00A0€';
String perc(double v, [int dec = 2]) =>
    '${v.toStringAsFixed(dec).replaceAll('.', ',')}%';
String punti(double v) =>
    '${v < 0 ? '−' : '+'}${v.abs().toStringAsFixed(2).replaceAll('.', ',')}';

String data(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

String durata(int mesi) {
  final a = mesi ~/ 12, m = mesi % 12;
  final parti = [
    if (a > 0) a == 1 ? '1 anno' : '$a anni',
    if (m > 0) m == 1 ? '1 mese' : '$m mesi',
  ];
  return parti.isEmpty ? '0 mesi' : parti.join(' e ');
}

/// "120.000,50" -> 120000.5
double? leggiEuro(String s) {
  var t = s.replaceAll(RegExp(r'[€\s]'), '');
  if (t.contains(',')) {
    t = t.replaceAll('.', '').replaceAll(',', '.');
  } else if (RegExp(r'^\d{1,3}(\.\d{3})+$').hasMatch(t)) {
    t = t.replaceAll('.', '');
  }
  return double.tryParse(t);
}

/// "3,45" oppure "3.45" -> 3.45
double? leggiTasso(String s) =>
    double.tryParse(s.replaceAll(RegExp(r'[%\s]'), '').replaceAll(',', '.'));

String perCampo(double? v, [int dec = 0]) {
  if (v == null) return '';
  if (dec == 0) {
    return v == v.roundToDouble() ? _euro.format(v) : _euroCent.format(v);
  }
  return v.toStringAsFixed(dec).replaceAll('.', ',');
}
