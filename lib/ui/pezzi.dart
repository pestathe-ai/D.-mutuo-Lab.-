import 'package:material_ui/material_ui.dart';

const margine = EdgeInsets.fromLTRB(20, 8, 20, 32);
const _cifre = [FontFeature.tabularFigures()];

class Sezione extends StatelessWidget {
  const Sezione(this.titolo, {super.key, this.azione, this.prima = false});
  final String titolo;
  final Widget? azione;

  /// Prima della pagina: meno aria sopra.
  final bool prima;
  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(top: prima ? 4 : 32, bottom: 8),
        child: Row(children: [
          Expanded(
              child: Semantics(
                  header: true,
                  child: Text(titolo, style: Theme.of(context).textTheme.titleLarge))),
          ?azione,
        ]),
      );
}

/// Etichetta a sinistra, valore a destra; se non ci stanno vanno a capo.
class Riga extends StatelessWidget {
  const Riga(this.nome, this.valore, {super.key, this.forte = false, this.nota});
  final String nome;
  final String valore;
  final bool forte;
  final String? nota;
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final peso = forte ? FontWeight.w700 : FontWeight.w400;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: t.colorScheme.outlineVariant))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 16,
            children: [
              Text(nome, style: t.textTheme.bodyLarge?.copyWith(fontWeight: peso)),
              Text(valore,
                  style: t.textTheme.bodyLarge?.copyWith(
                      fontWeight: forte ? FontWeight.w700 : FontWeight.w600,
                      fontFeatures: _cifre)),
            ],
          ),
          if (nota != null)
            Text(nota!,
                style: t.textTheme.bodySmall
                    ?.copyWith(color: t.colorScheme.onSurfaceVariant)),
        ],
      ),
    );
  }
}

class Nota extends StatelessWidget {
  const Nota(this.testo, {super.key, this.icona = Icons.info_outline});
  final String testo;
  final IconData icona;
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icona, size: 20, color: t.colorScheme.onSurfaceVariant),
        const SizedBox(width: 12),
        Expanded(
            child: Text(testo,
                style: t.textTheme.bodyMedium
                    ?.copyWith(color: t.colorScheme.onSurfaceVariant))),
      ]),
    );
  }
}
