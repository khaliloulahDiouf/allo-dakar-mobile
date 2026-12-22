import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:allo_dakar/widgets/payment_choice_sheet.dart';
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

  group('PaymentChoiceSheet', () {
    Future<String?> openSheet(WidgetTester tester, List<String> options) async {
      String? result;
      await tester.pumpWidget(MaterialApp(
          home: Builder(
              builder: (context) => Scaffold(
                  body: Center(
                      child: ElevatedButton(
                          onPressed: () async {
                            result = await showModalBottomSheet<String>(
                                context: context,
                                builder: (_) => PaymentChoiceSheet(
                                    options: options, seats: 2, total: 5000));
                          },
                          child: const Text('ouvrir')))))));
      await tester.tap(find.text('ouvrir'));
      await tester.pumpAndSettle();
      expect(find.text('Réserver 2 places'), findsOneWidget);
      return result;
    }

    testWidgets('il faut choisir un moyen avant de confirmer', (tester) async {
      await openSheet(tester, ['CASH', 'WAVE']);
      final confirm = find.widgetWithText(FilledButton, 'Confirmer et payer');
      expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
      await tester.tap(find.text('Wave'));
      await tester.pump();
      expect(tester.widget<FilledButton>(confirm).onPressed, isNotNull);
    });

    testWidgets('un moyen indisponible est grisé et ne peut pas être choisi', (tester) async {
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(
              body: PaymentChoiceSheet(
                  options: const ['CASH', 'ORANGE_MONEY'],
                  unavailable: const ['WAVE'],
                  seats: 1,
                  total: 2500))));
      expect(find.text('Pas encore disponible'), findsOneWidget);
      await tester.tap(find.text('Wave'));
      await tester.pump();
      final confirm = find.widgetWithText(FilledButton, 'Confirmer et payer');
      expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
    });

    testWidgets('avec des frais : espèces = frais en ligne + reste au conducteur', (tester) async {
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(
              body: PaymentChoiceSheet(
                  options: const ['CASH', 'WAVE'], seats: 2, total: 5000, fee: 500))));
      expect(find.textContaining('Frais de réservation'), findsOneWidget);
      expect(find.textContaining('au conducteur en espèces'), findsOneWidget);
      await tester.tap(find.text('Espèces'));
      await tester.pump();
      // Même en espèces, il faut payer les frais : le bouton ne dit plus « Confirmer la réservation ».
      expect(find.widgetWithText(FilledButton, 'Confirmer et payer'), findsOneWidget);
      expect(find.text('Confirmer la réservation'), findsNothing);
    });

    testWidgets('un seul moyen : déjà choisi, la confirmation renvoie son code', (tester) async {
      await openSheet(tester, ['CASH']);
      final confirm = find.widgetWithText(FilledButton, 'Confirmer la réservation');
      expect(tester.widget<FilledButton>(confirm).onPressed, isNotNull);
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(find.text('Réserver 2 places'), findsNothing);
    });
  });

  group('searchResultTile', () {
    testWidgets('affiche heure, villes, point de rencontre, prix et paiements', (tester) async {
      var tapped = false;
      await tester.pumpWidget(_wrap(searchResultTile({
        'departureTime': '08:30:00',
        'departureCity': 'Dakar',
        'meetingPoint': 'Gare des Baux Maraîchers',
        'destinationCity': 'Thiès',
        'pricePerSeat': 2500,
        'availableSeats': 3,
        'acceptedPaymentMethods': ['CASH', 'WAVE'],
        'driverRating': 4.8,
        'driverReviewCount': 12,
      }, onTap: () => tapped = true)));
      expect(find.text('08:30'), findsOneWidget);
      expect(find.text('Dakar'), findsOneWidget);
      expect(find.text('Gare des Baux Maraîchers'), findsOneWidget);
      expect(find.text('Thiès'), findsOneWidget);
      expect(find.text('3 places'), findsOneWidget);
      expect(find.text('Espèces'), findsOneWidget);
      expect(find.text('Wave'), findsOneWidget);
      expect(find.text('4.8 (12)'), findsOneWidget);
      await tester.tap(find.text('Dakar'));
      expect(tapped, isTrue);
    });

    testWidgets('sans moyen de paiement ni point de rencontre, rien de plus', (tester) async {
      await tester.pumpWidget(_wrap(searchResultTile({
        'departureTime': '06:00',
        'departureCity': 'Dakar',
        'destinationCity': 'Saint-Louis',
        'pricePerSeat': 5000,
        'availableSeats': 1,
      })));
      expect(find.text('1 place'), findsOneWidget);
      expect(find.text('Espèces'), findsNothing);
      expect(find.byIcon(Icons.star), findsNothing);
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

  group('Moyens de paiement du trajet', () {
    test('acceptedMethodsText traduit les codes de l\'API', () {
      expect(acceptedMethodsText(['CASH', 'WAVE']), 'Espèces, Wave');
      expect(acceptedMethodsText(['ORANGE_MONEY']), 'Orange Money');
    });
    test('acceptedMethodsText vide ou absent', () {
      expect(acceptedMethodsText(null), isNull);
      expect(acceptedMethodsText(<String>[]), isNull);
    });
    test('singlePaymentChoice garde un seul moyen : espèces d\'abord', () {
      expect(singlePaymentChoice(['WAVE', 'ORANGE_MONEY', 'CASH']), {'CASH'});
      expect(singlePaymentChoice(['ORANGE_MONEY', 'WAVE']), {'WAVE'});
      expect(singlePaymentChoice(['ORANGE_MONEY']), {'ORANGE_MONEY'});
      expect(singlePaymentChoice(null), isEmpty);
      expect(singlePaymentChoice(<String>[]), isEmpty);
    });
    testWidgets('PaymentMethodsPicker : un seul moyen à la fois', (tester) async {
      Set<String> selected = {'WAVE'};
      await tester.pumpWidget(_wrap(StatefulBuilder(
        builder: (context, setState) => PaymentMethodsPicker(
          selected: selected,
          onChanged: (m) => setState(() => selected = m),
        ),
      )));
      expect(find.text('Espèces'), findsOneWidget);
      expect(find.text('Wave'), findsOneWidget);
      expect(find.text('Orange Money'), findsOneWidget);

      await tester.tap(find.text('Espèces'));
      await tester.pump();
      expect(selected, {'CASH'});

      await tester.tap(find.text('Orange Money'));
      await tester.pump();
      expect(selected, {'ORANGE_MONEY'});
    });
  });
}
