import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';
import '../widgets/ui.dart';
import 'driver_page.dart';
import 'driver_profile_pages.dart';

/// Explique comment devenir conducteur et indique où en est le compte.
/// Tout compte connecté peut envoyer son permis et sa carte grise ; quand un
/// administrateur les approuve, le rôle DRIVER est activé dans Keycloak et le profil
/// passe à VERIFIED (le conducteur se reconnecte pour recevoir le nouveau rôle).
class BecomeDriverPage extends StatefulWidget {
  const BecomeDriverPage({super.key});
  @override
  State<BecomeDriverPage> createState() => _BecomeDriverPageState();
}

class _BecomeDriverPageState extends State<BecomeDriverPage> {
  late final Future<Set<String>> _roles = AuthService.roles();
  late Future<Map<String, dynamic>?> _profile = _loadProfile();

  Future<Map<String, dynamic>?> _loadProfile() async {
    try {
      return await ApiService.driverProfile();
    } catch (_) {
      return null;
    }
  }

  void _openDriverSpace() => Navigator.pushReplacement(
      context, MaterialPageRoute(builder: (_) => const DriverPage()));

  /// Ouvre l'envoi des documents, puis recharge le statut de vérification au retour.
  Future<void> _openVerification() async {
    await Navigator.push(
        context, MaterialPageRoute(builder: (_) => const VerificationPage()));
    if (mounted) {
      setState(() {
        _profile = _loadProfile();
      });
    }
  }

  Widget _step(int n, String title, String text) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          CircleAvatar(
              radius: 13,
              backgroundColor: brandColor,
              child: Text('$n',
                  style: const TextStyle(color: Colors.white, fontSize: 13))),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
              Text(text, style: const TextStyle(color: Colors.black54)),
            ]),
          ),
        ]),
      );

  Widget _statusCard() => FutureBuilder<Set<String>>(
        future: _roles,
        builder: (context, s) {
          if (s.connectionState != ConnectionState.done) {
            return const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()));
          }
          final isDriver = s.data?.contains('DRIVER') == true;
          if (!isDriver) {
            return Card(
              elevation: 0,
              shape: cardShape,
              color: const Color(0xFFFFF7E0),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Envoyez vos documents pour devenir conducteur',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  const Text('Un administrateur vérifie votre permis et votre carte grise. '
                      'Une fois approuvés, le rôle conducteur est activé : déconnectez-vous '
                      'puis reconnectez-vous pour que l’application le prenne en compte.'),
                  const SizedBox(height: 10),
                  FutureBuilder<Map<String, dynamic>?>(
                    future: _profile,
                    builder: (context, p) => p.data == null
                        ? const SizedBox.shrink()
                        : Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Row(children: [
                              const Text('Vérification : '),
                              statusChip(p.data!['verificationStatus']),
                            ]),
                          ),
                  ),
                  FilledButton(
                      onPressed: _openVerification,
                      child: const Text('Envoyer mes documents')),
                ]),
              ),
            );
          }
          return FutureBuilder<Map<String, dynamic>?>(
            future: _profile,
            builder: (context, p) => Card(
              elevation: 0,
              shape: cardShape,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Le rôle conducteur est activé',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  if (p.connectionState != ConnectionState.done)
                    const LinearProgressIndicator()
                  else if (p.data != null)
                    Row(children: [
                      const Text('Vérification : '),
                      statusChip(p.data!['verificationStatus']),
                    ]),
                  const SizedBox(height: 12),
                  FilledButton(
                      onPressed: _openDriverSpace,
                      child: const Text('Ouvrir l’espace conducteur')),
                ]),
              ),
            ),
          );
        },
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Devenir conducteur')),
        body: ListView(padding: const EdgeInsets.all(14), children: [
          Card(
            elevation: 0,
            shape: cardShape,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Proposez vos trajets',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                _step(1, 'Envoyer vos documents',
                    'Photo ou PDF du permis de conduire et de la carte grise.'),
                _step(2, 'Attendre la vérification',
                    'Vous êtes notifié(e) à l’approbation, puis vous vous reconnectez.'),
                _step(3, 'Ajouter votre véhicule',
                    'Espace conducteur, onglet Profil, Mes véhicules.'),
                _step(4, 'Publier vos trajets', 'Possible une fois le profil vérifié.'),
              ]),
            ),
          ),
          const SizedBox(height: 12),
          _statusCard(),
        ]),
      );
}
