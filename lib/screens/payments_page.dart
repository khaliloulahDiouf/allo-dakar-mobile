import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/api_service.dart';
import '../widgets/ui.dart';

/// Moyens de paiement acceptés par l'API (enum PaymentMethod).
const paymentMethods = {
  'WAVE': 'Wave',
  'ORANGE_MONEY': 'Orange Money',
  'MOBILE_MONEY': 'Mobile Money',
  'CARD': 'Carte bancaire',
  'CASH': 'Espèces',
  'BANK_TRANSFER': 'Virement bancaire',
  'OTHER': 'Autre',
};

class PaymentsPage extends StatefulWidget {
  final String? bookingId;
  final dynamic amount;

  /// Moyen déjà choisi dans la fenêtre de réservation : le paiement démarre tout seul.
  /// S'il échoue, l'écran de choix habituel s'affiche pour réessayer.
  final String? autoMethod;
  const PaymentsPage({super.key, this.bookingId, this.amount, this.autoMethod});
  @override
  State<PaymentsPage> createState() => _PaymentsPageState();
}

class _PaymentsPageState extends State<PaymentsPage> with WidgetsBindingObserver {
  String? _method;
  bool _busy = false;
  Map<String, dynamic>? _payment;
  Future<List<String>>? _methods;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.bookingId != null) {
      _methods = ApiService.paymentMethodCodes(bookingId: widget.bookingId);
      if (widget.autoMethod != null) {
        _method = widget.autoMethod;
        _busy = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _pay();
        });
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Au retour de Wave / Orange Money (l'utilisateur revient dans l'application), on relit le statut.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final p = _payment;
    if (state == AppLifecycleState.resumed && p != null && !_busy) {
      final status = '${p['status']}';
      if (status == 'PENDING' || status == 'PROCESSING') _refreshStatus();
    }
  }

  Future<void> _openCheckout(String url) async {
    final uri = Uri.tryParse(url);
    final ok = uri != null && await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      showError(context, "Impossible d'ouvrir la page de paiement. Réessayez.");
    }
  }

  Future<void> _pay() async {
    setState(() => _busy = true);
    try {
      final p = await ApiService.pay(widget.bookingId!, _method!);
      if (mounted) setState(() => _payment = p);
      final url = p['checkoutUrl'];
      if (url != null && '$url'.isNotEmpty) await _openCheckout('$url');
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

  Widget _chooseMethod() => FutureBuilder<List<String>>(
        future: _methods,
        builder: (context, s) {
          if (s.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (s.hasError) {
            return Center(
                child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(errText(s.error!), textAlign: TextAlign.center),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                    onPressed: () => setState(() {
                          _methods = ApiService.paymentMethodCodes(bookingId: widget.bookingId);
                        }),
                    icon: const Icon(Icons.refresh),
                    label: const Text('Réessayer')),
              ]),
            ));
          }
          final methods = s.data ?? const <String>[];
          if (methods.isEmpty) {
            return emptyState(Icons.payments_outlined,
                'Le paiement en ligne n\'est pas encore disponible. Revenez plus tard.');
          }
          return ListView(padding: const EdgeInsets.all(18), children: [
            if (widget.amount != null)
              Text('Montant à payer : ${money(widget.amount)}',
                  style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            const Text('Choisissez un moyen de paiement (ceux acceptés par le conducteur) :'),
            for (final code in methods)
              ListTile(
                leading: Icon(_method == code
                    ? Icons.radio_button_checked
                    : Icons.radio_button_unchecked),
                title: Text(paymentMethods[code] ?? code),
                onTap: () => setState(() => _method = code),
              ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: _busy || _method == null ? null : _pay,
              child: Text(_busy
                  ? 'Traitement...'
                  : _method == 'CASH'
                      ? 'Confirmer, je paierai en espèces'
                      : 'Payer'),
            ),
            const SizedBox(height: 12),
            Text(_method == 'CASH'
                ? 'Vous réglerez le conducteur en espèces. La réservation est confirmée tout de suite.'
                : 'La réservation est confirmée seulement après succès du paiement.'),
          ]);
        },
      );

  Widget _result() {
    final p = _payment!;
    final status = '${p['status']}';
    final cash = '${p['paymentMethod']}' == 'CASH';
    // En espèces, le paiement reste « en attente » jusqu'au trajet : rien à actualiser.
    final pending = !cash && (status == 'PENDING' || status == 'PROCESSING');
    final icon = cash || status == 'SUCCESS'
        ? Icons.check_circle
        : pending
            ? Icons.hourglass_top
            : Icons.error_outline;
    return ListView(padding: const EdgeInsets.all(24), children: [
      Icon(icon, size: 72),
      const SizedBox(height: 12),
      Text(cash ? 'Réservation confirmée' : 'Paiement : ${statusFr(status)}',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleLarge),
      if (cash)
        const Padding(
          padding: EdgeInsets.only(top: 6),
          child: Text('Vous réglerez le conducteur en espèces.', textAlign: TextAlign.center),
        ),
      Text('Référence : ${val(p['paymentReference'])}', textAlign: TextAlign.center),
      if (p['failureReason'] != null)
        Text('${p['failureReason']}', textAlign: TextAlign.center),
      const SizedBox(height: 20),
      if (pending && p['checkoutUrl'] != null)
        FilledButton.icon(
            onPressed: () => _openCheckout('${p['checkoutUrl']}'),
            icon: const Icon(Icons.open_in_new),
            label: const Text('Ouvrir la page de paiement')),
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
            : (_payment == null
                ? (_busy && widget.autoMethod != null
                    ? const Center(child: CircularProgressIndicator())
                    : _chooseMethod())
                : _result()),
      );
}
