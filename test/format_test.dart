import 'package:flutter_test/flutter_test.dart';
import 'package:allo_dakar/widgets/ui.dart';

void main() {
  group('money', () {
    test('groupe les milliers avec des espaces insécables', () {
      expect(money(700), '700\u00A0FCFA');
      expect(money(5000), '5\u00A0000\u00A0FCFA');
      expect(money('1250000.00'), '1\u00A0250\u00A0000\u00A0FCFA');
    });
    test('gère les décimales et l\'absence de valeur', () {
      expect(money(1500.5), '1\u00A0500,5\u00A0FCFA');
      expect(money(null), '—');
    });
  });

  group('dates et heures', () {
    test('fmtIsoDate', () {
      expect(fmtIsoDate('2026-11-30'), 'lun. 30 nov. 2026');
      expect(fmtIsoDate('pas une date'), 'pas une date');
    });
    test('fmtTime', () {
      expect(fmtTime('08:00:00'), '08:00');
      expect(fmtTime({'hour': 8, 'minute': 5}), '08:05');
      expect(fmtTime(null), '—');
    });
  });

  group('fold (recherche tolérante)', () {
    test('ignore accents, majuscules, tirets et espaces', () {
      expect(fold('Thiès'), 'thies');
      expect(fold('  DAKAR '), 'dakar');
      expect(fold('Saint-Louis'), fold('saint louis'));
    });
  });

  group('téléphone sénégalais', () {
    test('accepte les formats courants', () {
      expect(normalizeSnPhone('77 123 45 67'), '+221771234567');
      expect(normalizeSnPhone('+221 77 123 45 67'), '+221771234567');
      expect(normalizeSnPhone('00221771234567'), '+221771234567');
      expect(normalizeSnPhone('33 821 12 34'), '+221338211234');
    });
    test('refuse les numéros invalides', () {
      expect(normalizeSnPhone('12345'), isNull);
      expect(normalizeSnPhone('65 123 45 67'), isNull);
    });
    test('formatSnPhone', () {
      expect(formatSnPhone('+221771234567'), '77 123 45 67');
      expect(formatSnPhone(''), '');
    });
  });

  group('fmtDayHeader', () {
    test('jour de la semaine, jour et mois en toutes lettres', () {
      expect(fmtDayHeader('2026-12-18'), 'Vendredi 18 décembre');
      expect(fmtDayHeader('2026-01-05'), 'Lundi 5 janvier');
    });
    test('texte illisible renvoyé tel quel', () {
      expect(fmtDayHeader('n/a'), 'n/a');
    });
  });
  group('paymentHint', () {
    test('espèces et paiement dans l’appli', () {
      expect(paymentHint(['CASH', 'WAVE']), contains('vous choisissez'));
    });
    test('espèces seulement', () {
      expect(paymentHint(['CASH']), contains('en espèces'));
      expect(paymentHint(['CASH']), contains('frais'));
    });
    test('mobile money seulement', () {
      expect(paymentHint(['WAVE', 'ORANGE_MONEY']), contains('dans l’appli'));
    });
  });
  group('divers', () {
    test('statusFr et clean', () {
      expect(statusFr('PUBLISHED'), 'Publié');
      expect(statusFr('INCONNU'), 'INCONNU');
      expect(clean({'a': ' ', 'b': 'x', 'c': null}), {'b': 'x'});
    });
  });

  group('réservations en espèces', () {
    final cash = {
      'status': 'CONFIRMED',
      'paymentStatus': 'SUCCESS',
      'paymentMethod': 'CASH',
      'unitPrice': 2000,
      'numberOfSeats': 2,
      'reservationFee': 500,
      'totalAmount': 4500,
    };

    test('prix du trajet sans les frais', () {
      expect(tripAmount(cash), 4000);
      expect(tripAmount({'totalAmount': 4500, 'reservationFee': 500}), 4000);
    });

    test('le conducteur sait combien encaisser', () {
      final text = bookingPaymentText(cash, forDriver: true)!;
      expect(text, contains('À encaisser en espèces : 4\u00A0000\u00A0FCFA'));
      expect(text, contains('frais déjà payés en ligne'));
    });

    test('le passager sait combien remettre', () {
      final text = bookingPaymentText(cash, forDriver: false)!;
      expect(text, contains('Frais payés en ligne : 500\u00A0FCFA'));
      expect(text, contains('À remettre au conducteur en espèces : 4\u00A0000\u00A0FCFA'));
    });

    test('frais pas encore payés : réservation en attente', () {
      final unpaid = {...cash, 'status': 'PENDING', 'paymentStatus': 'PENDING'};
      expect(bookingPaymentText(unpaid, forDriver: true), contains('en attente'));
      expect(bookingPaymentText(unpaid, forDriver: false), contains('payez les frais'));
    });

    test('paiement en ligne : rien à encaisser', () {
      final wave = {...cash, 'paymentMethod': 'WAVE', 'totalAmount': 4500};
      expect(bookingPaymentText(wave, forDriver: true), contains('rien à encaisser'));
      expect(bookingPaymentText(wave, forDriver: false), isNull);
    });

    test('réservation annulée : rien à afficher', () {
      expect(bookingPaymentText({...cash, 'status': 'CANCELLED'}, forDriver: true), isNull);
    });
  });

  group('e-mails factices', () {
    test('masqués', () {
      expect(realEmail('abc@unresolved.allodakar.sn'), isNull);
      expect(realEmail('supprime-1@anonyme.invalid'), isNull);
      expect(realEmail(null), isNull);
      expect(realEmail(' '), isNull);
    });
    test('un vrai e-mail est gardé', () {
      expect(realEmail(' aminata@example.com '), 'aminata@example.com');
    });
  });
}
