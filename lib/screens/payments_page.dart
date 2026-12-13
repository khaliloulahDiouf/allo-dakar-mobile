import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../widgets/ui.dart';

/// Moyens de paiement acceptés par l'API (enum PaymentMethod).
const paymentMethods = {
  'MOBILE_MONEY': 'Mobile Money (Wave, Orange Money…)',
  'CARD': 'Carte bancaire',
  'CASH': 'Espèces',
  'BANK_TRANSFER': 'Virement bancaire',
  'OTHER': 'Autre',
};

class PaymentsPage extends StatefulWidget {
  final String? bookingId;
  final dynamic amount;
  const PaymentsPage({super.key, this.bookingId, this.amount});
  @override
  State<PaymentsPage> createState() => _PaymentsPageState();
}

class _PaymentsPageState extends State<PaymentsPage> {
  String? _method;
  bool _busy = false;
  Map<String, dynamic>? _payment;

  Future<void> _pay() async {
    setState(() => _busy = true);
    try {
      final p = await ApiService.pay(widget.bookingId!, _method!);
      if (mounted) setState(() => _payment = p);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _refreshStatus() async {
    setState(() => _busy = true);
    try {
      final p = await ApiService.payment('${_payment!['id']}');
      if (mounted) setState(() => _payment = p);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _history() => LoadList(
        loader: ApiService.myPayments,
        emptyText: 'Aucun paiement',
        tile: (p) => Card(
          child: ListTile(
            title: Text(money(p['amount'])),
            subtitle: Text(
                '${paymentMethods['${p['paymentMethod']}'] ?? val(p['paymentMethod'])} · ${statusFr(p['status'])}'),
            trailing: Text(val(p['paymentReference'])),
          ),
        ),
      );

  Widget _chooseMethod() => ListView(padding: const EdgeInsets.all(18), children: [
        if (widget.amount != null)
          Text('Montant à payer : ${money(widget.amount)}',
              style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 12),
        const Text('Choisissez un moyen de paiement :'),
        for (final e in paymentMethods.entries)
          ListTile(
            leading: Icon(_method == e.key
                ? Icons.radio_button_checked
                : Icons.radio_button_unchecked),
            title: Text(e.value),
            onTap: () => setState(() => _method = e.key),
          ),
        const SizedBox(height: 8),
        FilledButton(
          onPressed: _busy || _method == null ? null : _pay,
          child: Text(_busy ? 'Traitement...' : 'Payer'),
        ),
        const SizedBox(height: 12),
        const Text('La réservation est confirmée seulement après succès du paiement.'),
      ]);

  Widget _result() {
    final p = _payment!;
    final status = '${p['status']}';
    final pending = status == 'PENDING' || status == 'PROCESSING';
    final icon = status == 'SUCCESS'
        ? Icons.check_circle
        : pending
            ? Icons.hourglass_top
            : Icons.error_outline;
    return ListView(padding: const EdgeInsets.all(24), children: [
      Icon(icon, size: 72),
      const SizedBox(height: 12),
      Text('Paiement : ${statusFr(status)}',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleLarge),
      Text('Référence : ${val(p['paymentReference'])}', textAlign: TextAlign.center),
      if (p['failureReason'] != null)
        Text('${p['failureReason']}', textAlign: TextAlign.center),
      const SizedBox(height: 20),
      if (pending)
        OutlinedButton(
            onPressed: _busy ? null : _refreshStatus,
            child: const Text('Actualiser le statut')),
      if (status == 'FAILED')
        OutlinedButton(
            onPressed: () => setState(() => _payment = null),
            child: const Text('Réessayer')),
      FilledButton(
          onPressed: () => Navigator.pop(context), child: const Text('Terminer')),
    ]);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Paiements')),
        body: widget.bookingId == null
            ? _history()
            : (_payment == null ? _chooseMethod() : _result()),
      );
}
