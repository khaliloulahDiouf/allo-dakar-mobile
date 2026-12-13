import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'services/auth_service.dart';
import 'screens/home_page.dart';
import 'screens/login_page.dart';
import 'widgets/ui.dart';

final navigatorKey = GlobalKey<NavigatorState>();

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Session perdue (refresh refusé) : retour automatique à la connexion.
  AuthService.onSessionExpired = () {
    navigatorKey.currentState?.pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginPage()), (_) => false);
  };
  runApp(const AlloDakarApp());
}

class AlloDakarApp extends StatelessWidget {
  const AlloDakarApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Allo Dakar',
        navigatorKey: navigatorKey,
        locale: const Locale('fr'),
        supportedLocales: const [Locale('fr')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        debugShowCheckedModeBanner: false,
        theme: _theme(),
        home: const _Gate(),
      );
}

/// Thème Material 3 aux couleurs du Sénégal (vert, or, rouge sur fond sable).
ThemeData _theme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: brandColor,
    primary: brandColor,
    secondary: sunColor,
    error: redColor,
    surface: sandColor,
  );
  const radius = BorderRadius.all(Radius.circular(14));
  const buttonSize = Size(64, 50);
  const buttonShape = RoundedRectangleBorder(borderRadius: radius);
  const inputRadius = BorderRadius.all(Radius.circular(12));
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: sandColor,
    appBarTheme: const AppBarTheme(
      scrolledUnderElevation: 0,
      backgroundColor: sandColor,
      surfaceTintColor: Colors.transparent,
      foregroundColor: Color(0xFF1E1B16),
    ),
    cardTheme: const CardThemeData(
      color: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: cardShape,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style:
          FilledButton.styleFrom(minimumSize: buttonSize, shape: buttonShape),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style:
          ElevatedButton.styleFrom(minimumSize: buttonSize, shape: buttonShape),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: buttonSize,
        shape: buttonShape,
        side: const BorderSide(color: brandColor),
      ),
    ),
    inputDecorationTheme: const InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(borderRadius: inputRadius),
      enabledBorder: OutlineInputBorder(
          borderRadius: inputRadius, borderSide: BorderSide(color: sandBorder)),
      focusedBorder: OutlineInputBorder(
          borderRadius: inputRadius,
          borderSide: BorderSide(color: brandColor, width: 2)),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      indicatorColor: sunColor.withValues(alpha: 0.25),
    ),
    tabBarTheme: const TabBarThemeData(
      indicatorColor: sunColor,
      labelColor: brandColor,
      unselectedLabelColor: Colors.black54,
    ),
    dividerTheme: const DividerThemeData(color: sandBorder),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}

/// Choisit l'écran de départ selon la session (vérifiée une seule fois).
class _Gate extends StatefulWidget {
  const _Gate();
  @override
  State<_Gate> createState() => _GateState();
}

class _GateState extends State<_Gate> {
  late final Future<Widget> _start = _decide();

  Future<Widget> _decide() async =>
      await AuthService.signedIn ? const HomePage() : const LoginPage();

  @override
  Widget build(BuildContext context) => FutureBuilder<Widget>(
        future: _start,
        builder: (context, s) {
          if (s.connectionState != ConnectionState.done || !s.hasData) {
            return const Scaffold(
                body: Center(child: CircularProgressIndicator()));
          }
          return s.data!;
        },
      );
}
