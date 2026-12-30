import 'package:material_ui/material_ui.dart';

import '../core/modelli.dart';
import '../servizi.dart';
import 'casa.dart';
import 'moduli.dart';
import 'mutuo.dart';
import 'oggi.dart';
import 'tassi.dart';

const blu = Color(0xFF1D3A8A), arancio = Color(0xFFF28C38);
const carta = Color(0xFFFFF8F0), inchiostro = Color(0xFF14213D);

ThemeData tema(Brightness b) {
  final chiaro = b == Brightness.light;
  final cs = ColorScheme.fromSeed(seedColor: blu, brightness: b).copyWith(
    primary: chiaro ? blu : const Color(0xFFB3C5FF),
    onPrimary: chiaro ? Colors.white : const Color(0xFF0B1E57),
    // L'arancio pieno non regge testo piccolo: sul chiaro si scurisce.
    tertiary: chiaro ? const Color(0xFF9A4A06) : const Color(0xFFFFB77C),
    surface: chiaro ? carta : const Color(0xFF10172A),
    onSurface: chiaro ? inchiostro : const Color(0xFFE9ECF6),
    onSurfaceVariant: chiaro ? const Color(0xFF4C5670) : const Color(0xFFB4BDD3),
    surfaceContainer: chiaro ? const Color(0xFFF7EDE1) : const Color(0xFF19223A),
    surfaceContainerHigh:
        chiaro ? const Color(0xFFF2E6D8) : const Color(0xFF212B46),
    outlineVariant: chiaro ? const Color(0xFFE3D5C4) : const Color(0xFF333E5C),
  );
  final t = ThemeData(colorScheme: cs, brightness: b, useMaterial3: true);
  TextStyle sora(TextStyle? s, FontWeight w) =>
      (s ?? const TextStyle()).copyWith(fontFamily: 'Sora', fontWeight: w);
  final tt = t.textTheme;
  return t.copyWith(
    textTheme: tt.copyWith(
      headlineMedium: sora(tt.headlineMedium, FontWeight.w800).copyWith(height: 1.15),
      headlineSmall: sora(tt.headlineSmall, FontWeight.w600),
      titleLarge: sora(tt.titleLarge, FontWeight.w600),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: cs.surface,
      scrolledUnderElevation: 0,
      titleTextStyle: sora(tt.titleLarge, FontWeight.w600).copyWith(color: cs.onSurface),
    ),
    inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder()),
    filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(minimumSize: const Size(64, 48))),
    outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(minimumSize: const Size(64, 48))),
  );
}

class AppMutuo extends StatelessWidget {
  const AppMutuo({super.key, required this.archivio, this.oggi, this.scheda = 0});
  final Archivio archivio;

  /// Data fissa per i test; altrimenti quella vera.
  final DateTime? oggi;
  final int scheda;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: archivio,
        builder: (_, _) => MaterialApp(
          title: 'D. Mutuo Lab',
          debugShowCheckedModeBanner: false,
          theme: tema(Brightness.light),
          darkTheme: tema(Brightness.dark),
          themeMode: switch (archivio.stato.imp.aspetto) {
            Aspetto.automatico => ThemeMode.system,
            Aspetto.chiaro => ThemeMode.light,
            Aspetto.scuro => ThemeMode.dark,
          },
          locale: const Locale('it'),
          supportedLocales: const [Locale('it')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: archivio.stato.mutuo == null
              ? Benvenuto(archivio: archivio)
              : Guscio(archivio: archivio, oggi: oggi, scheda: scheda),
        ),
      );
}

class Benvenuto extends StatelessWidget {
  const Benvenuto({super.key, required this.archivio});
  final Archivio archivio;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (_, c) => SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: c.maxHeight - 48),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(22),
                    child: Image.asset('assets/icon/icon.png', width: 88, height: 88),
                  ),
                  const SizedBox(height: 32),
                  Text('Il tuo mutuo conviene ancora?', style: t.headlineMedium),
                  const SizedBox(height: 12),
                  Text(
                    'Inserisci i dati una volta. Ogni giorno l\'app controlla i tassi e ti avvisa quando vale la pena rinegoziare o surrogare.',
                    style: t.bodyLarge,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Tieni a portata di mano l\'ultimo estratto del mutuo. I dati restano su questo telefono.',
                    style: t.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: 32),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () => apri(context, ModuloMutuo(archivio: archivio)),
                      child: const Text('Inserisci il mutuo'),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: TextButton(
                      onPressed: () => apri(context, Ripristino(archivio: archivio)),
                      child: const Text('Ho già una copia dei dati'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Future<T?> apri<T>(BuildContext c, Widget w) =>
    Navigator.of(c).push<T>(MaterialPageRoute(builder: (_) => w));

class Guscio extends StatefulWidget {
  const Guscio({super.key, required this.archivio, this.oggi, this.scheda = 0});
  final Archivio archivio;
  final DateTime? oggi;
  final int scheda;
  @override
  State<Guscio> createState() => _GuscioState();
}

class _GuscioState extends State<Guscio> with WidgetsBindingObserver {
  late int _i = widget.scheda;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) {
      setState(() {}); // la data può essere cambiata
      widget.archivio.aggiornaTassi();
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.archivio;
    final oggi = widget.oggi ?? DateTime.now();
    const titoli = ['D. Mutuo Lab', 'Il tuo mutuo', 'La casa', 'I tassi'];
    return PopScope(
      canPop: _i == 0,
      onPopInvokedWithResult: (uscito, _) {
        if (!uscito) setState(() => _i = 0);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(titoli[_i]),
          actions: [
            IconButton(
              tooltip: 'Impostazioni',
              icon: const Icon(Icons.settings_outlined),
              onPressed: () => apri(context, PaginaImpostazioni(archivio: a)),
            ),
          ],
        ),
        body: switch (_i) {
          0 => PaginaOggi(archivio: a, oggi: oggi, vai: (i) => setState(() => _i = i)),
          1 => PaginaMutuo(archivio: a, oggi: oggi),
          2 => PaginaCasa(archivio: a, oggi: oggi),
          _ => PaginaTassi(archivio: a, oggi: oggi),
        },
        bottomNavigationBar: NavigationBar(
          selectedIndex: _i,
          onDestinationSelected: (i) => setState(() => _i = i),
          destinations: const [
            NavigationDestination(
                icon: Icon(Icons.today_outlined),
                selectedIcon: Icon(Icons.today),
                label: 'Oggi'),
            NavigationDestination(
                icon: Icon(Icons.receipt_long_outlined),
                selectedIcon: Icon(Icons.receipt_long),
                label: 'Mutuo'),
            NavigationDestination(
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home),
                label: 'Casa'),
            NavigationDestination(icon: Icon(Icons.show_chart), label: 'Tassi'),
          ],
        ),
      ),
    );
  }
}
