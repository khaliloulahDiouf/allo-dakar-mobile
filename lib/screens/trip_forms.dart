import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../widgets/ui.dart';
import 'vehicles_page.dart';

/// Texte d'un champ de trajet, ou chaîne vide s'il est absent.
String _tripText(Map<String, dynamic> trip, String key) =>
    trip[key] == null ? '' : '${trip[key]}';

/// Nombre saisi au clavier : accepte « 2500 », « 2 500 » et « 2500,5 ».
num? _parseNumber(String text) =>
    num.tryParse(text.trim().replaceAll(RegExp(r'\s'), '').replaceAll(',', '.'));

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
  final _description = TextEditingController();
  final _rules = TextEditingController();
  final Set<String> _methods = {};
  late Future<List<dynamic>> _vehicles;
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
      // Ancien trajet sans adresse : on reprend son point de rencontre.
      final dep = _tripText(t, 'departureAddress');
      _fromAddress.text = dep.isNotEmpty ? dep : _tripText(t, 'meetingPoint');
      _to.text = _tripText(t, 'destinationCity');
      _toAddress.text = _tripText(t, 'destinationAddress');
      _price.text = _priceText(t);
      final seats = _tripText(t, 'totalSeats');
      if (seats.isNotEmpty) _seats.text = seats;
      _description.text = _tripText(t, 'description');
      _rules.text = _tripText(t, 'rules');
      _time = _tripTime(t);
      _methods.addAll(singlePaymentChoice(t['acceptedPaymentMethods']));
    }
    _vehicles = _loadVehicles(t == null ? null : _tripVehicleId(t));
  }

  Future<List<dynamic>> _loadVehicles(String? previous) =>
      ApiService.vehicles().then((list) {
        final ids = [for (final v in list) '${(v as Map)['id']}'];
        // Le véhicule choisi ou du modèle s'il existe encore, sinon l'unique véhicule.
        final keep = _vehicle ?? previous;
        final pick = ids.contains(keep) ? keep : (ids.length == 1 ? ids.first : null);
        if (pick != null && mounted) setState(() => _vehicle = pick);
        return list;
      });

  Future<void> _addVehicle() async {
    await Navigator.push(
        context, MaterialPageRoute(builder: (_) => const VehiclePage()));
    if (mounted) setState(() => _vehicles = _loadVehicles(null));
  }

  @override
  void dispose() {
    for (final c in [_from, _fromAddress, _to, _toAddress, _price, _seats, _description, _rules]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    final price = _parseNumber(_price.text);
    final seats = int.tryParse(_seats.text.trim());
    // On dit précisément ce qui manque plutôt qu'un message général.
    final missing = [
      if (_vehicle == null) 'le véhicule',
      if (_from.text.trim().isEmpty) 'la ville de départ',
      if (_fromAddress.text.trim().isEmpty) 'l’adresse de départ',
      if (_to.text.trim().isEmpty) 'la ville d’arrivée',
      if (_toAddress.text.trim().isEmpty) 'l’adresse d’arrivée',
      if (_date == null) 'la date',
      if (_time == null) 'l’heure',
      if (price == null) 'le prix par place',
      if (seats == null || seats < 1) 'le nombre de places',
    ];
    if (missing.isNotEmpty) {
      showError(context, 'Il manque : ${missing.join(', ')}.');
      return;
    }
    if (_methods.isEmpty) {
      showError(context, 'Choisissez au moins un moyen de paiement : espèces, Wave ou Orange Money.');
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
        'description': _description.text.trim(),
        'rules': _rules.text.trim(),
        'acceptedPaymentMethods': [
          for (final k in driverPaymentChoices.keys)
            if (_methods.contains(k)) k
        ],
      }));
      if (!mounted) return;
      // Un seul geste : le trajet est publié tout de suite. Si la publication
      // échoue, il reste en brouillon et on explique pourquoi.
      try {
        await ApiService.publishTrip('${t['id']}');
        if (!mounted) return;
        showInfo(context, 'Trajet publié. Les passagers peuvent le réserver.');
      } catch (e) {
        if (!mounted) return;
        showInfo(context,
            'Trajet enregistré en brouillon mais pas publié : ${errText(e)}');
      }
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
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: OutlinedButton.icon(
                      onPressed: _addVehicle,
                      icon: const Icon(Icons.directions_car),
                      label: const Text('Ajouter mon véhicule')),
                );
              }
              return dropdown<String>(
                  label: 'Véhicule',
                  value: _vehicle,
                  items: items,
                  onChanged: (v) => setState(() => _vehicle = v));
            },
          ),
          CityField(controller: _from, label: 'Ville de départ', icon: Icons.trip_origin),
          field(_fromAddress, 'Adresse de départ (rue, quartier, repère)'),
          CityField(controller: _to, label: 'Ville d’arrivée', icon: Icons.place),
          field(_toAddress, 'Adresse d’arrivée (rue, quartier, repère)'),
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
          PaymentMethodsPicker(
              selected: _methods,
              onChanged: (m) => setState(() => _methods
                ..clear()
                ..addAll(m))),
          // Le reste est facultatif : replié pour ne pas alourdir le formulaire.
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            shape: const Border(),
            collapsedShape: const Border(),
            initiallyExpanded: [_description, _rules].any((c) => c.text.trim().isNotEmpty),
            title: const Text('Plus de détails (facultatif)'),
            children: [
              field(_description, 'Description', lines: 2),
              field(_rules, 'Consignes', lines: 2),
            ],
          ),
          const SizedBox(height: 8),
          FilledButton(
              onPressed: _busy ? null : _submit,
              child: Text(_busy ? 'Publication...' : 'Publier le trajet')),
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
  late final TextEditingController _description;
  late final TextEditingController _rules;
  late final Set<String> _methods;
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
    _description = TextEditingController(text: _text('description'));
    _rules = TextEditingController(text: _text('rules'));
    _methods = singlePaymentChoice(widget.trip['acceptedPaymentMethods']);
    _date = DateTime.tryParse(_text('departureDate'));
    _time = _tripTime(widget.trip);
  }

  @override
  void dispose() {
    for (final c in [_fromAddress, _toAddress, _price, _description, _rules]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final price = _parseNumber(_price.text);
    if (price == null || _date == null || _time == null) {
      showError(context, 'Renseignez la date, l’heure et un prix valide.');
      return;
    }
    if (_fromAddress.text.trim().isEmpty || _toAddress.text.trim().isEmpty) {
      showError(context, 'Renseignez l’adresse de départ et l’adresse d’arrivée.');
      return;
    }
    if (_methods.isEmpty) {
      showError(context, 'Choisissez au moins un moyen de paiement : espèces, Wave ou Orange Money.');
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
            'description': _description.text.trim(),
            'rules': _rules.text.trim(),
            'acceptedPaymentMethods': [
              for (final k in driverPaymentChoices.keys)
                if (_methods.contains(k)) k
            ],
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
        const SizedBox(height: 4),
        const Text(
            'Si des passagers ont déjà réservé, seules la description et les consignes '
            'peuvent être modifiées. Sinon, annulez le trajet puis publiez-en un nouveau.',
            style: TextStyle(color: Colors.black54, fontSize: 13)),
        const SizedBox(height: 8),
        field(_fromAddress, 'Adresse de départ (rue, quartier, repère)'),
        field(_toAddress, 'Adresse d’arrivée (rue, quartier, repère)'),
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
        field(_description, 'Description', lines: 2),
        field(_rules, 'Consignes', lines: 2),
        PaymentMethodsPicker(
            selected: _methods,
            onChanged: (m) => setState(() => _methods
              ..clear()
              ..addAll(m))),
        FilledButton(
            onPressed: _busy ? null : _save,
            child: Text(_busy ? 'Enregistrement...' : 'Enregistrer')),
      ]),
    );
  }
}
