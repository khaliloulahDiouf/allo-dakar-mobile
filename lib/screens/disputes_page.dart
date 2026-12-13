import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../widgets/labels.dart';
import '../widgets/ui.dart';

class DisputesPage extends StatefulWidget {
  const DisputesPage({super.key});
  @override
  State<DisputesPage> createState() => _DisputesPageState();
}

class _DisputesPageState extends State<DisputesPage> {
  final _list = GlobalKey<LoadListState>();

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Mes litiges')),
        floatingActionButton: FloatingActionButton(
          tooltip: 'Ouvrir un litige',
          onPressed: () async {
            await Navigator.push(context,
                MaterialPageRoute(builder: (_) => const DisputeFormPage()));
            _list.currentState?.reload();
          },
          child: const Icon(Icons.add),
        ),
        body: LoadList(
          key: _list,
          loader: ApiService.myDisputes,
          emptyText: 'Aucun litige',
          tile: (d) => Card(
            child: ListTile(
              leading: const Icon(Icons.gavel),
              title: Text('${disputeTypes['${d['type']}'] ?? val(d['type'])} · ${statusFr(d['status'])}'),
              subtitle: Text('${val(d['description'])}'
                  '${d['resolution'] != null ? '\nRésolution : ${d['resolution']}' : ''}'),
              isThreeLine: true,
            ),
          ),
        ),
      );
}

/// Ouverture d'un litige, éventuellement lié à une réservation ou un paiement.
class DisputeFormPage extends StatefulWidget {
  final String? bookingId;
  final String? paymentId;
  const DisputeFormPage({super.key, this.bookingId, this.paymentId});
  @override
  State<DisputeFormPage> createState() => _DisputeFormPageState();
}

class _DisputeFormPageState extends State<DisputeFormPage> {
  late String _type = widget.paymentId != null ? 'PAYMENT' : 'BOOKING';
  final _description = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _description.text.trim();
    if (text.isEmpty || text.length > 1000) {
      showError(context, 'Décrivez le problème (1000 caractères maximum).');
      return;
    }
    setState(() => _busy = true);
    try {
      await ApiService.createDispute(clean({
        'type': _type,
        'bookingId': widget.bookingId,
        'paymentId': widget.paymentId,
        'description': text,
      }));
      if (!mounted) return;
      showInfo(context, 'Litige ouvert');
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Ouvrir un litige')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          if (widget.bookingId != null)
            const Text('Ce litige sera lié à la réservation sélectionnée.'),
          dropdown<String>(
              label: 'Type de litige',
              value: _type,
              items: disputeTypes,
              onChanged: (v) {
                if (v != null) setState(() => _type = v);
              }),
          field(_description, 'Décrivez le problème', lines: 5),
          FilledButton(
              onPressed: _busy ? null : _send,
              child: Text(_busy ? 'Envoi...' : 'Envoyer')),
        ]),
      );
}
