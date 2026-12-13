# Allo Dakar — application mobile (Flutter)

Application de covoiturage interurbain pour le Sénégal (passagers et conducteurs), connectée au
backend Spring Boot et à Keycloak (dépôt `allo-dakar-backend`).

## Fonctions
- Recherche de trajets (villes, date, places, prix maximum, tri) avec résultats chargés par pages.
- Réservation, paiement, avis, signalements, litiges, notifications.
- Espace conducteur : véhicules, trajets, vérification des documents (permis, carte grise).
- Profil avec photo, Paramètres, connexion par e-mail ou téléphone, vérification du téléphone par SMS.

## Démarrage (Windows / PowerShell)
1. Démarrer le backend et Keycloak : voir `DEMARRAGE.md` dans le dépôt du backend
   (`docker compose up -d`).
2. Lancer un émulateur Android (l'adresse `10.0.2.2` désigne le PC depuis l'émulateur).
3. `flutter pub get` puis `flutter run`.

Sur un téléphone branché en USB : `adb reverse tcp:8080 tcp:8080` et `adb reverse tcp:8081 tcp:8081`,
puis `flutter run --dart-define=API_BASE_URL=http://localhost:8080/api/v1 --dart-define=KEYCLOAK_BASE_URL=http://localhost:8081`.

La configuration (URL de l'API, Keycloak, realm, client) est centralisée dans `lib/config.dart`.

## Structure
- `lib/screens/` : écrans · `lib/services/` : API, authentification, mode passager/conducteur
- `lib/widgets/` : composants et libellés partagés · `test/` : tests unitaires

## Qualité
- `flutter analyze` et `flutter test` sont lancés automatiquement par GitHub Actions
  (`.github/workflows/ci.yml`) à chaque push et pull request.
- Interface en français ; montants en FCFA ; téléphones au format +221.
