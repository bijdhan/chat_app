import 'package:material_ui/material_ui.dart';

import 'storage_io.dart' if (dart.library.js_interop) 'storage_web.dart';

import 'store.dart';
import 'inbox.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    final prefs = await openStorage();
    runApp(HangoutApp(HangoutStore(prefs)));
  } catch (_) {
    runApp(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: Text(
              'Could not read local storage. Check device storage and restart.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    );
  }
}

class HangoutApp extends StatelessWidget {
  final HangoutStore store;
  const HangoutApp(this.store, {super.key});

  ThemeData theme(Brightness brightness) {
    final colors = ColorScheme.fromSeed(
      seedColor: const Color(0xff5740af),
      brightness: brightness,
      surface: brightness == Brightness.dark
          ? const Color(0xff201d2a)
          : const Color(0xfffffcf4),
      primary: brightness == Brightness.dark
          ? const Color(0xffffd85c)
          : const Color(0xff342650),
      onPrimary: brightness == Brightness.dark
          ? const Color(0xff211c30)
          : Colors.white,
    );
    return ThemeData(
      colorScheme: colors,
      useMaterial3: true,
      scaffoldBackgroundColor: colors.surface,
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colors.surfaceContainerHigh,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(20),
          borderSide: BorderSide.none,
        ),
      ),
      filledButtonTheme: const FilledButtonThemeData(
        style: ButtonStyle(minimumSize: WidgetStatePropertyAll(Size(64, 48))),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: store,
    builder: (context, _) => MaterialApp(
      title: 'Hangout',
      debugShowCheckedModeBanner: false,
      theme: theme(Brightness.light),
      darkTheme: theme(Brightness.dark),
      themeMode: store.dark ? ThemeMode.dark : ThemeMode.light,
      builder: (context, child) => Column(
        children: [
          if (store.saveFailed)
            SafeArea(
              bottom: false,
              child: Material(
                child: ListTile(
                  title: const Text('Changes may be lost on restart'),
                  trailing: TextButton(
                    onPressed: store.save,
                    child: const Text('Retry'),
                  ),
                ),
              ),
            ),
          Expanded(child: child!),
        ],
      ),
      home: Inbox(store),
    ),
  );
}
