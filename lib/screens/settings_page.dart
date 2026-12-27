import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../config.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';
import '../widgets/ui.dart';
import 'login_page.dart';
import 'profile_page.dart';

/// Version affichée dans « À propos » ; à garder alignée sur `version:` de pubspec.yaml.
const _appVersion = '1.0.0';

/// Paramètres du compte : coordonnées, état de vérification, accès à la modification du profil, à propos.
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late Future<Map<String, dynamic>> _profile = ApiService.profile();

  Future<void> _editProfile() async {
    await Navigator.push(
        context, MaterialPageRoute(builder: (_) => const ProfilePage()));
    if (!mounted) return;
    setState(() {
      _profile = ApiService.profile();
    });
  }

  Future<void> _changePassword() async {
    try {
      final done = await AuthService.changePassword();
      if (mounted && done) showInfo(context, 'Si vous avez validé le nouveau mot de passe, il est enregistré.');
    } catch (e) {
      // Fenêtre fermée par l'utilisateur : rien à signaler.
      final msg = '$e'.toLowerCase();
      if (mounted && !msg.contains('cancel') && !msg.contains('user_cancel')) {
        showError(context, 'Impossible de changer le mot de passe pour le moment.');
      }
    }
  }

  Future<void> _deleteAccount() async {
    final ok = await confirm(
        context,
        'Supprimer définitivement votre compte ? Vos informations personnelles (nom, téléphone, e-mail, photo, documents) '
        'seront effacées et vous ne pourrez plus vous connecter. Cette action est irréversible. '
        "L'historique des réservations et des paiements est conservé sans votre nom.");
    if (!ok) return;
    try {
      await ApiService.deleteAccount();
      // Le compte Keycloak n'existe plus : inutile d'ouvrir la page de déconnexion, on efface la session locale.
      await AuthService.logout();
      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const LoginPage()),
          (_) => false);
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Widget _section(String title) => Padding(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 6),
        child: Text(title.toUpperCase(),
            style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                letterSpacing: .6,
                color: Colors.black54)),
      );

  Widget _info(IconData icon, String label, String value, {bool? verified}) =>
      ListTile(
        leading: Icon(icon, color: brandColor),
        title: Text(label),
        subtitle: Text(value),
        trailing: verified == null
            ? null
            : Text(verified ? 'Vérifié' : 'Non vérifié',
                style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: verified ? brandColor : Colors.orange.shade800)),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Paramètres')),
        body: FutureBuilder<Map<String, dynamic>>(
          future: _profile,
          builder: (context, s) {
            if (s.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (s.hasError) return Center(child: Text(errText(s.error!)));
            final u = s.data!;
            final phone = '${u['phone'] ?? ''}'.trim();
            final email = realEmail(u['email']);
            return ListView(children: [
              _section('Compte'),
              _info(Icons.email_outlined, 'E-mail', email ?? 'Non renseigné',
                  verified: email == null ? null : u['emailVerified'] == true),
              _info(Icons.phone_outlined, 'Téléphone',
                  phone.isEmpty ? 'Non renseigné' : formatSnPhone(phone),
                  verified: phone.isEmpty ? null : u['phoneVerified'] == true),
              _info(Icons.verified_user_outlined, 'Statut du compte',
                  statusFr(u['status'])),
              ListTile(
                leading: const Icon(Icons.edit_outlined, color: brandColor),
                title: const Text('Modifier mes informations'),
                trailing: const Icon(Icons.chevron_right),
                onTap: _editProfile,
              ),
              _section('Sécurité'),
              ListTile(
                leading: const Icon(Icons.lock_outline, color: brandColor),
                title: const Text('Changer mon mot de passe'),
                trailing: const Icon(Icons.chevron_right),
                onTap: _changePassword,
              ),
              ListTile(
                leading: const Icon(Icons.person_off_outlined, color: Colors.red),
                title: const Text('Supprimer mon compte',
                    style: TextStyle(color: Colors.red)),
                onTap: _deleteAccount,
              ),
              _section('Application'),
              if (AppConfig.privacyUrl.isNotEmpty)
                ListTile(
                  leading: const Icon(Icons.privacy_tip_outlined, color: brandColor),
                  title: const Text('Politique de confidentialité'),
                  trailing: const Icon(Icons.open_in_new),
                  onTap: () => launchUrl(Uri.parse(AppConfig.privacyUrl),
                      mode: LaunchMode.externalApplication),
                ),
              ListTile(
                leading: const Icon(Icons.info_outline, color: brandColor),
                title: const Text('À propos'),
                subtitle: const Text('Version $_appVersion'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => showAboutDialog(
                  context: context,
                  applicationName: 'AndeTukki',
                  applicationVersion: _appVersion,
                  children: const [
                    Padding(
                      padding: EdgeInsets.only(top: 12),
                      child: Text(
                          'Covoiturage au Sénégal : trouvez un trajet ou proposez le vôtre.'),
                    ),
                  ],
                ),
              ),
            ]);
          },
        ),
      );
}
