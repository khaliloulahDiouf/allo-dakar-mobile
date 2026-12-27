import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';
import '../widgets/ui.dart';
import 'become_driver_page.dart';
import 'disputes_page.dart';
import 'driver_page.dart';
import 'help_page.dart';
import 'login_page.dart';
import 'notifications_page.dart';
import 'payments_page.dart';
import 'profile_page.dart';
import 'report_page.dart';
import 'settings_page.dart';

/// Onglet « Profil » : identité, accès aux autres écrans et déconnexion.
class AccountTab extends StatefulWidget {
  const AccountTab({super.key});
  @override
  State<AccountTab> createState() => _AccountTabState();
}

class _AccountTabState extends State<AccountTab> {
  late Future<Map<String, dynamic>> _profile = ApiService.profile();
  late final Future<Set<String>> _roles = AuthService.roles();

  void _go(Widget page) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => page));

  /// Ouvre « Modifier mon profil » depuis la carte d'identité, puis rafraîchit le nom affiché.
  Future<void> _editProfile() async {
    await Navigator.push(
        context, MaterialPageRoute(builder: (_) => const ProfilePage()));
    if (!mounted) return;
    setState(() {
      _profile = ApiService.profile();
    });
  }

  Widget _tile(IconData icon, String title, Widget page) => ListTile(
        leading: Icon(icon, color: brandColor),
        title: Text(title),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => _go(page),
      );

  Widget _header() => FutureBuilder<Map<String, dynamic>>(
        future: _profile,
        builder: (context, s) {
          final u = s.data ?? <String, dynamic>{};
          final name = '${u['firstName'] ?? ''} ${u['lastName'] ?? ''}'.trim();
          return Card(
            elevation: 0,
            margin: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            shape: cardShape,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: _editProfile,
              child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(children: [
                UserAvatar(
                    userId: u['id'] == null ? null : '${u['id']}',
                    version: u['photoVersion'],
                    name: name,
                    radius: 28),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(name.isEmpty ? 'Mon compte' : name,
                        style: const TextStyle(
                            fontSize: 17, fontWeight: FontWeight.w800)),
                    if (realEmail(u['email']) != null)
                      Text('${realEmail(u['email'])}',
                          style: const TextStyle(color: Colors.black54)),
                    const SizedBox(height: 2),
                    const Text('Modifier mon profil',
                        style: TextStyle(
                            color: brandColor,
                            fontSize: 13,
                            fontWeight: FontWeight.w600)),
                  ]),
                ),
                const Icon(Icons.chevron_right),
              ]),
            ),
            ),
          );
        },
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Profil'), centerTitle: true),
        body: ListView(children: [
          _header(),
          FutureBuilder<Set<String>>(
            future: _roles,
            builder: (context, s) {
              final isDriver = s.data?.contains('DRIVER') == true;
              return _tile(
                  Icons.directions_car,
                  isDriver ? 'Espace conducteur' : 'Devenir conducteur',
                  isDriver ? const DriverPage() : const BecomeDriverPage());
            },
          ),
          _tile(Icons.payments, 'Mes paiements', const PaymentsPage()),
          _tile(Icons.notifications, 'Notifications', const NotificationsPage()),
          _tile(Icons.gavel, 'Mes litiges', const DisputesPage()),
          _tile(Icons.flag, 'Mes signalements', const ReportsPage()),
          _tile(Icons.support_agent, 'Aide et contact', const HelpPage()),
          _tile(Icons.settings, 'Paramètres', const SettingsPage()),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.logout, color: Colors.red),
            title: const Text('Déconnexion', style: TextStyle(color: Colors.red)),
            onTap: () async {
              await AuthService.signOut();
              if (!context.mounted) return;
              Navigator.pushAndRemoveUntil(
                  context,
                  MaterialPageRoute(builder: (_) => const LoginPage()),
                  (_) => false);
            },
          ),
        ]),
      );
}
