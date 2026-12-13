import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../widgets/ui.dart';

const _mois = [
  'janv.', 'févr.', 'mars', 'avr.', 'mai', 'juin',
  'juil.', 'août', 'sept.', 'oct.', 'nov.', 'déc.'
];

/// "2026-11-29T12:05:03Z" -> "Aujourd'hui 12:05", "Hier 09:10", "28 nov. 18:30".
String _when(dynamic iso) {
  final d = DateTime.tryParse('$iso')?.toLocal();
  if (d == null) return '';
  final now = DateTime.now();
  final hm =
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  final diff = DateTime(now.year, now.month, now.day)
      .difference(DateTime(d.year, d.month, d.day))
      .inDays;
  if (diff == 0) return 'Aujourd’hui $hm';
  if (diff == 1) return 'Hier $hm';
  final year = d.year != now.year ? ' ${d.year}' : '';
  return '${d.day} ${_mois[d.month - 1]}$year $hm';
}

/// Icône et couleur selon le type de notification.
(IconData, Color) _style(String type) {
  const green = Color(0xFF1B6B3A);
  const red = Color(0xFF9B1C1C);
  switch (type) {
    case 'BOOKING_CREATED':
      return (Icons.event_seat, const Color(0xFF2B8CE6));
    case 'BOOKING_CONFIRMED':
      return (Icons.check_circle, green);
    case 'BOOKING_CANCELLED':
      return (Icons.cancel, red);
    case 'PAYMENT_SUCCESS':
      return (Icons.payments, green);
    case 'PAYMENT_FAILED':
      return (Icons.error, red);
    case 'DRIVER_VERIFIED':
      return (Icons.verified, green);
    case 'DRIVER_VERIFICATION_REJECTED':
      return (Icons.gpp_bad, red);
    case 'REVIEW_RECEIVED':
      return (Icons.star, const Color(0xFFB7791F));
    case 'REPORT_HANDLED':
      return (Icons.flag, brandColor);
    default:
      return (Icons.notifications, const Color(0xFF45514F));
  }
}

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key});
  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  final _list = GlobalKey<LoadListState>();
  List<dynamic> _items = [];

  int get _unread =>
      _items.where((n) => (n as Map)['status'] != 'READ').length;

  /// Charge les notifications et garde la liste pour « tout marquer comme lu ».
  Future<List<dynamic>> _load() async {
    final data = await ApiService.notifications();
    _items = data;
    if (mounted) setState(() {});
    return data;
  }

  Future<void> _markRead(String id) async {
    try {
      await ApiService.markRead(id);
    } catch (e) {
      if (mounted) showError(context, e);
    }
    if (mounted) _list.currentState?.reload();
  }

  Future<void> _markAll() async {
    final ids = [
      for (final n in _items)
        if ((n as Map)['status'] != 'READ') '${n['id']}',
    ];
    try {
      await Future.wait([for (final id in ids) ApiService.markRead(id)]);
    } catch (e) {
      if (mounted) showError(context, e);
    }
    if (mounted) _list.currentState?.reload();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: Text(_unread > 0 ? 'Notifications ($_unread)' : 'Notifications'),
          actions: [
            IconButton(
              tooltip: 'Tout marquer comme lu',
              icon: const Icon(Icons.done_all),
              onPressed: _unread == 0 ? null : _markAll,
            ),
          ],
        ),
        body: LoadList(
          key: _list,
          loader: _load,
          emptyText: 'Aucune notification',
          emptyIcon: Icons.notifications_none,
          tile: (n) {
            final unread = n['status'] != 'READ';
            final (icon, color) = _style('${n['type']}');
            return Card(
              elevation: 0,
              margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              shape: cardShape,
              child: ListTile(
                leading: CircleAvatar(
                  radius: 20,
                  backgroundColor: color.withAlpha(32),
                  child: Icon(icon, color: color, size: 20),
                ),
                title: Text(val(n['title']),
                    style: TextStyle(
                        fontWeight: unread ? FontWeight.w800 : FontWeight.w500)),
                subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(val(n['message'])),
                      const SizedBox(height: 4),
                      Text(_when(n['createdAt']),
                          style: const TextStyle(
                              fontSize: 12, color: Colors.black45)),
                    ]),
                trailing: unread
                    ? const Icon(Icons.circle, size: 10, color: brandColor)
                    : null,
                onTap: unread ? () => _markRead('${n['id']}') : null,
              ),
            );
          },
        ),
      );
}