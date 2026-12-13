import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';
import '../widgets/ui.dart';
import 'driver_public_page.dart';
import 'login_page.dart';
import 'payments_page.dart';
import 'report_page.dart';

class TripPage extends StatefulWidget {
  final String id;
  const TripPage({super.key, required this.id});
  @override
  State<TripPage> createState() => _TripPageState();
}

class _TripPageState extends State<TripPage> {
  late final Future<Map<String, dynamic>> _trip = ApiService.trip(widget.id);
  int _seats = 1;
  bool _busy = false;

  /// Ouvre l'adresse dans l'application de cartes du téléphone (Google Maps, Waze…).
  Future<void> _openMap(Map<String, dynamic> t) async {
    String clean(dynamic v) => v == null ? '' : '$v'.trim();
    final place = [
      clean(t['meetingPoint']).isNotEmpty ? clean(t['meetingPoint']) : clean(t['departureAddress']),
      clean(t['departureCity']),
      'Sénégal',
    ].where((e) => e.isNotEmpty).join(', ');
    final uri = Uri.https('www.google.com', '/maps/search/', {'api': '1', 'query': place});
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && mounted) showError(context, "Impossible d'ouvrir la carte.");
  }

  Future<void> _book() async {
    if (!await AuthService.signedIn) {
      if (!mounted) return;
      Navigator.push(
          context, MaterialPageRoute(builder: (_) => const LoginPage()));
      return;
    }
    setState(() => _busy = true);
    try {
      final booking = await ApiService.book(widget.id, _seats);
      if (!mounted) return;
      showInfo(context, 'Réservation créée. Le paiement la confirmera.');
      Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) => PaymentsPage(
                  bookingId: '${booking['id']}', amount: booking['totalAmount'])));
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _report(Map<String, dynamic> t) async {
    if (!await AuthService.signedIn) {
      if (!mounted) return;
      Navigator.push(
          context, MaterialPageRoute(builder: (_) => const LoginPage()));
      return;
    }
    if (!mounted) return;
    Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => ReportPage(
                driverId: t['driverId'] == null ? null : '${t['driverId']}',
                driverName:
                    t['driverFullName'] == null ? null : '${t['driverFullName']}',
                tripId: widget.id)));
  }

  Widget _section(String title, List<Widget> children) => Card(
        elevation: 0,
        margin: const EdgeInsets.only(bottom: 12),
        shape: cardShape,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title,
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            ...children,
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Détails du trajet')),
        body: FutureBuilder<Map<String, dynamic>>(
          future: _trip,
          builder: (context, s) {
            if (s.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (s.hasError) {
              return emptyState(Icons.error_outline, errText(s.error!));
            }
            final t = s.data!;
            final vehicle = t['vehicle'] is Map
                ? Map<String, dynamic>.from(t['vehicle'] as Map)
                : <String, dynamic>{};
            final available = int.tryParse('${t['availableSeats']}') ?? 0;
            final price = num.tryParse('${t['pricePerSeat']}') ?? 0;
            final canBook = t['status'] == 'PUBLISHED' && available > 0;
            final vehicleText = [vehicle['brand'], vehicle['model'], vehicle['color']]
                .where((x) => x != null)
                .join(' ');
            return Column(children: [
              Expanded(
                child: ListView(padding: const EdgeInsets.all(14), children: [
                  Card(
                    elevation: 0,
                    margin: const EdgeInsets.only(bottom: 12),
                    shape: cardShape,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                                '${val(t['departureCity'])} → ${val(t['destinationCity'])}',
                                style: const TextStyle(
                                    fontSize: 22, fontWeight: FontWeight.w800)),
                            const SizedBox(height: 6),
                            Text('${fmtIsoDate(t['departureDate'])} à ${fmtTime(t['departureTime'])}',
                                style: const TextStyle(fontSize: 15)),
                            const SizedBox(height: 10),
                            Row(children: [
                              statusChip(t['status']),
                              const Spacer(),
                              Text(money(t['pricePerSeat']),
                                  style: const TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.w800,
                                      color: brandColor)),
                              const Text(' / place'),
                            ]),
                          ]),
                    ),
                  ),
                  _section('Itinéraire', [
                    infoRow(Icons.trip_origin, 'Départ', t['departureAddress']),
                    infoRow(Icons.place, 'Arrivée', t['destinationAddress']),
                    infoRow(Icons.flag_circle, 'Point de rencontre', t['meetingPoint']),
                    infoRow(Icons.event_seat, 'Places',
                        '$available disponible(s) sur ${val(t['totalSeats'])}'),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: () => _openMap(t),
                        icon: const Icon(Icons.map_outlined),
                        label: const Text('Voir le lieu de départ sur la carte'),
                      ),
                    ),
                  ]),
                  _section('Conducteur et véhicule', [
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: UserAvatar(
                          userId: t['driverId'] == null ? null : '${t['driverId']}',
                          version: t['driverPhotoVersion'],
                          name: t['driverFullName'] == null
                              ? null
                              : '${t['driverFullName']}'),
                      title: Text(val(t['driverFullName'])),
                      subtitle: const Text('Voir le profil et les avis'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: t['driverId'] == null
                          ? null
                          : () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) => DriverPublicPage(
                                      driverId: '${t['driverId']}',
                                      photoVersion: t['driverPhotoVersion'],
                                      name: t['driverFullName'] == null
                                          ? null
                                          : '${t['driverFullName']}'))),
                    ),
                    infoRow(Icons.directions_car, 'Véhicule', vehicleText),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: () => _report(t),
                        icon: const Icon(Icons.flag_outlined),
                        label: const Text('Signaler ce trajet'),
                      ),
                    ),
                  ]),
                  if (t['description'] != null || t['rules'] != null)
                    _section('Informations', [
                      infoRow(Icons.notes, 'Description', t['description']),
                      infoRow(Icons.rule, 'Consignes', t['rules']),
                    ]),
                ]),
              ),
              Material(
                elevation: 8,
                color: Colors.white,
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                    child: Row(children: [
                      IconButton.outlined(
                          onPressed: _seats > 1 ? () => setState(() => _seats--) : null,
                          icon: const Icon(Icons.remove)),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Text('$_seats',
                            style: const TextStyle(
                                fontSize: 18, fontWeight: FontWeight.w700)),
                      ),
                      IconButton.outlined(
                          onPressed:
                              _seats < available ? () => setState(() => _seats++) : null,
                          icon: const Icon(Icons.add)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton(
                          onPressed: _busy || !canBook ? null : _book,
                          child: Text(_busy
                              ? 'Réservation...'
                              : canBook
                                  ? 'Réserver · ${money(price * _seats)}'
                                  : 'Indisponible'),
                        ),
                      ),
                    ]),
                  ),
                ),
              ),
            ]);
          },
        ),
      );
}
