import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../widgets/ui.dart';

/// Texte d'un champ de trajet, ou chaîne vide s'il est absent.
String _tripText(Map<String, dynamic> trip, String key) =>
    trip[key] == null ? '' : '${trip[key]}';

/// Prix affiché sans décimales inutiles (FCFA).
String _priceText(Map<String, dynamic> trip) {
  final price = num.tryParse(_tripText(trip, 'pricePerSeat'));
  if (price == null) return '';
  return price == price.roundToDouble() ? '${price.toInt()}' : '$price';
}

TimeOfDay? _tripTime(Map<String, dynamic> trip) {
  final hhmm = fmtTime(trip['departureTime']).split(':');
  if (hhmm.length != 2) return null;
  final h = int.tryParse(hhmm[0]);
  final m = int.tryParse(hhmm[1]);
  return h == null || m == null ? null : TimeOfDay(hour: h, minute: m);
}

String? _tripVehicleId(Map<String, dynamic> trip) {
  final id = trip['vehicleId'] ?? (trip['vehicle'] is Map ? (trip['vehicle'] as Map)['id'] : null);
  return id == null ? null : '$id';
}

class CreateTripPage extends StatefulWidget {
  /// Trajet existant servant de modèle (« Republier ») : tout est pré-rempli
  /// sauf la date du départ.
  final Map<String, dynamic>? template;
  const CreateTripPage({super.key, this.template});
  @override
  State<CreateTripPage> createState() => _CreateTripPageState();
}

class _CreateTripPageState extends State<CreateTripPage> {
  final _from = TextEditingController();
  final _fromAddress = TextEditingController();
  final _to = TextEditingController();
  final _toAddress = TextEditingController();
  final _price = TextEditingController();
  final _seats = TextEditingController(text: '1');
  final _meeting = TextEditingController();
  final _description = TextEditingController();
  final _rules = TextEditingController();
  late final Future<List<dynamic>> _vehicles;
  String? _vehicle;
  DateTime? _date;
  TimeOfDay? _time;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final t = widget.template;
    if (t != null) {
      _from.text = _tripText(t, 'departureCity');
      _fromAddress.text = _tripText(t, 'departureAddress');
      _to.text = _tripText(t, 'destinationCity');
      _toAddress.text = _tripText(t, 'destinationAddress');
      _price.text = _priceText(t);
      final seats = _tripText(t, 'totalSeats');
      if (seats.isNotEmpty) _seats.text = seats;
      _meeting.text = _tripText(t, 'meetingPoint');
      _description.text = _tripText(t, 'description');
      _rules.text = _tripText(t, 'rules');
      _time = _tripTime(t);
    }
    _vehicles = ApiService.vehicles().then((list) {
      final ids = [for (final v in list) '${(v as Map)['id']}'];
      final previous = t == null ? null : _tripVehicleId(t);
      // Le véhicule du modèle s'il existe encore, sinon l'unique véhicule.
      final pick = ids.contains(previous) ? previous : (ids.length == 1 ? ids.first : null);
      if (pick != null && mounted) setState(() => _vehicle = pick);
      return list;
    });
  }

  @override
  void dispose() {
    for (final c in [_from, _fromAddress, _to, _toAddress, _price, _seats, _meeting, _description, _rules]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    final price = num.tryParse(_price.text.trim());
    final seats = int.tryParse(_seats.text.trim());
    if (_vehicle == null ||
        _date == null ||
        _time == null ||
        price == null ||
        seats == null ||
        _from.text.trim().isEmpty ||
        _to.text.trim().isEmpty) {
      showError(context,
          'Renseignez le véhicule, les villes, la date, l’heure, le prix et le nombre de places.');
      return;
    }
    setState(() => _busy = true);
    try {
      final t = await ApiService.createTrip(clean({
        'vehicleId': _vehicle,
        'departureCity': _from.text.trim(),
        'departureAddress': _fromAddress.text.trim(),
        'destinationCity': _to.text.trim(),
        'destinationAddress': _toAddress.text.trim(),
        'departureDate': isoDate(_date!),
        'departureTime': isoTime(_time!),
        'pricePerSeat': price,
        'totalSeats': seats,
        'meetingPoint': _meeting.text.trim(),
        'description': _description.text.trim(),
        'rules': _rules.text.trim(),
      }));
      if (!mounted) return;
      showInfo(context, 'Brouillon créé (${val(t['id'])}). Publiez-le depuis « Trajets ».');
      Navigator.pop(context);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
            title: Text(widget.template == null ? 'Créer un trajet' : 'Republier un trajet')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          FutureBuilder<List<dynamic>>(
            future: _vehicles,
            builder: (context, s) {
              if (s.connectionState != ConnectionState.done) {
                return const Text('Chargement des véhicules...');
              }
              if (s.hasError) return Text(errText(s.error!));
              final items = <String, String>{
                for (final v in s.data!)
                  '${(v as Map)['id']}':
                      '${v['brand']} ${v['model']} (${val(v['registrationNumber'])})',
              };
              if (items.isEmpty) {
                return const Text('Aucun véhicule. Ajoutez-en un depuis l’onglet Profil.');
              }
              return dropdown<String>(
                  label: 'Véhicule',
                  value: _vehicle,
                  items: items,
                  onChanged: (v) => setState(() => _vehicle = v));
            },
          ),
          CityField(controller: _from, label: 'Ville de départ', icon: Icons.trip_origin),
          field(_fromAddress, 'Adresse de départ (facultatif)'),
          CityField(controller: _to, label: 'Ville d’arrivée', icon: Icons.place),
          field(_toAddress, 'Adresse d’arrivée (facultatif)'),
          ListTile(
            title: Text(_date == null ? 'Date du départ' : fmtDate(_date!)),
            trailing: const Icon(Icons.calendar_today),
            onTap: () async {
              final d = await showDatePicker(
                context: context,
                initialDate: DateTime.now().add(const Duration(days: 1)),
                firstDate: DateTime.now(),
                lastDate: DateTime.now().add(const Duration(days: 365)),
              );
              if (d != null) setState(() => _date = d);
            },
          ),
          ListTile(
            title: Text(_time == null ? 'Heure du départ' : isoTime(_time!)),
            trailing: const Icon(Icons.access_time),
            onTap: () async {
              final t = await showTimePicker(
                  context: context,
                  initialTime: _time ?? const TimeOfDay(hour: 8, minute: 0));
              if (t != null) setState(() => _time = t);
            },
          ),
          field(_price, 'Prix par place en FCFA', keyboardType: TextInputType.number),
          field(_seats, 'Nombre de places', keyboardType: TextInputType.number),
          field(_meeting, 'Point de rencontre'),
          field(_description, 'Description', lines: 2),
          field(_rules, 'Consignes', lines: 2),
          FilledButton(
              onPressed: _busy ? null : _submit,
              child: Text(_busy ? 'Création...' : 'Créer le brouillon')),
        ]),
      );
}

// ---------------------------------------------------------------------------
class EditTripPage extends StatefulWidget {
  final Map<String, dynamic> trip;
  const EditTripPage({super.key, required this.trip});
  @override
  State<EditTripPage> createState() => _EditTripPageState();
}

class _EditTripPageState extends State<EditTripPage> {
  late final TextEditingController _fromAddress;
  late final TextEditingController _toAddress;
  late final TextEditingController _price;
  late final TextEditingController _meeting;
  late final TextEditingController _description;
  late final TextEditingController _rules;
  DateTime? _date;
  TimeOfDay? _time;
  bool _busy = false;

  String _text(String key) => _tripText(widget.trip, key);

  @override
  void initState() {
    super.initState();
    _fromAddress = TextEditingController(text: _text('departureAddress'));
    _toAddress = TextEditingController(text: _text('destinationAddress'));
    _price = TextEditingController(text: _priceText(widget.trip));
    _meeting = TextEditingController(text: _text('meetingPoint'));
    _description = TextEditingController(text: _text('description'));
    _rules = TextEditingController(text: _text('rules'));
    _date = DateTime.tryParse(_text('departureDate'));
    _time = _tripTime(widget.trip);
  }

  @override
  void dispose() {
    for (final c in [_fromAddress, _toAddress, _price, _meeting, _description, _rules]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final price = num.tryParse(_price.text.trim());
    if (price == null || _date == null || _time == null) {
      showError(context, 'Renseignez la date, l’heure et un prix valide.');
      return;
    }
    setState(() => _busy = true);
    try {
      await ApiService.updateTrip(
          '${widget.trip['id']}',
          clean({
            'departureAddress': _fromAddress.text.trim(),
            'destinationAddress': _toAddress.text.trim(),
            'departureDate': isoDate(_date!),
            'departureTime': isoTime(_time!),
            'pricePerSeat': price,
            'meetingPoint': _meeting.text.trim(),
            'description': _description.text.trim(),
            'rules': _rules.text.trim(),
          }));
      if (!mounted) return;
      showInfo(context, 'Trajet modifié');
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.trip;
    return Scaffold(
      appBar: AppBar(title: const Text('Modifier le trajet')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Text('${val(t['departureCity'])} → ${val(t['destinationCity'])}',
            style: Theme.of(context).textTheme.titleMedium),
        const Text('Les villes ne peuvent pas être modifiées.'),
        const SizedBox(height: 8),
        field(_fromAddress, 'Adresse de départ'),
        field(_toAddress, 'Adresse d’arrivée'),
        ListTile(
          title: Text(_date == null ? 'Date du départ' : fmtDate(_date!)),
          trailing: const Icon(Icons.calendar_today),
          onTap: () async {
            final now = DateTime.now();
            final current = _date ?? now;
            final d = await showDatePicker(
              context: context,
              initialDate: current,
              firstDate: current.isBefore(now) ? current : now,
              lastDate: now.add(const Duration(days: 365)),
            );
            if (d != null) setState(() => _date = d);
          },
        ),
        ListTile(
          title: Text(_time == null ? 'Heure du départ' : isoTime(_time!)),
          trailing: const Icon(Icons.access_time),
          onTap: () async {
            final tm = await showTimePicker(
                context: context,
                initialTime: _time ?? const TimeOfDay(hour: 8, minute: 0));
            if (tm != null) setState(() => _time = tm);
          },
        ),
        field(_price, 'Prix par place en FCFA', keyboardType: TextInputType.number),
        field(_meeting, 'Point de rencontre'),
        field(_description, 'Description', lines: 2),
        field(_rules, 'Consignes', lines: 2),
        FilledButton(
            onPressed: _busy ? null : _save,
            child: Text(_busy ? 'Enregistrement...' : 'Enregistrer')),
      ]),
    );
  }
}
