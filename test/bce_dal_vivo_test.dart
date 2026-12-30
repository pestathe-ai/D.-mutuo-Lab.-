import 'dart:io';

import 'package:d_mutuo_lab/core/bce.dart';
import 'package:d_mutuo_lab/core/irs_web.dart';
import 'package:d_mutuo_lab/core/modelli.dart';
import 'package:flutter_test/flutter_test.dart';

/// Chiama davvero la BCE: solo nella build (LIVE=1).
void main() {
  test('la BCE risponde nel formato atteso', () async {
    HttpOverrides.global = null;
    final c = await scaricaBce();
    final ultima = c.date.last;
    // ignore: avoid_print
    print('BCE ${c.date.length} giorni, $ultima: ${c.serie[ultima]}');
    expect(c.date.length, greaterThan(200));
    expect(DateTime.now().difference(DateTime.parse(ultima)).inDays, lessThan(15));
  }, skip: Platform.environment['LIVE'] != '1');

  test('la pagina IRS si legge ancora', () async {
    HttpOverrides.global = null;
    final l = await scaricaIrs();
    // ignore: avoid_print
    print('IRS ${giorno(l.data)}: ${l.valori}');
    expect(DateTime.now().difference(l.data).inDays, lessThan(10));
  }, skip: Platform.environment['LIVE'] != '1');
}
