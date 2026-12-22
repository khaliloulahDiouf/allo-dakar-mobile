import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../widgets/ui.dart';
import 'trip_page.dart';

/// Onglet « Rechercher » : on choisit départ, arrivée et date (demain par défaut), puis
/// on appuie sur « Rechercher ». La recherche est faite par le serveur et les résultats
/// arrivent page par page (la page suivante se charge quand on approche de la fin).
class SearchTab extends StatefulWidget {
  const SearchTab({super.key});
  @override
  State<SearchTab> createState() => _SearchTabState();
}

class _SearchTabState extends State<SearchTab> {
  static const _pageSize = 20;

  final _from = TextEditingController();
  final _to = TextEditingController();
  final _scroll = ScrollController();
  DateTime? _date = DateTime.now().add(const Duration(days: 1));
  int _minSeats = 1;
  int? _maxPrice; // FCFA par place, null = sans plafond
  String _sort = 'departureDate'; // ou 'pricePerSeat'
  bool _searched = false; // aucune recherche tant qu'on n'a pas appuyé sur le bouton

  List<Map<String, dynamic>> _trips = [];
  int _total = 0;
  int _page = 0;
  bool _hasMore = false;
  bool _loading = false;
  bool _loadingMore = false;
  String? _error;
  int _requestId = 0; // ignore les réponses devenues obsolètes

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
  }

  @override
  void dispose() {
    _from.dispose();
    _to.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// Relance la recherche seulement si l'utilisateur en a déjà lancé une
  /// (changer un filtre avant le premier appui sur « Rechercher » ne fait rien).
  void _refilter() {
    if (_searched) _load();
  }

  void _onScroll() {
    if (_scroll.hasClients &&
        _scroll.position.extentAfter < 400 &&
        _hasMore &&
        !_loading &&
        !_loadingMore) {
      _loadMore();
    }
  }

  Map<String, dynamic> get _filters => {
        if (_from.text.trim().isNotEmpty) 'departureCity': _from.text.trim(),
        if (_to.text.trim().isNotEmpty) 'destinationCity': _to.text.trim(),
        if (_date != null) 'departureDate': isoDate(_date!),
        if (_minSeats > 1) 'minAvailableSeats': _minSeats,
        if (_maxPrice != null) 'maxPrice': _maxPrice,
        'sort': _sort,
      };

  Future<void> _load() async {
    final id = ++_requestId;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _searched = true;
      _loading = true;
      _loadingMore = false;
      _error = null;
    });
    try {
      final r = await ApiService.searchTripsPage(_filters, page: 0, size: _pageSize);
      if (!mounted || id != _requestId) return;
      setState(() {
        _trips = [for (final t in r.items) Map<String, dynamic>.from(t as Map)];
        _total = r.totalElements;
        _page = 0;
        _hasMore = r.totalPages > 1;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || id != _requestId) return;
      setState(() {
        _trips = [];
        _total = 0;
        _hasMore = false;
        _error = errText(e);
        _loading = false;
      });
    }
  }

  Future<void> _loadMore() async {
    final id = _requestId;
    setState(() => _loadingMore = true);
    try {
      final r = await ApiService.searchTripsPage(_filters,
          page: _page + 1, size: _pageSize);
      if (!mounted || id != _requestId) return;
      setState(() {
        _trips.addAll([for (final t in r.items) Map<String, dynamic>.from(t as Map)]);
        _page += 1;
        _hasMore = _page + 1 < r.totalPages;
        _total = r.totalElements;
        _loadingMore = false;
      });
    } catch (e) {
      if (!mounted || id != _requestId) return;
      setState(() => _loadingMore = false);
      showError(context, e);
    }
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      initialDate: _date ?? DateTime.now(),
    );
    if (d == null) return;
    setState(() => _date = d);
    _refilter();
  }

  Future<void> _openTrip(String id) async {
    await Navigator.push(
        context, MaterialPageRoute(builder: (_) => TripPage(id: id)));
    if (mounted) _refilter();
  }

  void _swapCities() {
    final a = _from.text;
    _from.text = _to.text;
    _to.text = a;
  }

  Widget _searchCard() => Card(
        elevation: 0,
        margin: const EdgeInsets.fromLTRB(12, 8, 12, 4),
        shape: cardShape,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(children: [
            CityField(controller: _from, label: 'Départ (ex. Dakar)', icon: Icons.trip_origin),
            CityField(controller: _to, label: 'Destination (ex. Thiès)', icon: Icons.place),
            Row(children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _pickDate,
                  icon: const Icon(Icons.event),
                  label: Text(_date == null ? 'Toutes les dates' : fmtDate(_date!)),
                ),
              ),
              if (_date != null)
                IconButton(
                    tooltip: 'Effacer la date',
                    onPressed: () {
                      setState(() => _date = null);
                      _refilter();
                    },
                    icon: const Icon(Icons.clear)),
              IconButton(
                  tooltip: 'Inverser départ et destination',
                  onPressed: _swapCities,
                  icon: const Icon(Icons.swap_vert)),
            ]),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              shape: const Border(),
              collapsedShape: const Border(),
              initiallyExpanded: _minSeats > 1 || _maxPrice != null || _sort != 'departureDate',
              title: const Text('Filtres de recherche', style: TextStyle(fontSize: 14)),
              children: [
            Row(children: [
              const Icon(Icons.event_seat, size: 18, color: Colors.black54),
              const SizedBox(width: 6),
              const Text('Places minimum', style: TextStyle(color: Colors.black54)),
              const Spacer(),
              IconButton(
                  tooltip: 'Moins de places',
                  onPressed: _minSeats > 1
                      ? () {
                          setState(() => _minSeats--);
                          _refilter();
                        }
                      : null,
                  icon: const Icon(Icons.remove_circle_outline)),
              Text('$_minSeats', style: const TextStyle(fontWeight: FontWeight.w700)),
              IconButton(
                  tooltip: 'Plus de places',
                  onPressed: _minSeats < 8
                      ? () {
                          setState(() => _minSeats++);
                          _refilter();
                        }
                      : null,
                  icon: const Icon(Icons.add_circle_outline)),
            ]),
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerLeft,
              child: Wrap(spacing: 8, runSpacing: 0, children: [
                for (final p in const <int?>[null, 2000, 5000, 10000])
                  ChoiceChip(
                    label: Text(p == null ? 'Tous prix' : '≤ $p FCFA'),
                    selected: _maxPrice == p,
                    onSelected: (_) {
                      setState(() => _maxPrice = p);
                      _refilter();
                    },
                  ),
              ]),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                const Text('Trier par', style: TextStyle(color: Colors.black54)),
                ChoiceChip(
                  label: const Text('Date'),
                  selected: _sort == 'departureDate',
                  onSelected: (_) {
                    setState(() => _sort = 'departureDate');
                    _refilter();
                  },
                ),
                ChoiceChip(
                  label: const Text('Prix'),
                  selected: _sort == 'pricePerSeat',
                  onSelected: (_) {
                    setState(() => _sort = 'pricePerSeat');
                    _refilter();
                  },
                ),
              ]),
            ),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _loading ? null : _load,
                icon: const Icon(Icons.search),
                label: const Text('Rechercher'),
              ),
            ),
          ]),
        ),
      );

  /// Résultats, avec un titre par jour quand ils sont triés par date.
  List<Object> get _rows {
    final rows = <Object>[];
    String? day;
    for (final t in _trips) {
      if (_sort == 'departureDate') {
        final d = '${t['departureDate']}';
        if (d != day) {
          day = d;
          rows.add(fmtDayHeader(d));
        }
      }
      rows.add(t);
    }
    return rows;
  }

  Widget _resultsList() {
    if (!_searched) {
      return emptyState(Icons.search,
          'Choisissez vos villes et la date, puis appuyez sur « Rechercher ».');
    }
    if (_loading && _trips.isEmpty && _error == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final hasFilter = _from.text.trim().isNotEmpty ||
        _to.text.trim().isNotEmpty ||
        _date != null ||
        _maxPrice != null ||
        _minSeats > 1;
    final Widget body;
    if (_error != null) {
      body = ListView(controller: _scroll, children: [
        SizedBox(
            height: 320,
            child: emptyState(Icons.error_outline,
                '$_error\n\nTirez vers le bas pour réessayer.')),
        Center(
            child: OutlinedButton.icon(
                onPressed: _load,
                icon: const Icon(Icons.refresh),
                label: const Text('Réessayer'))),
      ]);
    } else if (_trips.isEmpty) {
      body = ListView(controller: _scroll, children: [
        SizedBox(
            height: 320,
            child: emptyState(
                Icons.search_off,
                hasFilter
                    ? 'Aucun trajet ne correspond à votre recherche'
                    : 'Aucun trajet publié pour le moment')),
      ]);
    } else {
      final rows = _rows;
      body = ListView.builder(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 24),
        itemCount: rows.length + 2,
        itemBuilder: (context, i) {
          if (i == 0) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 2),
              child: Text('$_total trajet(s) disponible(s)',
                  style: const TextStyle(color: Colors.black54)),
            );
          }
          if (i == rows.length + 1) {
            return _loadingMore
                ? const Padding(
                    padding: EdgeInsets.all(16),
                    child: Center(child: CircularProgressIndicator(strokeWidth: 2)))
                : const SizedBox(height: 8);
          }
          final row = rows[i - 1];
          if (row is String) {
            return Container(
              width: double.infinity,
              color: const Color(0xFFE9EDF3),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Text(row, style: const TextStyle(fontWeight: FontWeight.w700)),
            );
          }
          final t = row as Map<String, dynamic>;
          return Column(children: [
            searchResultTile(t, onTap: () => _openTrip('${t['id']}')),
            const Divider(height: 1),
          ]);
        },
      );
    }
    return Column(children: [
      if (_loading) const LinearProgressIndicator(minHeight: 2),
      Expanded(child: RefreshIndicator(onRefresh: _load, child: body)),
    ]);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Rechercher un trajet'), centerTitle: true),
        body: Column(children: [
          _searchCard(),
          Expanded(child: _resultsList()),
        ]),
      );
}
