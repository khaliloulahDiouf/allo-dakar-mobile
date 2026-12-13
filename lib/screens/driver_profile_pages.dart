import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../widgets/ui.dart';

class VerificationPage extends StatefulWidget {
  const VerificationPage({super.key});
  @override
  State<VerificationPage> createState() => _VerificationPageState();
}

class _VerificationPageState extends State<VerificationPage> {
  static const _maxBytes = 10 * 1024 * 1024; // limite du serveur : 10 Mo
  final _licenseNumber = TextEditingController();
  final _registrationNumber = TextEditingController();
  PlatformFile? _license;
  PlatformFile? _registration;
  bool _busy = false;

  @override
  void dispose() {
    _licenseNumber.dispose();
    _registrationNumber.dispose();
    super.dispose();
  }

  Future<PlatformFile?> _pick() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['jpg', 'jpeg', 'png', 'pdf'],
    );
    final file = result?.files.single;
    if (file == null) return null;
    if (file.path == null) {
      if (mounted) showError(context, 'Impossible de lire ce fichier.');
      return null;
    }
    if (file.size > _maxBytes) {
      if (mounted) showError(context, 'Ce fichier dépasse 10 Mo. Choisissez-en un plus léger.');
      return null;
    }
    return file;
  }

  Future<void> _send() async {
    if (_license == null || _registration == null) {
      showError(context, 'Ajoutez le permis de conduire et la carte grise.');
      return;
    }
    setState(() => _busy = true);
    try {
      await ApiService.submitVerificationFiles(
        licensePath: _license!.path!,
        registrationPath: _registration!.path!,
        licenseNumber: _licenseNumber.text.trim(),
        registrationNumber: _registrationNumber.text.trim(),
      );
      if (!mounted) return;
      showInfo(context, 'Documents envoyés pour vérification');
      Navigator.pop(context);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _picker(String title, PlatformFile? file, VoidCallback onPick) => Card(
        elevation: 0,
        shape: cardShape,
        child: ListTile(
          leading: Icon(file == null ? Icons.upload_file : Icons.check_circle,
              color: brandColor),
          title: Text(title),
          subtitle: Text(file == null ? 'Aucun fichier (PDF, JPG ou PNG)' : file.name),
          trailing: TextButton(
              onPressed: _busy ? null : onPick,
              child: Text(file == null ? 'Choisir' : 'Changer')),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Vérification du conducteur')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          const Text('Envoyez une photo ou un PDF de votre permis de conduire et de votre '
              'carte grise (10 Mo maximum chacun). Un administrateur les vérifie, puis vous '
              'pouvez publier des trajets.'),
          const SizedBox(height: 12),
          _picker('Permis de conduire', _license, () async {
            final f = await _pick();
            if (f != null && mounted) setState(() => _license = f);
          }),
          field(_licenseNumber, 'Numéro du permis (facultatif)'),
          _picker('Carte grise', _registration, () async {
            final f = await _pick();
            if (f != null && mounted) setState(() => _registration = f);
          }),
          field(_registrationNumber, 'Numéro de la carte grise (facultatif)'),
          FilledButton(
              onPressed: _busy ? null : _send,
              child: Text(_busy ? 'Envoi en cours...' : 'Envoyer')),
        ]),
      );
}

class DriverLicensePage extends StatefulWidget {
  const DriverLicensePage({super.key});
  @override
  State<DriverLicensePage> createState() => _DriverLicensePageState();
}

class _DriverLicensePageState extends State<DriverLicensePage> {
  final _number = TextEditingController();
  late final Future<Map<String, dynamic>> _profile = ApiService.driverProfile();
  DateTime? _expiry;
  bool _filled = false;
  bool _busy = false;

  @override
  void dispose() {
    _number.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      await ApiService.updateDriverProfile(clean({
        'licenseNumber': _number.text.trim(),
        if (_expiry != null) 'licenseExpiryDate': isoDate(_expiry!),
      }));
      if (!mounted) return;
      showInfo(context, 'Permis enregistré');
      Navigator.pop(context);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Permis de conduire')),
        body: FutureBuilder<Map<String, dynamic>>(
          future: _profile,
          builder: (context, s) {
            if (s.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (!_filled) {
              final d = s.data ?? <String, dynamic>{};
              _number.text = d['licenseNumber'] == null ? '' : '${d['licenseNumber']}';
              _expiry = DateTime.tryParse('${d['licenseExpiryDate']}');
              _filled = true;
            }
            return ListView(padding: const EdgeInsets.all(16), children: [
              if (s.hasError) Text(errText(s.error!)),
              field(_number, 'Numéro de permis'),
              ListTile(
                title: Text(_expiry == null
                    ? 'Date d’expiration'
                    : 'Expire le ${fmtDate(_expiry!)}'),
                trailing: const Icon(Icons.calendar_today),
                onTap: () async {
                  final now = DateTime.now();
                  final d = await showDatePicker(
                    context: context,
                    initialDate: _expiry ?? now.add(const Duration(days: 365)),
                    firstDate: DateTime(now.year - 1),
                    lastDate: DateTime(now.year + 20),
                  );
                  if (d != null) setState(() => _expiry = d);
                },
              ),
              FilledButton(
                  onPressed: _busy ? null : _save,
                  child: Text(_busy ? 'Enregistrement...' : 'Enregistrer')),
            ]);
          },
        ),
      );
}
