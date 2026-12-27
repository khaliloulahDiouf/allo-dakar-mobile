import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../config.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';
import '../widgets/ui.dart';

/// « Aide et contact » : joindre le service client par téléphone, WhatsApp ou message dans l'application.
class HelpPage extends StatelessWidget {
  const HelpPage({super.key});

  static String get _digits => AppConfig.supportPhone.replaceAll(RegExp(r'[^0-9]'), '');

  Future<void> _open(BuildContext context, Uri uri) async {
    var ok = false;
    try {
      ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
    if (!ok && context.mounted) {
      showError(context, "Impossible d'ouvrir cette application sur ce téléphone.");
    }
  }

  Future<void> _write(BuildContext context) async {
    if (!await AuthService.signedIn) {
      if (context.mounted) showInfo(context, 'Connectez-vous pour écrire au service client.');
      return;
    }
    if (!context.mounted) return;
    Navigator.push(
        context, MaterialPageRoute(builder: (_) => const SupportMessagesPage()));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Aide et contact')),
        body: ListView(padding: const EdgeInsets.all(12), children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(6, 6, 6, 12),
            child: Text(
                'Un problème avec une réservation, un paiement ou un remboursement ? '
                'Le service client vous répond.',
                style: TextStyle(fontSize: 15)),
          ),
          Card(
            elevation: 0,
            shape: cardShape,
            child: Column(children: [
              ListTile(
                leading: const Icon(Icons.phone, color: brandColor),
                title: const Text('Appeler le service client'),
                subtitle: Text(formatSnPhone(AppConfig.supportPhone)),
                onTap: () => _open(context, Uri(scheme: 'tel', path: AppConfig.supportPhone)),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.chat, color: brandColor),
                title: const Text('Écrire sur WhatsApp'),
                onTap: () => _open(
                    context,
                    Uri.https('wa.me', '/$_digits',
                        {'text': 'Bonjour, j’ai besoin d’aide avec AndeTukki.'})),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.mail_outline, color: brandColor),
                title: const Text('Envoyer un message dans l’application'),
                subtitle: const Text('La réponse apparaît dans la conversation'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _write(context),
              ),
            ]),
          ),
        ]),
      );
}

/// Conversation avec le service client : l'utilisateur écrit, l'équipe répond dans le même fil.
class SupportMessagesPage extends StatefulWidget {
  const SupportMessagesPage({super.key});
  @override
  State<SupportMessagesPage> createState() => _SupportMessagesPageState();
}

class _SupportMessagesPageState extends State<SupportMessagesPage> {
  final _list = GlobalKey<LoadListState>();
  final _text = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final message = _text.text.trim();
    if (message.isEmpty) return;
    setState(() => _busy = true);
    try {
      await ApiService.sendSupportMessage(message);
      _text.clear();
      _list.currentState?.reload();
      if (mounted) showInfo(context, 'Message envoyé. La réponse apparaîtra sur cette page.');
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _bubble(Map<String, dynamic> m) {
    final staff = m['fromStaff'] == true;
    return Align(
      alignment: staff ? Alignment.centerLeft : Alignment.centerRight,
      child: Container(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.8),
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: staff ? const Color(0xFFDDF3E4) : Colors.white,
          border: Border.all(color: sandBorder),
          borderRadius: const BorderRadius.all(Radius.circular(14)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(staff ? 'Service client' : 'Vous',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.black54)),
          const SizedBox(height: 2),
          Text('${m['message'] ?? ''}'),
          const SizedBox(height: 4),
          Text(fmtIsoDate(m['createdAt']),
              style: const TextStyle(fontSize: 11, color: Colors.black45)),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Service client')),
        body: Column(children: [
          Expanded(
            child: LoadList(
              key: _list,
              loader: ApiService.mySupportMessages,
              tile: _bubble,
              emptyText: 'Aucun message. Écrivez-nous ci-dessous.',
              emptyIcon: Icons.support_agent,
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
              child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Expanded(
                  child: TextField(
                    controller: _text,
                    minLines: 1,
                    maxLines: 4,
                    maxLength: 2000,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                        hintText: 'Votre message', counterText: '', border: OutlineInputBorder()),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                    tooltip: 'Envoyer',
                    onPressed: _busy ? null : _send,
                    icon: const Icon(Icons.send)),
              ]),
            ),
          ),
        ]),
      );
}
