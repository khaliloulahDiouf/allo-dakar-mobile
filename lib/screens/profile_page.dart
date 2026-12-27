import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../widgets/ui.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});
  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final _first = TextEditingController();
  final _last = TextEditingController();
  final _phone = TextEditingController();
  late Future<Map<String, dynamic>> _profile = ApiService.profile();
  bool _filled = false;

  @override
  void dispose() {
    _first.dispose();
    _last.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    try {
      final rawPhone = _phone.text.trim();
      String? phone;
      if (rawPhone.isNotEmpty) {
        phone = normalizeSnPhone(rawPhone);
        if (phone == null) {
          showError(context, 'Numéro invalide. Exemple : 77 123 45 67');
          return;
        }
      }
      await ApiService.updateProfile(clean({
        'firstName': _first.text.trim(),
        'lastName': _last.text.trim(),
        'phone': phone,
      }));
      if (mounted) showInfo(context, 'Profil mis à jour');
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  static const _maxPhotoBytes = 2 * 1024 * 1024;

  Future<void> _pickPhoto() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['jpg', 'jpeg', 'png', 'webp'],
    );
    final file = result?.files.single;
    if (file == null || !mounted) return;
    if (file.path == null) {
      showError(context, 'Impossible de lire cette image.');
      return;
    }
    if (file.size > _maxPhotoBytes) {
      showError(context, 'La photo ne doit pas dépasser 2 Mo.');
      return;
    }
    try {
      await ApiService.uploadPhoto(file.path!);
      if (!mounted) return;
      setState(() {
        _profile = ApiService.profile();
      });
      showInfo(context, 'Photo mise à jour');
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _removePhoto() async {
    if (!await confirm(context, 'Supprimer votre photo de profil ?')) return;
    try {
      await ApiService.removePhoto();
      if (!mounted) return;
      setState(() {
        _profile = ApiService.profile();
      });
      showInfo(context, 'Photo supprimée');
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Widget _photoBlock(Map<String, dynamic> u) {
    final name = '${u['firstName'] ?? ''} ${u['lastName'] ?? ''}'.trim();
    final hasPhoto = u['hasPhoto'] == true;
    return Column(children: [
      UserAvatar(
          userId: u['id'] == null ? null : '${u['id']}',
          version: u['photoVersion'],
          name: name,
          radius: 48),
      const SizedBox(height: 8),
      Wrap(alignment: WrapAlignment.center, spacing: 8, children: [
        TextButton.icon(
            onPressed: _pickPhoto,
            icon: const Icon(Icons.photo_camera_outlined),
            label: Text(hasPhoto ? 'Changer la photo' : 'Ajouter une photo')),
        if (hasPhoto)
          TextButton.icon(
              onPressed: _removePhoto,
              icon: const Icon(Icons.delete_outline, color: Colors.red),
              label: const Text('Supprimer', style: TextStyle(color: Colors.red))),
      ]),
      const SizedBox(height: 8),
    ]);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Mon profil')),
        body: FutureBuilder<Map<String, dynamic>>(
          future: _profile,
          builder: (context, s) {
            if (s.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (s.hasError) return Center(child: Text(errText(s.error!)));
            final u = s.data!;
            if (!_filled) {
              _first.text = '${u['firstName'] ?? ''}';
              _last.text = '${u['lastName'] ?? ''}';
              _phone.text = formatSnPhone('${u['phone'] ?? ''}');
              _filled = true;
            }
            return ListView(padding: const EdgeInsets.all(18), children: [
              _photoBlock(u),
              Text('E-mail : ${realEmail(u['email']) ?? 'Non renseigné'}'),
              Text('Rôles : ${(u['roles'] is List ? (u['roles'] as List).join(', ') : val(u['roles']))}'),
              Text('Statut du compte : ${statusFr(u['status'])}'),
              const SizedBox(height: 8),
              field(_first, 'Prénom'),
              field(_last, 'Nom'),
              field(_phone, 'Téléphone (ex. 77 123 45 67)',
                  keyboardType: TextInputType.phone, icon: Icons.phone),
              FilledButton(onPressed: _save, child: const Text('Enregistrer')),
            ]);
          },
        ),
      );
}
