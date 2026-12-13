import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';
import '../widgets/ui.dart';
import 'review_page.dart';

/// Profil public d'un conducteur : statistiques et avis reçus.
class DriverPublicPage extends StatefulWidget {
  final String driverId;
  final String? name;
  final Object? photoVersion;
  const DriverPublicPage(
      {super.key, required this.driverId, this.name, this.photoVersion});
  @override
  State<DriverPublicPage> createState() => _DriverPublicPageState();
}

class _DriverPublicPageState extends State<DriverPublicPage> {
  final _reviews = GlobalKey<LoadListState>();
  late final Future<Map<String, dynamic>> _data = _load();

  Future<Map<String, dynamic>> _load() async {
    var profile = <String, dynamic>{};
    try {
      profile = await ApiService.driverPublic(widget.driverId);
    } catch (_) {}
    String? me;
    if (await AuthService.signedIn) {
      try {
        me = '${(await ApiService.profile())['id']}';
      } catch (_) {}
    }
    return {
      'profile': profile,
      'userId': '${profile['userId'] ?? widget.driverId}',
      'me': me,
    };
  }

  Future<void> _edit(Map<String, dynamic> review) async {
    await Navigator.push(
        context, MaterialPageRoute(builder: (_) => ReviewPage(review: review)));
    _reviews.currentState?.reload();
  }

  Future<void> _delete(String id) async {
    if (!await confirm(context, 'Supprimer cet avis ?')) return;
    try {
      await ApiService.deleteReview(id);
      _reviews.currentState?.reload();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.name ?? 'Conducteur')),
        body: FutureBuilder<Map<String, dynamic>>(
          future: _data,
          builder: (context, s) {
            if (s.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            final d = s.data ?? <String, dynamic>{};
            final profile = Map<String, dynamic>.from(d['profile'] as Map? ?? {});
            final userId = '${d['userId']}';
            final me = d['me'] as String?;
            return Column(children: [
              Card(
                margin: const EdgeInsets.all(12),
                child: ListTile(
                  leading: UserAvatar(
                      userId: userId,
                      version: widget.photoVersion,
                      name: widget.name,
                      radius: 26),
                  title: Text(widget.name ?? 'Conducteur'),
                  subtitle: Text('Note : ${val(profile['averageRating'])} · '
                      '${val(profile['totalReviews'])} avis · '
                      '${val(profile['totalTrips'])} trajets\n'
                      'Vérification : ${statusFr(profile['verificationStatus'])}'),
                  isThreeLine: true,
                ),
              ),
              Expanded(
                child: LoadList(
                  key: _reviews,
                  loader: () => ApiService.userReviews(userId),
                  emptyText: 'Aucun avis pour le moment',
                  tile: (r) {
                    final mine = me != null && '${r['authorId']}' == me;
                    return Card(
                      child: ListTile(
                        leading: UserAvatar(
                            userId: '${r['authorId']}',
                            version: r['authorPhotoVersion'],
                            name: '${r['authorFullName'] ?? ''}'),
                        title: Text(val(r['authorFullName'])),
                        subtitle: Text('${starsText(r['rating'])}\n${r['comment'] ?? ''}'.trim()),
                        isThreeLine: r['comment'] != null,
                        trailing: mine
                            ? PopupMenuButton<String>(
                                onSelected: (a) =>
                                    a == 'edit' ? _edit(r) : _delete('${r['id']}'),
                                itemBuilder: (_) => const [
                                  PopupMenuItem(value: 'edit', child: Text('Modifier')),
                                  PopupMenuItem(value: 'delete', child: Text('Supprimer')),
                                ],
                              )
                            : null,
                      ),
                    );
                  },
                ),
              ),
            ]);
          },
        ),
      );
}
