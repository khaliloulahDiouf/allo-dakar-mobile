import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';
import '../widgets/ui.dart';

/// Écran bloquant : tout compte connecté doit avoir un numéro de téléphone.
/// Se ferme avec `true` une fois le numéro enregistré, `false` si l'utilisateur se déconnecte.
class PhoneRequiredPage extends StatefulWidget {
  const PhoneRequiredPage({super.key});
  @override
  State<PhoneRequiredPage> createState() => _PhoneRequiredPageState();
}

class _PhoneRequiredPageState extends State<PhoneRequiredPage> {
  final _phone = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final phone = normalizeSnPhone(_phone.text.trim());
    if (phone == null) {
      showError(context, 'Numéro invalide. Exemple : 77 123 45 67');
      return;
    }
    setState(() => _busy = true);
    try {
      await ApiService.updateProfile({'phone': phone});
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _signOut() async {
    setState(() => _busy = true);
    try {
      await AuthService.signOut();
    } catch (_) {
      await AuthService.logout();
    }
    if (mounted) Navigator.pop(context, false);
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: false,
        child: Scaffold(
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                const SizedBox(height: 32),
                const Icon(Icons.phone_in_talk, size: 64, color: brandColor),
                const SizedBox(height: 16),
                const Text('Votre numéro de téléphone',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
                const SizedBox(height: 12),
                const Text(
                    'Il est obligatoire : après la confirmation d’une réservation, '
                    'le conducteur et le passager l’utilisent pour se joindre.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.black54)),
                const SizedBox(height: 24),
                field(_phone, 'Téléphone (ex. 77 123 45 67)',
                    keyboardType: TextInputType.phone, icon: Icons.phone),
                const SizedBox(height: 12),
                FilledButton(
                    onPressed: _busy ? null : _save,
                    child: _busy
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : const Text('Enregistrer')),
                const SizedBox(height: 8),
                TextButton(
                    onPressed: _busy ? null : _signOut,
                    child: const Text('Se déconnecter')),
              ],
            ),
          ),
        ),
      );
}
