# Allo Dakar — application Flutter

Application mobile Flutter « Allo Dakar » pour le Sénégal, connectée à un backend Spring Boot.

## Backend et authentification

- **API REST** : `http://10.0.2.2:8080/api/v1`
- **Keycloak** : `http://10.0.2.2:8081`
  - realm : `allo-dakar`
  - client : `allo-dakar-frontend`
- `10.0.2.2` est l'adresse du PC hôte vue depuis l'émulateur Android.
- Ces valeurs sont centralisées dans [lib/config.dart](lib/config.dart) (`AppConfig`) ; ne pas les dupliquer ailleurs dans le code.

## Règles

- **Ne jamais modifier le backend** (API Spring Boot, Keycloak, leur configuration). Toute adaptation se fait côté application Flutter.
- **Interface en français** : tous les textes visibles par l'utilisateur sont en français.
- **Formats sénégalais** :
  - Montants en **FCFA** (franc CFA, sans décimales, ex. `2 500 FCFA`).
  - Numéros de téléphone au format **+221** (ex. `+221 77 123 45 67`).

## Structure

- [lib/config.dart](lib/config.dart) — configuration (URLs, realm, client OIDC)
- [lib/services/](lib/services/) — accès API, authentification, mode passager/conducteur
- [lib/screens/](lib/screens/) — écrans
- [lib/widgets/](lib/widgets/) — composants UI et libellés partagés
