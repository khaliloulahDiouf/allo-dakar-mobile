import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../services/api_service.dart';

// ---------- Palette (drapeau du Sénégal) ----------
/// Vert du drapeau : couleur principale.
const brandColor = Color(0xFF00853F);
/// Or / jaune du drapeau.
const sunColor = Color(0xFFE0A100);
/// Rouge du drapeau.
const redColor = Color(0xFFD62828);
/// Fond sable des écrans.
const sandColor = Color(0xFFFAF7F0);
/// Bordure des cartes et séparateurs.
const sandBorder = Color(0xFFE8E2D4);

// ---------- Messages ----------
String errText(Object e) =>
    e is ApiException ? e.message : '$e'.replaceFirst('Exception: ', '');

void showError(BuildContext context, Object e) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(errText(e)),
      duration: const Duration(seconds: 10),
      showCloseIcon: true,
      backgroundColor: Colors.red.shade700,
    ));
}

void showInfo(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(message),
      duration: const Duration(seconds: 5),
      showCloseIcon: true,
    ));
}

Future<bool> confirm(BuildContext context, String message) async =>
    (await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        content: Text(message),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Non')),
          FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Oui')),
        ],
      ),
    )) ??
    false;

// ---------- Formatage ----------
String val(dynamic x) => x == null ? '—' : '$x';

String money(dynamic x) {
  if (x == null) return '—';
  final n = x is num ? x : num.tryParse('$x');
  if (n == null) return '$x FCFA';
  final v = n == n.roundToDouble() ? n.toInt().toString() : n.toString();
  return '${_group(v)}\u00A0FCFA';
}

/// 1250000 -> "1 250 000" (espaces insécables), décimales avec virgule.
String _group(String number) {
  final neg = number.startsWith('-');
  final parts = (neg ? number.substring(1) : number).split('.');
  final intPart = parts[0];
  final b = StringBuffer();
  for (var i = 0; i < intPart.length; i++) {
    if (i > 0 && (intPart.length - i) % 3 == 0) b.write('\u00A0');
    b.write(intPart[i]);
  }
  return '${neg ? '-' : ''}$b${parts.length > 1 ? ',${parts[1]}' : ''}';
}

/// L'API renvoie une heure "08:00:00" (ou un objet {hour, minute}).
String fmtTime(dynamic t) {
  if (t == null) return '—';
  if (t is Map) {
    final h = '${t['hour'] ?? 0}'.padLeft(2, '0');
    final m = '${t['minute'] ?? 0}'.padLeft(2, '0');
    return '$h:$m';
  }
  final s = '$t';
  return s.length >= 5 ? s.substring(0, 5) : s;
}

const _days = ['lun.', 'mar.', 'mer.', 'jeu.', 'ven.', 'sam.', 'dim.'];
const _months = [
  'janv.', 'févr.', 'mars', 'avr.', 'mai', 'juin',
  'juil.', 'août', 'sept.', 'oct.', 'nov.', 'déc.'
];

/// "2026-11-30" -> "lun. 30 nov. 2026" (renvoie le texte tel quel si illisible).
String fmtIsoDate(dynamic iso) {
  final d = DateTime.tryParse('$iso');
  if (d == null) return val(iso);
  return '${_days[d.weekday - 1]} ${d.day} ${_months[d.month - 1]} ${d.year}';
}

const _daysLong = ['Lundi', 'Mardi', 'Mercredi', 'Jeudi', 'Vendredi', 'Samedi', 'Dimanche'];
const _monthsLong = [
  'janvier', 'février', 'mars', 'avril', 'mai', 'juin',
  'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre'
];

/// "2026-12-18" -> "Vendredi 18 décembre" (titre de groupe dans la liste des résultats).
String fmtDayHeader(dynamic iso) {
  final d = DateTime.tryParse('$iso');
  if (d == null) return val(iso);
  return '${_daysLong[d.weekday - 1]} ${d.day} ${_monthsLong[d.month - 1]}';
}

String fmtDate(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

String isoDate(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

String isoTime(TimeOfDay t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

const _statusFr = {
  'DRAFT': 'Brouillon',
  'PUBLISHED': 'Publié',
  'FULL': 'Complet',
  'IN_PROGRESS': 'En cours',
  'COMPLETED': 'Terminé',
  'CANCELLED': 'Annulé',
  'EXPIRED': 'Expiré',
  'PENDING': 'En attente',
  'CONFIRMED': 'Confirmée',
  'REJECTED': 'Refusée',
  'PROCESSING': 'En traitement',
  'SUCCESS': 'Réussi',
  'FAILED': 'Échoué',
  'REFUNDED': 'Remboursé',
  'SUBMITTED': 'Envoyé',
  'UNDER_REVIEW': 'En cours d’examen',
  'APPROVED': 'Approuvé',
  'REQUIRES_MORE_INFORMATION': 'Informations complémentaires requises',
  'VERIFIED': 'Vérifié',
  'SENT': 'Envoyée',
  'READ': 'Lue',
  'OPEN': 'Ouvert',
  'RESOLVED': 'Résolu',
  'CLOSED': 'Clôturé',
  'ACTIVE': 'Actif',
  'INACTIVE': 'Inactif',
  'MAINTENANCE': 'En maintenance',
};
String statusFr(dynamic s) => _statusFr['$s'] ?? val(s);

/// E-mail réel d'un compte, ou null s'il manque ou s'il est factice (le serveur en fabrique un
/// quand le compte n'a pas d'e-mail, ou après la suppression du compte).
String? realEmail(dynamic email) {
  final s = '${email ?? ''}'.trim();
  if (s.isEmpty || s == 'null') return null;
  final l = s.toLowerCase();
  if (l.endsWith('@unresolved.allodakar.sn') || l.endsWith('@anonyme.invalid')) return null;
  return s;
}

// ---------- Réservations : paiement en ligne ou en espèces ----------
num? _asNum(dynamic x) => x is num ? x : num.tryParse('$x');

/// Vrai si le passager règle le trajet en espèces au conducteur : seuls les frais de
/// réservation passent par l'application.
bool isCashBooking(Map b) => '${b['paymentMethod']}' == 'CASH';

/// Prix du trajet pour les places réservées, sans les frais de réservation.
num tripAmount(Map b) {
  final unit = _asNum(b['unitPrice']);
  final seats = _asNum(b['numberOfSeats']);
  if (unit != null && seats != null) return unit * seats;
  return (_asNum(b['totalAmount']) ?? 0) - (_asNum(b['reservationFee']) ?? 0);
}

/// Phrase qui dit qui doit payer quoi pour cette réservation, ou null s'il n'y a rien à dire
/// (réservation annulée, refusée ou expirée ; passager qui a payé en ligne).
String? bookingPaymentText(Map b, {required bool forDriver}) {
  if (!const {'PENDING', 'CONFIRMED', 'COMPLETED'}.contains('${b['status']}')) return null;
  final method = '${b['paymentMethod']}';
  final paid = '${b['paymentStatus']}' == 'SUCCESS';
  if (method == 'CASH') {
    final due = money(tripAmount(b));
    final fee = _asNum(b['reservationFee']) ?? 0;
    if (fee > 0 && !paid) {
      return forDriver
          ? 'Espèces · en attente du paiement des frais par le passager'
          : 'Espèces : payez les frais de réservation (${money(fee)}) pour confirmer. '
              'Vous remettrez $due au conducteur.';
    }
    return forDriver
        ? 'À encaisser en espèces : $due${fee > 0 ? ' (frais déjà payés en ligne)' : ''}'
        : '${fee > 0 ? 'Frais payés en ligne : ${money(fee)}. ' : ''}'
            'À remettre au conducteur en espèces : $due';
  }
  if (!forDriver) return null; // le passager voit déjà « Paiement : Réussi »
  if (method == 'null' || method.isEmpty) return 'Paiement : ${statusFr(b['paymentStatus'])}';
  final name = driverPaymentChoices[method] ?? method;
  return paid
      ? 'Payé en ligne ($name) : rien à encaisser'
      : 'Paiement en ligne ($name) : ${statusFr(b['paymentStatus'])}';
}

/// Retire les chaînes vides d'un corps de requête.
Map<String, dynamic> clean(Map<String, dynamic> m) => {
      for (final e in m.entries)
        if (e.value != null && '${e.value}'.trim().isNotEmpty) e.key: e.value,
    };

// ---------- Moyens de paiement du trajet ----------
/// Moyens que le conducteur peut accepter pour un trajet (valeurs de l'API).
const driverPaymentChoices = {
  'CASH': 'Espèces',
  'WAVE': 'Wave',
  'ORANGE_MONEY': 'Orange Money',
};

/// « Espèces, Wave » à partir de la liste renvoyée par l'API ; null si rien n'est précisé.
String? acceptedMethodsText(dynamic methods) {
  if (methods is! List || methods.isEmpty) return null;
  return [for (final m in methods) driverPaymentChoices['$m'] ?? '$m'].join(', ');
}

/// Pastilles (en texte, sans icône à deviner) des moyens de paiement acceptés.
class PaymentPills extends StatelessWidget {
  final dynamic methods;
  const PaymentPills(this.methods, {super.key});
  @override
  Widget build(BuildContext context) {
    final m = methods;
    if (m is! List || m.isEmpty) return const SizedBox.shrink();
    return Wrap(spacing: 6, runSpacing: 4, children: [
      for (final x in m)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
              color: Colors.grey.shade200, borderRadius: BorderRadius.circular(10)),
          child: Text(driverPaymentChoices['$x'] ?? '$x',
              style: const TextStyle(fontSize: 12)),
        ),
    ]);
  }
}

/// Phrase qui explique au passager comment il paiera, selon ce que le conducteur accepte.
String paymentHint(List methods) {
  final cash = methods.contains('CASH');
  final online = methods.contains('WAVE') || methods.contains('ORANGE_MONEY');
  if (cash && online) {
    return 'Après la réservation, vous choisissez : tout payer dans l’appli, ou seulement les frais dans l’appli et le trajet en espèces.';
  }
  if (cash) {
    return 'Vous payez les frais de réservation dans l’appli, puis le trajet en espèces au conducteur.';
  }
  return 'Vous payez dans l’appli (Wave ou Orange Money) juste après la réservation.';
}

/// Moyen de paiement unique choisi par le conducteur (comme sur le site) : à partir de la
/// liste de l'API, espèces d'abord, sinon Wave, sinon Orange Money. Vide si rien n'est précisé.
Set<String> singlePaymentChoice(dynamic accepted) {
  if (accepted is! List) return {};
  for (final k in driverPaymentChoices.keys) {
    if (accepted.any((m) => '$m' == k)) return {k};
  }
  return {};
}

/// Le conducteur choisit UN moyen : espèces, Wave ou Orange Money. Avec Wave ou Orange Money,
/// le passager choisit entre les deux ; avec espèces, il ne paie en ligne que les frais.
class PaymentMethodsPicker extends StatelessWidget {
  final Set<String> selected;
  final ValueChanged<Set<String>> onChanged;
  const PaymentMethodsPicker({super.key, required this.selected, required this.onChanged});

  static const _help = {
    'CASH': 'Le passager vous règle le trajet en main propre ; il ne paie en ligne que les frais de réservation.',
    'WAVE': 'Le passager paie tout dans l’appli, avec Wave ou Orange Money.',
    'ORANGE_MONEY': 'Le passager paie tout dans l’appli, avec Wave ou Orange Money.',
  };

  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Padding(
          padding: EdgeInsets.only(top: 12, bottom: 2),
          child: Text('Moyen de paiement',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        ),
        const Text('Choisissez comment les passagers vous paieront.'),
        for (final e in driverPaymentChoices.entries)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(selected.contains(e.key)
                ? Icons.radio_button_checked
                : Icons.radio_button_unchecked),
            title: Text(e.value),
            subtitle: Text(_help[e.key] ?? ''),
            onTap: () => onChanged({e.key}),
          ),
      ]);
}

// ---------- Style ----------
const cardShape = RoundedRectangleBorder(
  borderRadius: BorderRadius.all(Radius.circular(16)),
  side: BorderSide(color: sandBorder),
);

/// Pastille colorée pour un statut (vert = ok, orange = en cours, rouge = problème).
Widget statusChip(dynamic status, {String prefix = ''}) {
  final s = '$status';
  final Color bg;
  final Color fg;
  if (const {
    'PUBLISHED', 'CONFIRMED', 'SUCCESS', 'COMPLETED', 'VERIFIED',
    'APPROVED', 'ACTIVE', 'RESOLVED', 'READ'
  }.contains(s)) {
    bg = const Color(0xFFDDF3E4);
    fg = const Color(0xFF1B6B3A);
  } else if (const {
    'PENDING', 'PROCESSING', 'DRAFT', 'UNDER_REVIEW', 'SUBMITTED',
    'IN_PROGRESS', 'OPEN', 'REQUIRES_MORE_INFORMATION', 'MAINTENANCE'
  }.contains(s)) {
    bg = const Color(0xFFFFF0D1);
    fg = const Color(0xFF8A5A00);
  } else if (const {
    'CANCELLED', 'FAILED', 'REJECTED', 'EXPIRED', 'REFUNDED', 'CLOSED',
    'INACTIVE'
  }.contains(s)) {
    bg = const Color(0xFFFBE0DF);
    fg = const Color(0xFF9B1C1C);
  } else {
    bg = const Color(0xFFE8ECEB);
    fg = const Color(0xFF45514F);
  }
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
        color: bg, borderRadius: const BorderRadius.all(Radius.circular(20))),
    child: Text('$prefix${statusFr(status)}',
        style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w600)),
  );
}

/// Ligne « icône + libellé + valeur » ; masquée si la valeur est absente.
Widget infoRow(IconData icon, String label, dynamic value) {
  if (value == null || '$value'.trim().isEmpty) return const SizedBox.shrink();
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Icon(icon, size: 20, color: brandColor),
      const SizedBox(width: 10),
      Expanded(
        child: Text.rich(TextSpan(children: [
          TextSpan(text: '$label : ', style: const TextStyle(color: Colors.black54)),
          TextSpan(text: '$value'),
        ])),
      ),
    ]),
  );
}

Widget emptyState(IconData icon, String text) => Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 56, color: Colors.black26),
          const SizedBox(height: 12),
          Text(text,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.black54)),
        ]),
      ),
    );

// ---------- Champs ----------
Widget field(TextEditingController controller, String label,
        {TextInputType? keyboardType, int lines = 1, IconData? icon}) =>
    Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: TextField(
        controller: controller,
        keyboardType: keyboardType,
        maxLines: lines,
        decoration: InputDecoration(
          labelText: label,
          filled: true,
          fillColor: Colors.white,
          prefixIcon: icon == null ? null : Icon(icon),
          border: const OutlineInputBorder(
              borderRadius: BorderRadius.all(Radius.circular(12))),
        ),
      ),
    );

Widget dropdown<T>({
  required String label,
  required T? value,
  required Map<T, String> items,
  required ValueChanged<T?> onChanged,
}) =>
    Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          filled: true,
          fillColor: Colors.white,
          border: const OutlineInputBorder(
              borderRadius: BorderRadius.all(Radius.circular(12))),
        ),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<T>(
            value: value,
            isExpanded: true,
            isDense: true,
            items: [
              for (final e in items.entries)
                DropdownMenuItem<T>(value: e.key, child: Text(e.value)),
            ],
            onChanged: onChanged,
          ),
        ),
      ),
    );

// ---------- Trajets ----------
Widget tripListTile(Map<String, dynamic> trip, {VoidCallback? onTap}) => InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Text(
                  '${val(trip['departureCity'])} → ${val(trip['destinationCity'])}',
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            ),
            Text(money(trip['pricePerSeat']),
                style: const TextStyle(
                    fontSize: 16, fontWeight: FontWeight.w700, color: brandColor)),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            const Icon(Icons.event, size: 16, color: Colors.black54),
            const SizedBox(width: 4),
            Text('${fmtIsoDate(trip['departureDate'])}  ·  ${fmtTime(trip['departureTime'])}'),
            const Spacer(),
            const Icon(Icons.event_seat, size: 16, color: Colors.black54),
            const SizedBox(width: 4),
            Text('${val(trip['availableSeats'])} place(s)'),
          ]),
          const SizedBox(height: 8),
          statusChip(trip['status']),
        ]),
      ),
    );

Widget tripTile(Map<String, dynamic> trip, {VoidCallback? onTap}) => Card(
      elevation: 0,
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      shape: cardShape,
      clipBehavior: Clip.antiAlias,
      child: tripListTile(trip, onTap: onTap),
    );

/// Résultat de recherche pour le passager : l'heure à gauche, le trajet au milieu
/// (avec le point de rencontre), le prix et les places à droite, puis les moyens de
/// paiement acceptés par le conducteur.
Widget searchResultTile(Map<String, dynamic> trip, {VoidCallback? onTap}) {
  String? text(String key) {
    final v = trip[key];
    final s = v == null ? '' : '$v'.trim();
    return s.isEmpty ? null : s;
  }

  final from = text('departureAddress') ?? text('meetingPoint');
  final to = text('destinationAddress');
  final methods = trip['acceptedPaymentMethods'];
  final seats = int.tryParse('${trip['availableSeats']}') ?? 0;
  final rating = num.tryParse('${trip['driverRating']}');
  final reviews = int.tryParse('${trip['driverReviewCount']}') ?? 0;
  const grey = TextStyle(fontSize: 13, color: Colors.black54);
  return InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(
          width: 58,
          child: Text(fmtTime(trip['departureTime']),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        ),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(val(trip['departureCity']),
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            if (from != null) Text(from, style: grey),
            const SizedBox(height: 8),
            Text(val(trip['destinationCity']),
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            if (to != null) Text(to, style: grey),
            if (methods is List && methods.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: PaymentPills(methods),
              ),
          ]),
        ),
        const SizedBox(width: 8),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(money(trip['pricePerSeat']),
              style: const TextStyle(
                  fontSize: 16, fontWeight: FontWeight.w800, color: brandColor)),
          const SizedBox(height: 4),
          Text('$seats place${seats > 1 ? 's' : ''}', style: grey),
          if (rating != null && reviews > 0)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.star, size: 14, color: Colors.amber),
                const SizedBox(width: 2),
                Text('${rating.toStringAsFixed(1)} ($reviews)', style: grey),
              ]),
            ),
        ]),
      ]),
    ),
  );
}

/// Liste chargée une seule fois (et à la demande), avec « tirer pour actualiser ».
class LoadList extends StatefulWidget {
  final Future<List<dynamic>> Function() loader;
  final Widget Function(Map<String, dynamic>) tile;
  final String emptyText;
  final IconData emptyIcon;
  const LoadList(
      {super.key,
      required this.loader,
      required this.tile,
      this.emptyText = 'Aucun résultat',
      this.emptyIcon = Icons.inbox_outlined});
  @override
  State<LoadList> createState() => LoadListState();
}

class LoadListState extends State<LoadList> {
  late Future<List<dynamic>> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.loader();
  }

  void reload() => setState(() {
        _future = widget.loader();
      });

  Future<void> _refresh() async {
    reload();
    try {
      await _future;
    } catch (_) {}
  }

  Widget _message(IconData icon, String text) => ListView(children: [
        SizedBox(height: 360, child: emptyState(icon, text)),
      ]);

  @override
  Widget build(BuildContext context) => FutureBuilder<List<dynamic>>(
        future: _future,
        builder: (context, s) {
          if (s.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final Widget body;
          if (s.hasError) {
            body = ListView(children: [
              SizedBox(
                  height: 320,
                  child: emptyState(Icons.error_outline, errText(s.error!))),
              Center(
                  child: OutlinedButton.icon(
                      onPressed: reload,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Réessayer'))),
            ]);
          } else if (s.data!.isEmpty) {
            body = _message(widget.emptyIcon, widget.emptyText);
          } else {
            body = ListView.builder(
              padding: const EdgeInsets.only(bottom: 88),
              itemCount: s.data!.length,
              itemBuilder: (context, i) =>
                  widget.tile(Map<String, dynamic>.from(s.data![i] as Map)),
            );
          }
          return RefreshIndicator(onRefresh: _refresh, child: body);
        },
      );
}

// ---------- Avis ----------
/// Sélecteur de note de 1 à 5 étoiles.
Widget starPicker(int rating, ValueChanged<int> onChanged) => Row(children: [
      for (var i = 1; i <= 5; i++)
        IconButton(
          tooltip: '$i',
          onPressed: () => onChanged(i),
          icon: Icon(i <= rating ? Icons.star : Icons.star_border,
              color: Colors.amber),
        ),
    ]);

String starsText(dynamic rating) {
  final r = (int.tryParse('$rating') ?? 0).clamp(0, 5).toInt();
  return '★' * r + '☆' * (5 - r);
}

// ---------- Recherche tolérante ----------
const _foldMap = {
  'à': 'a', 'â': 'a', 'ä': 'a', 'á': 'a', 'ã': 'a', 'å': 'a', 'ç': 'c',
  'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e', 'í': 'i', 'ì': 'i', 'î': 'i',
  'ï': 'i', 'ñ': 'n', 'ó': 'o', 'ò': 'o', 'ô': 'o', 'ö': 'o', 'õ': 'o',
  'ú': 'u', 'ù': 'u', 'û': 'u', 'ü': 'u', 'ý': 'y', 'ÿ': 'y', 'œ': 'oe',
  'æ': 'ae',
};

/// Minuscules, sans accents, espaces normalisés : « Thiès » et « thies » deviennent « thies ».
String fold(String s) {
  final b = StringBuffer();
  for (final ch in s.toLowerCase().trim().split('')) {
    b.write(_foldMap[ch] ?? ch);
  }
  return b
      .toString()
      .replaceAll(RegExp(r"[-'’]"), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

// ---------- Téléphone sénégalais ----------
/// "77 123 45 67", "+221 77 123 45 67", "00221771234567" -> "+221771234567".
/// Renvoie null si le numéro n'est pas valide (mobile 70/75/76/77/78 ou fixe 3x).
String? normalizeSnPhone(String raw) {
  var d = raw.replaceAll(RegExp(r'[^0-9+]'), '');
  if (d.startsWith('+')) d = d.substring(1);
  if (d.startsWith('00')) d = d.substring(2);
  if (d.startsWith('221') && d.length > 9) d = d.substring(3);
  if (!RegExp(r'^(7[05-8]|3[0-9])[0-9]{7}$').hasMatch(d)) return null;
  return '+221$d';
}

/// "+221771234567" -> "77 123 45 67" (affichage local).
String formatSnPhone(String stored) {
  var d = stored.replaceAll(RegExp(r'[^0-9]'), '');
  if (d.startsWith('221') && d.length > 9) d = d.substring(3);
  if (d.length != 9) return stored;
  return '${d.substring(0, 2)} ${d.substring(2, 5)} ${d.substring(5, 7)} ${d.substring(7)}';
}

// ---------- Villes du Sénégal ----------
const senegalCities = [
  'Dakar', 'Pikine', 'Guédiawaye', 'Rufisque', 'Diamniadio', 'AIBD', 'Thiès',
  'Mbour', 'Saly', 'Somone', 'Joal-Fadiouth', 'Popenguine', 'Tivaouane',
  'Mékhé', 'Saint-Louis', 'Richard-Toll', 'Podor', 'Louga', 'Linguère',
  'Kébémer', 'Dahra', 'Touba', 'Mbacké', 'Diourbel', 'Bambey', 'Kaolack',
  'Kaffrine', 'Koungheul', 'Nioro du Rip', 'Fatick', 'Foundiougne',
  'Tambacounda', 'Bakel', 'Kédougou', 'Matam', 'Kolda', 'Vélingara',
  'Sédhiou', 'Ziguinchor', 'Cap Skirring', 'Bignona', 'Oussouye', 'Ngaparou',
  'Toubab Dialaw',
];

/// Champ ville avec suggestions : l'orthographe choisie est celle de la liste
/// (évite « Thies » / « Thiès » en base), mais la saisie libre reste possible.
class CityField extends StatefulWidget {
  final TextEditingController controller;
  final String label;
  final IconData? icon;
  const CityField(
      {super.key, required this.controller, required this.label, this.icon});
  @override
  State<CityField> createState() => _CityFieldState();
}

class _CityFieldState extends State<CityField> {
  final _focus = FocusNode();

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: LayoutBuilder(
          builder: (context, box) => RawAutocomplete<String>(
            textEditingController: widget.controller,
            focusNode: _focus,
            optionsBuilder: (value) {
              final q = fold(value.text);
              if (q.isEmpty) return const Iterable<String>.empty();
              return senegalCities
                  .where((c) => fold(c).contains(q) && fold(c) != q)
                  .take(6);
            },
            fieldViewBuilder: (context, controller, focusNode, onSubmitted) =>
                ValueListenableBuilder<TextEditingValue>(
              valueListenable: controller,
              builder: (context, value, _) => TextField(
                controller: controller,
                focusNode: focusNode,
                onSubmitted: (_) => onSubmitted(),
                decoration: InputDecoration(
                  labelText: widget.label,
                  filled: true,
                  fillColor: Colors.white,
                  prefixIcon: widget.icon == null ? null : Icon(widget.icon),
                  suffixIcon: value.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Effacer',
                          icon: const Icon(Icons.cancel, color: Colors.black38),
                          onPressed: controller.clear),
                  border: const OutlineInputBorder(
                      borderRadius: BorderRadius.all(Radius.circular(12))),
                ),
              ),
            ),
            optionsViewBuilder: (context, onSelected, options) => Align(
              alignment: Alignment.topLeft,
              child: Material(
                elevation: 4,
                borderRadius: const BorderRadius.all(Radius.circular(12)),
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: 240, maxWidth: box.maxWidth),
                  child: ListView(
                    padding: EdgeInsets.zero,
                    shrinkWrap: true,
                    children: [
                      for (final o in options)
                        ListTile(
                            dense: true,
                            title: Text(o),
                            onTap: () => onSelected(o)),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}

// ---------- Avatar ----------
/// Initiales (deux lettres au plus) d'un nom complet ; « ? » si le nom est vide.
String initialsOf(String? name) {
  final parts = (name ?? '').trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return '?';
  final first = parts.first[0];
  final last = parts.length > 1 ? parts.last[0] : '';
  return (first + last).toUpperCase();
}

/// Photo de profil d'un utilisateur, ou ses initiales quand il n'en a pas (ou en attendant
/// qu'elle se charge). [version] vient de l'API (`photoVersion`, `driverPhotoVersion`…).
class UserAvatar extends StatelessWidget {
  final String? userId;
  final Object? version;
  final String? name;
  final double radius;
  const UserAvatar(
      {super.key, this.userId, this.version, this.name, this.radius = 22});

  Widget _initials() => CircleAvatar(
      radius: radius,
      backgroundColor: brandColor,
      child: Text(initialsOf(name),
          style: TextStyle(
              color: Colors.white,
              fontSize: radius * 0.75,
              fontWeight: FontWeight.w700)));

  @override
  Widget build(BuildContext context) {
    final id = userId;
    final v = version;
    if (id == null || id.isEmpty || id == 'null' || v == null) return _initials();
    return FutureBuilder<Uint8List?>(
      future: ApiService.userPhoto(id, v),
      builder: (context, s) {
        final bytes = s.data;
        if (bytes == null) return _initials();
        return CircleAvatar(
            radius: radius,
            backgroundColor: Colors.black12,
            backgroundImage: MemoryImage(bytes));
      },
    );
  }
}
