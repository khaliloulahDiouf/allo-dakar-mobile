import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../widgets/ui.dart';

/// Onglet « Accueil » : choix entre l'espace conducteur et l'espace passager.
class HubTab extends StatefulWidget {
  final VoidCallback onPassenger;
  final Future<void> Function() onDriver;
  const HubTab({super.key, required this.onPassenger, required this.onDriver});
  @override
  State<HubTab> createState() => _HubTabState();
}

class _HubTabState extends State<HubTab> {
  late final Future<Set<String>> _roles = AuthService.roles();

  Widget _section(Color color, IconData icon, String title) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
        child: Row(children: [
          CircleAvatar(
              radius: 11,
              backgroundColor: color,
              child: Icon(icon, size: 13, color: Colors.white)),
          const SizedBox(width: 8),
          Text(title,
              style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1,
                  color: Colors.black54)),
        ]),
      );

  Widget _roleCard({
    required Color color,
    required IconData icon,
    required String title,
    required String subtitle,
    required IconData action,
    required VoidCallback onTap,
  }) =>
      Card(
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: cardShape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: 108,
            child: Row(children: [
              Container(
                  width: 96,
                  color: color,
                  child: Icon(icon, size: 46, color: Colors.white)),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title,
                            style: const TextStyle(
                                fontSize: 17, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 4),
                        Text(subtitle,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.black54)),
                      ]),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(right: 14),
                child: CircleAvatar(
                    radius: 18,
                    backgroundColor: color,
                    child: Icon(action, size: 18, color: Colors.white)),
              ),
            ]),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Mes trajets'), centerTitle: true),
        body: FutureBuilder<Set<String>>(
          future: _roles,
          builder: (context, s) {
            final isDriver = s.data?.contains('DRIVER') == true;
            return ListView(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
                children: [
                  const Padding(
                    padding: EdgeInsets.fromLTRB(4, 8, 4, 2),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Dalal ak jàmm',
                              style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: brandColor)),
                          SizedBox(height: 2),
                          Text('Où allez-vous aujourd’hui ?',
                              style: TextStyle(
                                  fontSize: 24, fontWeight: FontWeight.w800)),
                        ]),
                  ),
                  _section(
                      brandColor, Icons.directions_car, 'TRAJETS CONDUCTEURS'),
                  _roleCard(
                    color: brandColor,
                    icon: Icons.directions_car_filled,
                    title: 'Je suis conducteur',
                    subtitle: isDriver
                        ? 'Publiez votre premier départ dès maintenant.'
                        : 'Devenez conducteur et proposez vos trajets.',
                    action: Icons.near_me,
                    onTap: widget.onDriver,
                  ),
                  _section(sunColor, Icons.luggage, 'TRAJETS PASSAGERS'),
                  _roleCard(
                    color: sunColor,
                    icon: Icons.luggage,
                    title: 'Je suis passager',
                    subtitle:
                        'Parcourez les trajets disponibles et trouvez celui qui vous convient.',
                    action: Icons.search,
                    onTap: widget.onPassenger,
                  ),
                ]);
          },
        ),
      );
}
