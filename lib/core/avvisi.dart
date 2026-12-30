/// Decide quali notifiche mandare. La chiave evita di ripeterle.
library;

import 'calcoli.dart';
import 'formati.dart';
import 'modelli.dart';

class Avviso {
  const Avviso(this.id, this.chiave, this.titolo, this.testo);
  final int id;
  final String chiave;
  final String titolo;
  final String testo;
}

List<Avviso> avvisiDaMandare(Stato s, DateTime oggi, Set<String> giaMandati) {
  final m = s.mutuo;
  if (m == null) return const [];
  final o = DateTime(oggi.year, oggi.month, oggi.day);
  final v = valuta(s, oggi);
  final tutti = <Avviso>[];

  if (s.imp.avvisoOccasione && v != null && v.esito != Esito.attendi) {
    final surroga = v.esito == Esito.surroga;
    final c = surroga ? v.surroga : v.rinegozia;
    final mese = '${o.year}-${o.month}';
    tutti.add(Avviso(
      1,
      'occasione-${v.esito.name}-$mese',
      surroga ? 'Può convenire la surroga' : 'Prova a rinegoziare',
      'Con un tasso intorno al ${perc(c.tan)} risparmieresti circa '
          '${euro(c.netto / v.sit.mesi)} netti al mese, ${euro(c.netto)} in tutto.',
    ));
  }

  if (s.imp.avvisoRata && v != null) {
    final p = prossimaRata(m.giornoRata, o);
    final giorni = DateTime.utc(p.year, p.month, p.day)
        .difference(DateTime.utc(o.year, o.month, o.day))
        .inDays;
    if (giorni <= s.imp.giorniPrimaRata) {
      final quando = switch (giorni) {
        0 => 'oggi',
        1 => 'domani',
        _ => 'il ${data(p)}',
      };
      tutti.add(Avviso(2, 'rata-${giorno(p)}', 'Rata in arrivo',
          '${euroCent(v.sit.rataMensile)} $quando.'));
    }
  }

  if (s.imp.avvisoIrs) {
    final eta = o.difference(s.irs.data).inDays;
    if (eta >= 10) {
      tutti.add(Avviso(3, 'irs-${giorno(s.irs.data)}-${eta ~/ 30}',
          'Aggiorna l\'IRS', 'L\'ultima lettura è del ${data(s.irs.data)}. Inseriscilo a mano: la lettura automatica non arriva.'));
    }
  }

  final pol = m.scadenzaPolizza;
  if (s.imp.avvisoPolizza && pol != null) {
    final g = pol.difference(o).inDays;
    if (g >= 0 && g <= 30) {
      tutti.add(Avviso(4, 'polizza-${giorno(pol)}', 'Polizza casa in scadenza',
          'Scade il ${data(pol)}: la banca la richiede finché dura il mutuo.'));
    }
  }
  return tutti.where((a) => !giaMandati.contains(a.chiave)).toList();
}
