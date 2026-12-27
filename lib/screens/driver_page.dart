import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/api_service.dart';
import '../widgets/ui.dart';
import 'driver_profile_pages.dart';
import 'notifications_page.dart';
import 'trip_forms.dart';
import 'vehicles_page.dart';

class DriverPage extends StatefulWidget {
  const DriverPage({super.key});
  @override
  State<DriverPage> createState() => _DriverPageState();
}

class _DriverPageState extends State<DriverPage> {
  final _trips = GlobalKey<LoadListState>();
  late Future<Map<String, dynamic>> _driver = ApiService.driverProfile();

  Future<void> _publish(String id) async {
    try {
      await ApiService.publishTrip(id);
      if (!mounted) return;
      showInfo(context, 'Trajet publié');
      _trips.currentState?.reload();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _cancel(String id) async {
    if (!await confirm(context, 'Annuler ce trajet ?')) return;
    try {
      await ApiService.cancelTrip(id, 'Annulé par le conducteur');
      if (!mounted) return;
      showInfo(context, 'Trajet annulé');
      _trips.currentState?.reload();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  /// Vrai si l'heure de départ est passée (le serveur n'accepte la fin du trajet qu'après).
  bool _departed(Map<String, dynamic> t) {
    final d = DateTime.tryParse('${t['departureDate']}');
    if (d == null) return false;
    final hhmm = fmtTime(t['departureTime']).split(':');
    final h = hhmm.length == 2 ? int.tryParse(hhmm[0]) ?? 0 : 0;
    final m = hhmm.length == 2 ? int.tryParse(hhmm[1]) ?? 0 : 0;
    return DateTime(d.year, d.month, d.day, h, m).isBefore(DateTime.now());
  }

  Future<void> _complete(String id) async {
    if (!await confirm(context,
        'Terminer ce trajet ? Les passagers pourront ensuite laisser un avis.')) {
      return;
    }
    try {
      await ApiService.completeTrip(id);
      if (!mounted) return;
      showInfo(context, 'Trajet terminé');
    } catch (e) {
      if (mounted) showError(context, e);
    }
    if (mounted) _trips.currentState?.reload();
  }

  Future<void> _push(Widget page) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => page));
    if (!mounted) return;
    _trips.currentState?.reload();
    setState(() {
      _driver = ApiService.driverProfile();
    });
  }

  Widget _tripTab() => LoadList(
        key: _trips,
        loader: ApiService.driverTrips,
        emptyText: 'Aucun trajet. Créez votre premier trajet avec le bouton +.',
        tile: (t) {
          final status = '${t['status']}';
          final id = '${t['id']}';
          return Card(
            child: Column(children: [
              tripListTile(t),
              Wrap(children: [
                if (status == 'DRAFT')
                  TextButton(onPressed: () => _publish(id), child: const Text('Publier')),
                if (status == 'DRAFT' || status == 'PUBLISHED')
                  TextButton(
                      onPressed: () => _push(EditTripPage(trip: t)),
                      child: const Text('Modifier')),
                if (status == 'DRAFT' || status == 'PUBLISHED' || status == 'FULL')
                  TextButton(onPressed: () => _cancel(id), child: const Text('Annuler')),
                if ((status == 'PUBLISHED' || status == 'FULL' || status == 'EXPIRED') &&
                    _departed(t))
                  TextButton(
                      onPressed: () => _complete(id), child: const Text('Terminer le trajet')),
                if (status == 'EXPIRED' || status == 'CANCELLED' || status == 'COMPLETED')
                  TextButton(
                      onPressed: () => _push(CreateTripPage(template: t)),
                      child: const Text('Republier')),
              ]),
            ]),
          );
        },
      );

  bool _hasPhone(Map<String, dynamic> b) =>
      b['passengerPhone'] != null && '${b['passengerPhone']}'.trim().isNotEmpty;

  Widget _receivedTab() => LoadList(
        loader: ApiService.receivedBookings,
        emptyText: 'Aucune réservation reçue',
        tile: (b) {
          final trip = b['trip'] is Map
              ? Map<String, dynamic>.from(b['trip'] as Map)
              : <String, dynamic>{};
          final payNote = bookingPaymentText(b, forDriver: true);
          return Card(
            child: ListTile(
              title: Text(
                  '${val(trip['departureCity'])} → ${val(trip['destinationCity'])}'),
              subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Réf. ${val(b['bookingReference'])} · ${val(b['numberOfSeats'])} place(s)'),
                Text(payNote == null
                    ? '${statusFr(b['status'])} · paiement ${statusFr(b['paymentStatus'])}'
                    : statusFr(b['status'])),
                if (payNote != null)
                  Text(payNote, style: const TextStyle(fontWeight: FontWeight.w700)),
                if (_hasPhone(b))
                  Text('Passager : ${formatSnPhone('${b['passengerPhone']}')} (appuyer pour copier)'),
              ]),
              isThreeLine: true,
              onTap: !_hasPhone(b)
                  ? null
                  : () async {
                      await Clipboard.setData(ClipboardData(text: '${b['passengerPhone']}'));
                      if (mounted) showInfo(context, 'Numéro copié');
                    },
              // Prix du trajet : les frais de réservation ne reviennent pas au conducteur.
              trailing: Text(money(tripAmount(b))),
            ),
          );
        },
      );

  Widget _profileTab() => ListView(padding: const EdgeInsets.all(12), children: [
        FutureBuilder<Map<String, dynamic>>(
          future: _driver,
          builder: (context, s) {
            if (s.connectionState != ConnectionState.done) {
              return const Padding(
                  padding: EdgeInsets.all(16),
                  child: Center(child: CircularProgressIndicator()));
            }
            if (s.hasError) {
              return Card(child: ListTile(title: Text(errText(s.error!))));
            }
            final d = s.data!;
            return Card(
              child: ListTile(
                leading: const Icon(Icons.verified_user),
                title: Text('Vérification : ${statusFr(d['verificationStatus'])}'),
                subtitle: Text('Trajets : ${val(d['totalTrips'])} · '
                    'Avis : ${val(d['totalReviews'])} · Note : ${val(d['averageRating'])}'),
              ),
            );
          },
        ),
        ListTile(
            leading: const Icon(Icons.car_rental),
            title: const Text('Mes véhicules'),
            onTap: () => _push(const VehiclesPage())),
        ListTile(
            leading: const Icon(Icons.credit_card),
            title: const Text('Permis de conduire'),
            onTap: () => _push(const DriverLicensePage())),
        ListTile(
            leading: const Icon(Icons.badge),
            title: const Text('Envoyer un justificatif'),
            onTap: () => _push(const VerificationPage())),
      ]);

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 3,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Espace conducteur'),
            actions: [
              IconButton(
                  tooltip: 'Notifications',
                  icon: const Icon(Icons.notifications_none),
                  onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const NotificationsPage()))),
            ],
            bottom: const TabBar(tabs: [
              Tab(text: 'Trajets'),
              Tab(text: 'Réservations'),
              Tab(text: 'Profil'),
            ]),
          ),
          floatingActionButton: FloatingActionButton(
            tooltip: 'Créer un trajet',
            onPressed: () => _push(const CreateTripPage()),
            child: const Icon(Icons.add),
          ),
          body: TabBarView(children: [_tripTab(), _receivedTab(), _profileTab()]),
        ),
      );
}
