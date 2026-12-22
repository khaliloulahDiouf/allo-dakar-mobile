import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/api_service.dart';
import '../widgets/ui.dart';
import 'disputes_page.dart';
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

  Future<void> _cancel(String id, {bool paid = false}) async {
    var message = 'Annuler cette réservation ?';
    if (paid) {
      try {
        final p = await ApiService.pricing();
        final fee = money(p['reservationFee']);
        message = 'Annuler cette réservation ?\n\n'
            'Vous serez remboursé de ${val(p['refundPercent'])} % du prix du trajet si vous '
            'annulez au moins ${val(p['cancellationWindowHours'])} h avant le départ, '
            'sinon rien n’est remboursé. Les frais de réservation ($fee) ne sont jamais remboursés.';
      } catch (_) {
        // sans la politique, on garde le message simple : le serveur applique la règle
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
            statusChip(pay, prefix: 'Paiement : '),
          ]),
          const SizedBox(height: 6),
          Text('Places : ${val(b['numberOfSeats'])} · Total : ${money(b['totalAmount'])}'),
          _extra(b),
          Wrap(children: [
            if (canPay)
              TextButton(
                onPressed: () => _go(PaymentsPage(bookingId: id, amount: b['totalAmount'], booking: b)),
                child: const Text('Payer'),
              ),
            if (status == 'PENDING' || status == 'CONFIRMED')
              TextButton(
                  onPressed: () => _cancel(id, paid: pay == 'SUCCESS'),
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
