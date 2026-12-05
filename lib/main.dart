import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'screens.dart';
import 'store.dart';

void main() => runApp(const MyApp());

class MyApp extends StatelessWidget {
  const MyApp({super.key, this.api});

  final StoreApi? api;

  @override
  Widget build(BuildContext context) {
    const forest = Color(0xFF192E27);
    const cream = Color(0xFFF7F6F2);
    const camel = Color(0xFFC6A477);
    const sage = Color(0xFFA7B5A3);
    const ink = Color(0xFF202020);

    final colors = ColorScheme.fromSeed(
      seedColor: forest,
      primary: forest,
      onPrimary: Colors.white,
      primaryContainer: const Color(0xFFE2E9E0),
      onPrimaryContainer: forest,
      secondary: camel,
      onSecondary: ink,
      secondaryContainer: const Color(0xFFF1E6D6),
      onSecondaryContainer: ink,
      tertiary: sage,
      surface: cream,
      onSurface: ink,
      onSurfaceVariant: const Color(0xFF68716B),
      outlineVariant: const Color(0xFFE2E4DF),
    );

    return ChangeNotifierProvider(
      create: (_) => StoreSession(api ?? StoreApi()),
      child: MaterialApp(
        title: 'Friperie Atelier',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          colorScheme: colors,
          scaffoldBackgroundColor: cream,
          dividerColor: const Color(0xFFE2E4DF),

          textTheme: const TextTheme(
            headlineLarge: TextStyle(
              fontSize: 38,
              fontWeight: FontWeight.w800,
              letterSpacing: -1.8,
            ),
            headlineMedium: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w700,
              letterSpacing: -1,
            ),
            titleLarge: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
            titleMedium: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            bodyMedium: TextStyle(fontSize: 14, height: 1.5),
          ),

          appBarTheme: const AppBarTheme(
            backgroundColor: cream,
            foregroundColor: forest,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            centerTitle: false,
            toolbarHeight: 76,
            titleTextStyle: TextStyle(
              color: forest,
              fontSize: 25,
              fontWeight: FontWeight.w800,
              letterSpacing: -1.2,
            ),
          ),

          inputDecorationTheme: InputDecorationTheme(
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 20,
              vertical: 18,
            ),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: Color(0xFFE2E4DF)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: forest, width: 1.5),
            ),
          ),

          filledButtonTheme: FilledButtonThemeData(
            style: FilledButton.styleFrom(
              backgroundColor: forest,
              foregroundColor: Colors.white,
              minimumSize: const Size(0, 54),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              textStyle: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                letterSpacing: .3,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),

          outlinedButtonTheme: OutlinedButtonThemeData(
            style: OutlinedButton.styleFrom(
              foregroundColor: forest,
              minimumSize: const Size(0, 52),
              side: const BorderSide(color: forest),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),

          elevatedButtonTheme: ElevatedButtonThemeData(
            style: ElevatedButton.styleFrom(
              backgroundColor: forest,
              foregroundColor: Colors.white,
              elevation: 0,
              minimumSize: const Size(0, 52),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),

          iconTheme: const IconThemeData(color: forest, size: 24),

          navigationBarTheme: NavigationBarThemeData(
            backgroundColor: Colors.white,
            indicatorColor: colors.primaryContainer,
            elevation: 0,
            height: 75,
          ),

          floatingActionButtonTheme: const FloatingActionButtonThemeData(
            backgroundColor: forest,
            foregroundColor: Colors.white,
            elevation: 2,
          ),

          snackBarTheme: SnackBarThemeData(
            backgroundColor: forest,
            contentTextStyle: const TextStyle(color: Colors.white),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
        home: Selector<StoreSession, bool>(
          selector: (_, session) => session.connected,
          builder: (context, connected, _) =>
              connected ? const ShopShell() : const LoginPage(),
        ),
      ),
    );
  }
}
