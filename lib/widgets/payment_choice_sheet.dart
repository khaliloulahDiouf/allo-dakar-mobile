import 'package:flutter/material.dart';
import 'ui.dart';

/// Fenêtre « Réserver N places » : le passager choisit comment il paiera parmi les
/// moyens proposés ([options], codes de l'API) puis confirme. Renvoie le code choisi
/// (`Navigator.pop`) ou rien s'il ferme la fenêtre. Les moyens que le conducteur accepte
/// mais que le serveur ne peut pas encore traiter ([unavailable]) sont affichés grisés.
class PaymentChoiceSheet extends StatefulWidget {
  final List<String> options;
  final List<String> unavailable;
  final int seats;

  /// Prix du trajet pour [seats] places (sans les frais de réservation).
  final num total;

  /// Frais de réservation : payés en ligne dans tous les cas ; avec les espèces,
  /// ce sont les seuls frais réglés dans l'appli.
  final num fee;
  const PaymentChoiceSheet(
      {super.key,
      required this.options,
      this.unavailable = const [],
      required this.seats,
      required this.total,
      this.fee = 0});
  @override
  State<PaymentChoiceSheet> createState() => _PaymentChoiceSheetState();
}

class _PaymentChoiceSheetState extends State<PaymentChoiceSheet> {
  // Un seul moyen possible : il est déjà choisi.
  late String? _selected = widget.options.length == 1 ? widget.options.first : null;

  @override
  Widget build(BuildContext context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Réserver ${widget.seats} place${widget.seats > 1 ? 's' : ''}',
                    style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 4),
                Text(
                    widget.fee > 0
                        ? 'Trajet : ${money(widget.total)} · Frais de réservation : ${money(widget.fee)}'
                        : 'Total : ${money(widget.total)}',
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w700, color: brandColor)),
                const SizedBox(height: 12),
                const Text('Comment voulez-vous payer ?'),
                for (final m in widget.options)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(_selected == m
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked),
                    title: Text(driverPaymentChoices[m] ?? m),
                    subtitle: Text(m == 'CASH'
                        ? (widget.fee > 0
                            ? 'Frais ${money(widget.fee)} dans l’appli, ${money(widget.total)} au conducteur en espèces'
                            : 'Vous payez le conducteur en main propre')
                        : 'Paiement dans l’appli : ${money(widget.total + widget.fee)}'),
                    onTap: () => setState(() => _selected = m),
                  ),
                for (final m in widget.unavailable)
                  ListTile(
                    enabled: false,
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.radio_button_unchecked),
                    title: Text(driverPaymentChoices[m] ?? m),
                    subtitle: const Text('Pas encore disponible'),
                  ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed:
                        _selected == null ? null : () => Navigator.pop(context, _selected),
                    child: Text(_selected == 'CASH' && widget.fee <= 0
                        ? 'Confirmer la réservation'
                        : 'Confirmer et payer'),
                  ),
                ),
              ]),
        ),
      );
}
