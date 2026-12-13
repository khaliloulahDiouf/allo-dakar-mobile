import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../widgets/ui.dart';

/// Création d'un avis (tripId + bookingId) ou modification (review != null).
class ReviewPage extends StatefulWidget {
  final String? tripId;
  final String? bookingId;
  final Map<String, dynamic>? review;
  const ReviewPage({super.key, this.tripId, this.bookingId, this.review});
  @override
  State<ReviewPage> createState() => _ReviewPageState();
}

class _ReviewPageState extends State<ReviewPage> {
  late int _rating = int.tryParse('${widget.review?['rating']}') ?? 5;
  late final TextEditingController _comment = TextEditingController(
      text: widget.review?['comment'] == null ? '' : '${widget.review!['comment']}');
  bool _busy = false;

  bool get _editing => widget.review != null;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final comment = _comment.text.trim();
    if (comment.length > 1000) {
      showError(context, 'Le commentaire ne doit pas dépasser 1000 caractères.');
      return;
    }
    setState(() => _busy = true);
    try {
      if (_editing) {
        await ApiService.updateReview(
            '${widget.review!['id']}', clean({'rating': _rating, 'comment': comment}));
      } else {
        final trip = await ApiService.trip(widget.tripId!);
        final target = await ApiService.driverUserId('${trip['driverId']}');
        await ApiService.createReview(clean({
          'tripId': widget.tripId,
          'bookingId': widget.bookingId,
          'targetUserId': target,
          'rating': _rating,
          'comment': comment,
        }));
      }
      if (!mounted) return;
      showInfo(context, _editing ? 'Avis modifié' : 'Merci pour votre avis');
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(_editing ? 'Modifier mon avis' : 'Laisser un avis')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          const Text('Votre note'),
          starPicker(_rating, (v) => setState(() => _rating = v)),
          field(_comment, 'Commentaire (facultatif)', lines: 4),
          FilledButton(
              onPressed: _busy ? null : _save,
              child: Text(_busy ? 'Envoi...' : 'Envoyer')),
        ]),
      );
}
