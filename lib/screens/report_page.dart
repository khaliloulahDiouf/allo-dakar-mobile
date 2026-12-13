import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../widgets/labels.dart';
import '../widgets/ui.dart';

/// Liste de mes signalements. Un signalement se crée depuis un trajet ou une
/// réservation, car le serveur exige une cible (utilisateur, trajet, réservation…).
class ReportsPage extends StatelessWidget {
  const ReportsPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Mes signalements')),
        body: LoadList(
          loader: ApiService.myReports,
          emptyText: 'Aucun signalement.\n'
              'Pour signaler un problème, ouvrez le trajet concerné '
              '(« Signaler ce trajet ») ou l’une de vos réservations (« Signaler »).',
          tile: (r) => Card(
            child: ListTile(
              leading: const Icon(Icons.flag),
              title: Text('${reportReasons['${r['reason']}'] ?? val(r['reason'])} · ${statusFr(r['status'])}'),
              subtitle: Text('${r['description'] ?? ''}'
                  '${r['resolution'] != null ? '\nRésolution : ${r['resolution']}' : ''}'.trim()),
              isThreeLine: r['resolution'] != null,
            ),
          ),
        ),
      );
}

/// Formulaire de signalement (POST /reports).
///
/// Le serveur exige au moins une cible : reportedUserId, tripId, bookingId ou
/// reviewId. Le conducteur est résolu en id utilisateur avant l'envoi.
class ReportPage extends StatefulWidget {
  final String? driverId;
  final String? driverName;
  final String? tripId;
  final String? bookingId;
  const ReportPage(
      {super.key, this.driverId, this.driverName, this.tripId, this.bookingId});
  @override
  State<ReportPage> createState() => _ReportPageState();
}

class _ReportPageState extends State<ReportPage> {
  String _reason = 'OTHER';
  final _description = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final w = widget;
    if (w.driverId == null && w.tripId == null && w.bookingId == null) {
      showError(context, 'Signalez depuis un trajet ou une réservation.');
      return;
    }
    setState(() => _busy = true);
    try {
      final reportedUserId =
          w.driverId == null ? null : await ApiService.driverUserId(w.driverId!);
      await ApiService.createReport(clean({
        'reason': _reason,
        'description': _description.text.trim(),
        'reportedUserId': reportedUserId,
        'tripId': w.tripId,
        'bookingId': w.bookingId,
      }));
      if (!mounted) return;
      showInfo(context, 'Signalement transmis');
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Signaler un problème')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          if (widget.driverId != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text('Conducteur signalé : ${widget.driverName ?? 'inconnu'}',
                  style: Theme.of(context).textTheme.titleMedium),
            ),
          dropdown<String>(
              label: 'Motif',
              value: _reason,
              items: reportReasons,
              onChanged: (v) {
                if (v != null) setState(() => _reason = v);
              }),
          field(_description, 'Décrivez le problème', lines: 5),
          FilledButton(
              onPressed: _busy ? null : _send,
              child: Text(_busy ? 'Envoi...' : 'Envoyer')),
        ]),
      );
}
