import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../services/api_service.dart';
import '../widgets/ui.dart';
import 'home_page.dart';
import 'dart:convert';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  bool _busy = false;
  String? _error;

  Future<void> _signIn() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (!await AuthService.login()) throw Exception('Connexion annulée');
      await ApiService.profile(); // crée le compte local au premier appel
      if (!mounted) return;
      Navigator.pushAndRemoveUntil(context,
          MaterialPageRoute(builder: (_) => const HomePage()), (_) => false);
    } catch (e) {
      // L'utilisateur a fermé la page Keycloak : ce n'est pas une erreur, on ne montre rien.
      if ('$e'.contains('UserCancelled')) return;
      final t = await AuthService.validAccessToken();
      if (t != null) {
        final p = jsonDecode(utf8
            .decode(base64Url.decode(base64Url.normalize(t.split('.')[1]))));
        debugPrint(
            'TOKEN sub=${p['sub']} scope=${p['scope']} azp=${p['azp']} cles=${(p as Map).keys.toList()}');
      }
      debugPrint('ERREUR CONNEXION : $e');
      if (mounted) setState(() => _error = errText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _header(BuildContext context) => Container(
        width: double.infinity,
        padding: EdgeInsets.fromLTRB(
            24, MediaQuery.paddingOf(context).top + 40, 24, 36),
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF00A34E), brandColor, Color(0xFF00632F)],
          ),
          borderRadius: BorderRadius.vertical(bottom: Radius.circular(36)),
        ),
        child: Column(children: [
          Container(
            width: 104,
            height: 104,
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                    color: Colors.black26,
                    blurRadius: 12,
                    offset: Offset(0, 4)),
              ],
            ),
            child:
                const Icon(Icons.directions_car, size: 58, color: brandColor),
          ),
          const SizedBox(height: 18),
          const Text('Allo Dakar',
              style: TextStyle(
                  fontSize: 34,
                  fontWeight: FontWeight.bold,
                  color: Colors.white)),
          const SizedBox(height: 6),
          const Text('Voyagez ensemble, partout au Sénégal',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 15, color: Colors.white70)),
        ]),
      );

  /// Fine bande vert-jaune-rouge, rappel du drapeau.
  Widget _flagStripe() => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 90, vertical: 18),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: const SizedBox(
            height: 5,
            child: Row(children: [
              Expanded(child: ColoredBox(color: brandColor)),
              Expanded(child: ColoredBox(color: sunColor)),
              Expanded(child: ColoredBox(color: redColor)),
            ]),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SingleChildScrollView(
          child: Column(children: [
            _header(context),
            _flagStripe(),
            Padding(
              padding: const EdgeInsets.fromLTRB(28, 4, 28, 28),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Text('Dalal ak jàmm',
                    style:
                        TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                const Text('Bienvenue',
                    style: TextStyle(color: Colors.black54)),
                const SizedBox(height: 28),
                FilledButton.icon(
                  onPressed: _busy ? null : _signIn,
                  icon: const Icon(Icons.login),
                  label: Text(
                      _busy ? 'Connexion...' : 'Se connecter / S’inscrire'),
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: Text('Erreur : $_error',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: redColor)),
                  ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => Navigator.pushReplacement(context,
                      MaterialPageRoute(builder: (_) => const HomePage())),
                  child: const Text('Explorer les trajets sans compte'),
                ),
              ]),
            ),
          ]),
        ),
      );
}
