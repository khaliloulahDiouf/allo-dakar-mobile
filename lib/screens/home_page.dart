import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';
import '../widgets/ui.dart';
import 'account_page.dart';
import 'become_driver_page.dart';
import 'bookings_page.dart';
import 'driver_page.dart';
import 'hub_page.dart';
import 'login_page.dart';
import 'phone_required_page.dart';
import 'search_tab.dart';
import 'trip_forms.dart';

/// Écran principal : barre de navigation Accueil / Rechercher / Annoncer /
/// Réservations / Profil. « Annoncer » ouvre un écran sans changer d'onglet.
class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _index = 0;
  final Set<int> _visited = {0}; // les onglets ne se chargent qu'à la première visite
  int _bookingsEpoch = 0; // recharge les réservations à chaque retour sur l'onglet
  bool? _signed;

  @override
  void initState() {
    super.initState();
    _refreshSigned();
  }

  Future<void> _refreshSigned() async {
    final ok = await AuthService.signedIn;
    if (mounted) setState(() => _signed = ok);
    if (ok) await _requirePhone();
  }

  bool _askingPhone = false;

  /// Un compte connecté sans numéro de téléphone doit en saisir un avant de continuer.
  Future<void> _requirePhone() async {
    if (_askingPhone) return;
    _askingPhone = true;
    try {
      final p = await ApiService.profile();
      final phone = '${p['phone'] ?? ''}'.trim();
      if (phone.isNotEmpty && phone != 'null') return;
      if (!mounted) return;
      final saved = await Navigator.push<bool>(
          context,
          MaterialPageRoute(
              fullscreenDialog: true,
              builder: (_) => const PhoneRequiredPage()));
      if (saved != true) _refreshSigned(); // l'utilisateur s'est déconnecté
    } catch (_) {
      // profil injoignable : on ne bloque pas l'accueil
    } finally {
      _askingPhone = false;
    }
  }

  Future<void> _goLogin() async {
    await Navigator.push(
        context, MaterialPageRoute(builder: (_) => const LoginPage()));
    _refreshSigned();
  }

  /// Renvoie true si connecté ; sinon ouvre la connexion et renvoie false.
  Future<bool> _ensureSignedIn() async {
    if (await AuthService.signedIn) return true;
    if (mounted) await _goLogin();
    return false;
  }

  Future<void> _openDriverSide() async {
    if (!await _ensureSignedIn()) return;
    final roles = await AuthService.roles();
    if (!mounted) return;
    await Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => roles.contains('DRIVER')
                ? const DriverPage()
                : const BecomeDriverPage()));
  }

  Future<void> _announce() async {
    if (!await _ensureSignedIn()) return;
    final roles = await AuthService.roles();
    if (!mounted) return;
    await Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => roles.contains('DRIVER')
                ? const CreateTripPage()
                : const BecomeDriverPage()));
  }

  void _select(int i) {
    if (i == 2) {
      _announce();
      return;
    }
    setState(() {
      _index = i;
      _visited.add(i);
      if (i == 3) _bookingsEpoch++;
    });
  }

  Widget _tab(int i, Widget page) =>
      _visited.contains(i) ? page : const SizedBox.shrink();

  /// Onglets réservés aux comptes connectés.
  Widget _authOnly(Widget page) {
    if (_signed == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_signed == true) return page;
    return Scaffold(
      appBar: AppBar(title: const Text('Connexion requise'), centerTitle: true),
      body: emptyState(Icons.lock_outline,
          'Connectez-vous pour accéder à cette section.'),
      bottomNavigationBar: Padding(
        padding: const EdgeInsets.all(16),
        child: FilledButton(
            onPressed: _goLogin, child: const Text('Se connecter')),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: IndexedStack(index: _index, children: [
          _tab(0, HubTab(onPassenger: () => _select(1), onDriver: _openDriverSide)),
          _tab(1, const SearchTab()),
          const SizedBox.shrink(),
          _tab(
              3,
              _authOnly(KeyedSubtree(
                  key: ValueKey('bookings-$_bookingsEpoch'),
                  child: const BookingsPage()))),
          _tab(4, _authOnly(const AccountTab())),
        ]),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: _select,
          destinations: const [
            NavigationDestination(
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home),
                label: 'Accueil'),
            NavigationDestination(icon: Icon(Icons.search), label: 'Rechercher'),
            NavigationDestination(
                icon: Icon(Icons.add_circle_outline),
                selectedIcon: Icon(Icons.add_circle),
                label: 'Annoncer'),
            NavigationDestination(
                icon: Icon(Icons.event_seat_outlined),
                selectedIcon: Icon(Icons.event_seat),
                label: 'Réservations'),
            NavigationDestination(
                icon: Icon(Icons.person_outline),
                selectedIcon: Icon(Icons.person),
                label: 'Profil'),
          ],
        ),
      );
}
