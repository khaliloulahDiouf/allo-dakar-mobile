import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../widgets/ui.dart';
import '../widgets/labels.dart';

class VehiclesPage extends StatefulWidget {
  const VehiclesPage({super.key});
  @override
  State<VehiclesPage> createState() => _VehiclesPageState();
}

class _VehiclesPageState extends State<VehiclesPage> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await ApiService.vehicles();
      if (!mounted) return;
      setState(() {
        _items = [for (final v in data) Map<String, dynamic>.from(v as Map)];
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = errText(e);
        _loading = false;
      });
    }
  }

  /// L'écran est mis à jour tout de suite avec ce que le serveur vient d'accepter,
  /// sans attendre une nouvelle lecture de la liste.
  Future<void> _open([Map<String, dynamic>? vehicle]) async {
    final saved = await Navigator.push<Map<String, dynamic>>(context,
        MaterialPageRoute(builder: (_) => VehiclePage(vehicle: vehicle)));
    if (saved == null || !mounted) return;
    setState(() {
      final i = _items.indexWhere((v) => '${v['id']}' == '${saved['id']}');
      if (i >= 0) {
        _items[i] = saved;
      } else {
        _items.add(saved);
      }
    });
  }

  Future<void> _delete(Map<String, dynamic> v) async {
    if (!await confirm(context, 'Supprimer ${val(v['brand'])} ${val(v['model'])} ?')) return;
    try {
      await ApiService.deleteVehicle('${v['id']}');
      if (!mounted) return;
      setState(() => _items.removeWhere((x) => '${x['id']}' == '${v['id']}'));
      showInfo(context, 'Véhicule supprimé');
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Widget _tile(Map<String, dynamic> v) => Card(
        elevation: 0,
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        shape: cardShape,
        child: ListTile(
          leading: const Icon(Icons.directions_car, color: brandColor),
          title: Text('${val(v['brand'])} ${val(v['model'])}'
              '${v['color'] != null ? ' · ${v['color']}' : ''}'),
          subtitle: Text('${val(v['registrationNumber'])} · '
              '${val(v['numberOfSeats'])} places'),
          trailing: PopupMenuButton<String>(
            onSelected: (a) => a == 'edit' ? _open(v) : _delete(v),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'edit', child: Text('Modifier')),
              PopupMenuItem(value: 'delete', child: Text('Supprimer')),
            ],
          ),
          isThreeLine: false,
        ),
      );

  Widget _body() {
    if (_loading && _items.isEmpty && _error == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final Widget content;
    if (_error != null) {
      content = ListView(children: [
        SizedBox(
            height: 320,
            child: emptyState(Icons.error_outline,
                '$_error\n\nTirez vers le bas pour réessayer.')),
      ]);
    } else if (_items.isEmpty) {
      content = ListView(children: [
        SizedBox(
            height: 320,
            child: emptyState(Icons.directions_car_outlined,
                'Aucun véhicule. Ajoutez-en un avec le bouton +.')),
      ]);
    } else {
      content = ListView.builder(
        padding: const EdgeInsets.only(top: 6, bottom: 88),
        itemCount: _items.length,
        itemBuilder: (context, i) => _tile(_items[i]),
      );
    }
    return RefreshIndicator(onRefresh: _load, child: content);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Mes véhicules')),
        floatingActionButton: FloatingActionButton(
          tooltip: 'Ajouter un véhicule',
          onPressed: () => _open(),
          child: const Icon(Icons.add),
        ),
        body: _body(),
      );
}

/// Création (vehicle == null) ou modification d'un véhicule.
class VehiclePage extends StatefulWidget {
  final Map<String, dynamic>? vehicle;
  const VehiclePage({super.key, this.vehicle});
  @override
  State<VehiclePage> createState() => _VehiclePageState();
}

class _VehiclePageState extends State<VehiclePage> {
  late final TextEditingController _brand;
  late final TextEditingController _model;
  late final TextEditingController _plate;
  late final TextEditingController _color;
  late final TextEditingController _year;
  late final TextEditingController _seats;
  late String _type;
  late String _status;
  bool _busy = false;

  bool get _editing => widget.vehicle != null;
  String _text(String key) =>
      widget.vehicle?[key] == null ? '' : '${widget.vehicle![key]}';

  @override
  void initState() {
    super.initState();
    _brand = TextEditingController(text: _text('brand'));
    _model = TextEditingController(text: _text('model'));
    _plate = TextEditingController(text: _text('registrationNumber'));
    _color = TextEditingController(text: _text('color'));
    _year = TextEditingController(text: _text('year'));
    _seats = TextEditingController(text: _editing ? _text('numberOfSeats') : '4');
    _type = vehicleTypes.containsKey(_text('vehicleType')) ? _text('vehicleType') : 'SEDAN';
    _status = vehicleStatuses.containsKey(_text('status')) ? _text('status') : 'ACTIVE';
  }

  @override
  void dispose() {
    for (final c in [_brand, _model, _plate, _color, _year, _seats]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final seats = int.tryParse(_seats.text.trim());
    final year = int.tryParse(_year.text.trim());
    if (_brand.text.trim().isEmpty ||
        _model.text.trim().isEmpty ||
        (!_editing && _plate.text.trim().isEmpty) ||
        seats == null) {
      showError(context, 'Marque, modèle, immatriculation et nombre de places sont obligatoires.');
      return;
    }
    if (year != null && year < 1990) {
      showError(context, 'L’année doit être 1990 ou plus récente.');
      return;
    }
    setState(() => _busy = true);
    try {
      final body = clean({
        'brand': _brand.text.trim(),
        'model': _model.text.trim(),
        'color': _color.text.trim(),
        'year': year,
        'numberOfSeats': seats,
        'vehicleType': _type,
      });
      // On renvoie à la liste ce que le serveur a accepté, complété par les valeurs
      // envoyées : l'écran n'a pas besoin de relire la liste pour être à jour.
      final Map<String, dynamic> sent = _editing
          ? {...body, 'status': _status}
          : {...body, 'registrationNumber': _plate.text.trim()};
      final returned = _editing
          ? await ApiService.updateVehicle('${widget.vehicle!['id']}', sent)
          : await ApiService.addVehicle(sent);
      if (mounted) {
        Navigator.pop<Map<String, dynamic>>(context, {
          if (_editing) ...widget.vehicle!,
          ...returned,
          ...sent,
        });
      }
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(_editing ? 'Modifier le véhicule' : 'Ajouter un véhicule')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          field(_brand, 'Marque'),
          field(_model, 'Modèle'),
          if (_editing)
            ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('Immatriculation : ${_plate.text}'),
                subtitle: const Text('Non modifiable'))
          else
            field(_plate, 'Immatriculation'),
          field(_color, 'Couleur'),
          field(_year, 'Année (1990 ou plus)', keyboardType: TextInputType.number),
          field(_seats, 'Nombre de places', keyboardType: TextInputType.number),
          dropdown<String>(
              label: 'Type de véhicule',
              value: _type,
              items: vehicleTypes,
              onChanged: (v) {
                if (v != null) setState(() => _type = v);
              }),
          if (_editing)
            dropdown<String>(
                label: 'Statut',
                value: _status,
                items: vehicleStatuses,
                onChanged: (v) {
                  if (v != null) setState(() => _status = v);
                }),
          FilledButton(
              onPressed: _busy ? null : _save,
              child: Text(_busy ? 'Enregistrement...' : 'Enregistrer')),
        ]),
      );
}