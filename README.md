# Allo Dakar — application Flutter (v2, passagers et conducteurs)

Corrigée à partir du contrat réel `GET /v3/api-docs` (Allo Dakar API v1).
**Non compilée ni exécutée ici** (pas de SDK Flutter) : lancez `flutter pub get`,
`flutter analyze` puis `flutter test` et corrigez ce qui remonte.

## Démarrage (Windows / PowerShell)
1. `flutter create --org sn.allodakar allo_dakar` dans un dossier vide.
2. Copier `pubspec.yaml`, `lib/` et `test/` de cette archive dans ce projet.
3. Appliquer `android/APP_MANIFEST_INSTRUCTIONS.md`.
4. Backend : `docker compose up -d` (dépôt allo-dakar-backend).
5. Émulateur lancé : `adb reverse tcp:8080 tcp:8080` et `adb reverse tcp:8081 tcp:8081`.
6. `flutter pub get` puis `flutter run`.

L'app utilise `localhost` (donc l'issuer des tokens reste `http://localhost:8081/...`,
ce que le backend attend). Pour changer :
`--dart-define=API_BASE_URL=... --dart-define=KEYCLOAK_BASE_URL=...`

## Corrections par rapport à la version précédente
Authentification
- Rafraîchissement automatique du token (avant expiration et sur 401, avec 1 nouvel essai).
- `signedIn` vérifie l'expiration du JWT.
- Connexion avec `prompt=login` : on peut changer de compte après déconnexion.

Écarts avec l'API corrigés
- Supprimés (n'existent pas dans l'API) : `/pricing`, `/payments/methods`,
  `/support/*`, `/reviews/me`, `/trips/{id}/complete`, `/trips/{id}/passengers`.
- Moyens de paiement : liste fixe de l'enum (MOBILE_MONEY, CARD, CASH, BANK_TRANSFER, OTHER).
- Paiement : la réponse n'a pas de `checkoutUrl` ; l'app affiche le statut et
  permet de l'actualiser (`GET /payments/{id}`).
- Trajets conducteur : seulement Publier / Annuler, selon le statut.
- Justificatifs : l'API attend `documentType` + `documentUrl` (JSON), pas un fichier.
- « Assistance » remplacée par « Signaler un problème » (`POST /reports`).
- Création de trajet : ajout adresses, heure via sélecteur, consignes.
- Paquets `url_launcher` et `file_picker` retirés.

Qualité
- Plus de requêtes relancées à chaque `setState` ; listes avec « tirer pour actualiser ».
- Statuts traduits en français, confirmations avant annulation, garde de connexion dans le menu.

## À vérifier au premier lancement
- `departureTime` : le contrat le décrit comme objet `{hour, minute...}` alors que
  l'app envoie/lit `"HH:mm"`. Jackson renvoie en général une chaîne ; si la
  création de trajet échoue sur l'heure, il faudra adapter.
- `TripResponse.driverId` : profil conducteur ou utilisateur ? L'app tente `GET /drivers/{id}`
  pour obtenir `userId`, et utilise `driverId` tel quel si l'appel échoue. Si la création
  d'avis répond « utilisateur introuvable », c'est ici qu'il faut regarder.
- Comment un utilisateur obtient-il le rôle DRIVER ? (voir `keycloak/realm-export.json`).
  Sans ce rôle, l'Espace conducteur renverra 403.
- Taille de page : l'app demande `size=50` ; pagination au-delà non gérée.

## Ajouts de la v2
- Avis : profil public du conducteur (note, avis reçus) depuis la fiche trajet ;
  « Laisser un avis » sur une réservation terminée ; modifier/supprimer ses propres avis.
- Litiges (`/disputes`) : liste, ouverture depuis une réservation ou le menu.
- Signalements : liste (`/reports/me`) et formulaire.
- Véhicules : liste, modification, suppression (statut actif/inactif/maintenance).
- Trajets : modification (brouillon ou publié) ; permis de conduire (`PUT /drivers/me`).

## Hors périmètre actuel
Administration et service client (routes `/admin` et `/customer-service`),
envoi réel de fichiers (l'API n'a pas de route d'upload), carte, notifications push.
