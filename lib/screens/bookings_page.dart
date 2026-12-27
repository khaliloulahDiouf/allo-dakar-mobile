import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/api_service.dart';
import '../widgets/ui.dart';
import 'disputes_page.dart';
import 'help_page.dart';
import 'payments_page.dart';
import 'report_page.dart';
import 'review_page.dart';

class BookingsPage extends StatefulWidget {
  const BookingsPage({super.key});
  @override
  State<BookingsPage> createState() => _BookingsPageState();
}

class _BookingsPageState extends State<BookingsPage> {
  final _list = GlobalKey<LoadListState>();
  // Trajets pour lesquels j'ai déjà laissé un avis.
  Set<String> _reviewedTrips = {};

  Future<List<dynamic>> _load() async {
    final bookings = await ApiService.myBookings();
    try {
      final reviews = await ApiService.myReviews();
      _reviewedTrips = {
        for (final r in reviews)
          if (r is Map && r['tripId'] != null) '${r['tripId']}'
      };
    } catch (_) {
      // sans la liste des avis, on garde le bouton visible : le serveur refuse un doublon
    }
    return bookings;
  }

  Future<void> _go(Widget page) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => page));
    _list.currentState?.reload();
  }

  /// Vrai si le départ est dans moins de [hours] h. Les heures des trajets sont celles du
  /// Sénégal (UTC+0, sans changement d'heure) : le calcul ne dépend pas du fuseau du téléphone.
  bool _tooLate(Map<String, dynamic> trip, int hours) {
    final d = DateTime.tryParse('${trip['departureDate']}');
    if (d == null) return false;
    final hhmm = fmtTime(trip['departureTime']).split(':');
    final h = hhmm.length == 2 ? int.tryParse(hhmm[0]) ?? 0 : 0;
    final m = hhmm.length == 2 ? int.tryParse(hhmm[1]) ?? 0 : 0;
    final departure = DateTime.utc(d.year, d.month, d.day, h, m);
    return DateTime.now().toUtc().isAfter(departure.subtract(Duration(hours: hours)));
  }

  /// Message d'information (annulation impossible ici) avec accès direct au service client.
  Future<void> _contactDialog(String message) async {
    final contact = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        content: Text(message),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false), child: const Text('Fermer')),
          FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Contacter le service client')),
        ],
      ),
    );
    if (contact == true && mounted) await _go(const HelpPage());
  }

  /// Annulation par le passager : le texte reprend exactement les règles du serveur
  /// (BookingServiceImpl.doCancel) selon que la réservation est payée en ligne, en espèces ou pas payée.
  Future<void> _cancel(Map<String, dynamic> b) async {
    final id = '${b['id']}';
    final trip = b['trip'] is Map
        ? Map<String, dynamic>.from(b['trip'] as Map)
        : <String, dynamic>{};
    final pay = '${b['paymentStatus']}';
    final String message;
    if (pay == 'PROCESSING') {
      await _contactDialog(
          'Un paiement est en cours de traitement pour cette réservation. Attendez qu’il soit '
          'confirmé avant d’annuler, ou contactez le service client.');
      return;
    } else if (pay != 'SUCCESS') {
      message = 'Annuler cette réservation ?\n\nElle n’a pas été payée : rien ne vous sera débité.';
    } else if (isCashBooking(b)) {
      message = 'Annuler cette réservation ?\n\n'
          'Les frais de réservation (${money(b['reservationFee'])}) payés dans l’appli ne sont pas '
          'remboursés. Vous ne devez rien au conducteur.';
    } else {
      Map<String, dynamic>? p;
      try {
        p = await ApiService.pricing();
      } catch (_) {
        // sans la politique, on garde un message général : le serveur applique la règle
      }
      if (!mounted) return;
      final hours = int.tryParse('${p?['cancellationWindowHours']}');
      final percent = num.tryParse('${p?['refundPercent']}');
      if (hours != null && _tooLate(trip, hours)) {
        await _contactDialog(
            'Annulation impossible moins de $hours h avant le départ. '
            'Pour une situation particulière, contactez le service client.');
        return;
      }
      if (hours == null || percent == null) {
        message = 'Annuler cette réservation ?\n\nLe remboursement éventuel dépend du délai '
            'avant le départ. Les frais de réservation ne sont jamais remboursés.';
      } else {
        final refund = (tripAmount(b) * percent / 100).round();
        message = 'Annuler cette réservation ?\n\n'
            'Vous serez remboursé de ${money(refund)} ($percent % du prix du trajet). '
            'Les frais de réservation (${money(b['reservationFee'])}) ne sont jamais remboursés.';
      }
    }
    if (!mounted || !await confirm(context, message)) return;
    try {
      await ApiService.cancelBooking(id, 'Annulation demandée par le passager');
    } catch (e) {
      if (mounted) showError(context, e);
    }
    // Recharger dans tous les cas : le serveur a pu annuler même si la réponse a échoué.
    if (mounted) _list.currentState?.reload();
  }

  Widget _extra(Map<String, dynamic> b) {
    final lines = <Widget>[];
    final refund = num.tryParse('${b['refundAmount'] ?? ''}');
    if (refund != null && refund > 0) {
      lines.add(Text(
          b['refundedAt'] != null
              ? 'Remboursé : ${money(refund)} le ${fmtIsoDate(b['refundedAt'])}'
              : 'Remboursement de ${money(refund)} en cours de traitement',
          style: const TextStyle(fontWeight: FontWeight.w600)));
    }
    final fee = num.tryParse('${b['reservationFee'] ?? ''}');
    if (fee != null && fee > 0) {
      lines.add(Text('dont frais de réservation : ${money(fee)}',
          style: const TextStyle(color: Colors.black54, fontSize: 12)));
    }
    final phone = b['driverPhone'];
    if (phone != null && '$phone'.trim().isNotEmpty) {
      lines.add(InkWell(
        onTap: () async {
          await Clipboard.setData(ClipboardData(text: '$phone'));
          if (mounted) showInfo(context, 'Numéro copié');
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(children: [
            const Icon(Icons.phone, size: 18, color: brandColor),
            const SizedBox(width: 6),
            Text('Conducteur : ${formatSnPhone('$phone')}',
                style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(width: 6),
            const Icon(Icons.copy, size: 14, color: Colors.black45),
          ]),
        ),
      ));
    }
    if (lines.isEmpty) return const SizedBox.shrink();
    return Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: lines));
  }

  Widget _tile(Map<String, dynamic> b) {
    final trip = b['trip'] is Map
        ? Map<String, dynamic>.from(b['trip'] as Map)
        : <String, dynamic>{};
    final id = '${b['id']}';
    final status = '${b['status']}';
    final pay = '${b['paymentStatus']}';
    final canPay = status == 'PENDING' && (pay == 'PENDING' || pay == 'FAILED');
    final cashNote = bookingPaymentText(b, forDriver: false);
    return Card(
      elevation: 0,
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      shape: cardShape,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${val(trip['departureCity'])} → ${val(trip['destinationCity'])}',
              style: const TextStyle(fontWeight: FontWeight.bold)),
          Text('${fmtIsoDate(trip['departureDate'])} à ${fmtTime(trip['departureTime'])}'
              ' · Réf. ${val(b['bookingReference'])}'),
          const SizedBox(height: 6),
          Wrap(spacing: 8, runSpacing: 4, children: [
            statusChip(status),
            if (cashNote == null) statusChip(pay, prefix: 'Paiement : '),
          ]),
          const SizedBox(height: 6),
          Text('Places : ${val(b['numberOfSeats'])} · Total : ${money(b['totalAmount'])}'),
          if (cashNote != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(cashNote, style: const TextStyle(fontWeight: FontWeight.w600)),
            ),
          _extra(b),
          Wrap(children: [
            if (canPay)
              TextButton(
                onPressed: () => _go(PaymentsPage(bookingId: id, amount: b['totalAmount'], booking: b)),
                child: const Text('Payer'),
              ),
            if (status == 'PENDING' || status == 'CONFIRMED')
              TextButton(
                  onPressed: () => _cancel(b),
                  child: const Text('Annuler la réservation')),
            if (status == 'COMPLETED' && trip['id'] != null && _reviewedTrips.contains('${trip['id']}'))
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                child: Text('Avis envoyé',
                    style: TextStyle(color: Colors.black54, fontWeight: FontWeight.w600)),
              )
            else if (status == 'COMPLETED' && trip['id'] != null)
              TextButton(
                  onPressed: () =>
                      _go(ReviewPage(tripId: '${trip['id']}', bookingId: id)),
                  child: const Text('Laisser un avis')),
            if (status != 'PENDING')
              TextButton(
                  onPressed: () => _go(DisputeFormPage(bookingId: id)),
                  child: const Text('Ouvrir un litige')),
            TextButton(
                onPressed: () => _go(ReportPage(
                    driverId: trip['driverId'] == null ? null : '${trip['driverId']}',
                    driverName: trip['driverFullName'] == null
                        ? null
                        : '${trip['driverFullName']}',
                    tripId: trip['id'] == null ? null : '${trip['id']}',
                    bookingId: id)),
                child: const Text('Signaler')),
          ]),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Mes réservations'), actions: [
          IconButton(
              tooltip: 'Aide et contact',
              onPressed: () => _go(const HelpPage()),
              icon: const Icon(Icons.support_agent)),
          IconButton(
              onPressed: () => _list.currentState?.reload(),
              icon: const Icon(Icons.refresh)),
        ]),
        body: LoadList(
            key: _list,
            loader: _load,
            tile: _tile,
            emptyText: 'Aucune réservation',
            emptyIcon: Icons.event_seat),
      );
}
