import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:allo_dakar/widgets/ui.dart';

Widget _wrap(Widget child) => MaterialApp(home: Scaffold(body: child));

void main() {
  group('initialsOf', () {
    test('deux lettres au plus', () {
      expect(initialsOf('Khalil Diouf'), 'KD');
      expect(initialsOf('  aminata   sow  '), 'AS');
      expect(initialsOf('Fatou'), 'F');
      expect(initialsOf('Cheikh Ahmadou Bamba'), 'CB');
    });
    test('nom vide ou absent', () {
      expect(initialsOf(null), '?');
      expect(initialsOf('   '), '?');
    });
  });

  group('UserAvatar', () {
    testWidgets('affiche les initiales quand il n\'y a pas de photo', (tester) async {
      await tester.pumpWidget(_wrap(const UserAvatar(name: 'Khalil Diouf')));
      expect(find.text('KD'), findsOneWidget);
    });

    testWidgets('sans version de photo, ne charge rien et garde les initiales', (tester) async {
      await tester.pumpWidget(
          _wrap(const UserAvatar(userId: 'abc', name: 'Aminata Sow')));
      expect(find.text('AS'), findsOneWidget);
    });
  });

  group('LoadList', () {
    testWidgets('affiche le chargement puis les éléments', (tester) async {
      await tester.pumpWidget(_wrap(LoadList(
        loader: () async => [
          {'name': 'Alpha'},
          {'name': 'Beta'},
        ],
        tile: (m) => ListTile(title: Text('${m['name']}')),
      )));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.text('Alpha'), findsOneWidget);
      expect(find.text('Beta'), findsOneWidget);
    });

    testWidgets('affiche le message quand la liste est vide', (tester) async {
      await tester.pumpWidget(_wrap(LoadList(
        loader: () async => [],
        emptyText: 'Rien ici',
        tile: (m) => const SizedBox(),
      )));
      await tester.pumpAndSettle();
      expect(find.text('Rien ici'), findsOneWidget);
    });

    testWidgets('propose « Réessayer » après une erreur', (tester) async {
      var calls = 0;
      await tester.pumpWidget(_wrap(LoadList(
        loader: () async {
          calls++;
          if (calls == 1) throw Exception('panne');
          return [
            {'name': 'Rétabli'}
          ];
        },
        tile: (m) => ListTile(title: Text('${m['name']}')),
      )));
      await tester.pumpAndSettle();
      expect(find.text('panne'), findsOneWidget);
      expect(find.text('Réessayer'), findsOneWidget);

      await tester.tap(find.text('Réessayer'));
      await tester.pumpAndSettle();
      expect(find.text('Rétabli'), findsOneWidget);
      expect(calls, 2);
    });
  });

  group('tripTile', () {
    testWidgets('affiche le trajet, le prix et les places', (tester) async {
      await tester.pumpWidget(_wrap(tripTile({
        'departureCity': 'Dakar',
        'destinationCity': 'Thiès',
        'pricePerSeat': 2500,
        'departureDate': '2026-12-20',
        'departureTime': '08:30:00',
        'availableSeats': 3,
        'status': 'PUBLISHED',
      })));
      expect(find.text('Dakar → Thiès'), findsOneWidget);
      expect(find.text(money(2500)), findsOneWidget);
      expect(find.text('3 place(s)'), findsOneWidget);
    });
  });
}
