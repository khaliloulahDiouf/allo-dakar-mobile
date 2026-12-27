import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart' show MediaType;
import '../config.dart';
import 'auth_service.dart';

class ApiException implements Exception {
  final int status;
  final String message;
  ApiException(this.status, this.message);
  @override
  String toString() => message;
}

/// Une page de résultats de recherche de trajets (pagination côté serveur).
class TripSearchPage {
  final List<dynamic> items;
  final int totalElements;
  final int totalPages;
  const TripSearchPage(this.items, this.totalElements, this.totalPages);
}

/// Client de l'API AndeTukki (contrat issu de /v3/api-docs).
/// Toutes les réponses sont enveloppées : { success, message, data }.
/// Les listes paginées ont `data` = tableau et `pagination` à part.
class ApiService {
  static final http.Client _client = http.Client();
  static const _timeout = Duration(seconds: 25); // réseaux mobiles parfois lents
  static const Map<String, dynamic> _bigPage = {'size': 50};

  static Future<http.Response> _send(String method, String path,
      Map<String, dynamic>? query, Object? body, String? token,
      {bool retry = true}) async {
    final params = <String, String>{
      for (final e in (query ?? const <String, dynamic>{}).entries)
        if (e.value != null && '${e.value}'.isNotEmpty) e.key: '${e.value}',
    };
    var uri = Uri.parse('${AppConfig.apiBase}$path');
    if (params.isNotEmpty) uri = uri.replace(queryParameters: params);
    final headers = <String, String>{
      'Accept': 'application/json',
      if (body != null) 'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
    final encoded = body == null ? null : jsonEncode(body);
    try {
      switch (method) {
        case 'GET':
          return await _client.get(uri, headers: headers).timeout(_timeout);
        case 'POST':
          return await _client
              .post(uri, headers: headers, body: encoded)
              .timeout(_timeout);
        case 'PUT':
          return await _client
              .put(uri, headers: headers, body: encoded)
              .timeout(_timeout);
        case 'PATCH':
          return await _client
              .patch(uri, headers: headers, body: encoded)
              .timeout(_timeout);
        case 'DELETE':
          return await _client.delete(uri, headers: headers).timeout(_timeout);
      }
    } catch (_) {
      // Une seule nouvelle tentative pour les lectures (coupures brèves du réseau mobile).
      if (method == 'GET' && retry) {
        // Courte pause : un signal faible revient souvent après une seconde.
        await Future.delayed(const Duration(milliseconds: 800));
        return _send(method, path, query, body, token, retry: false);
      }
      throw ApiException(0,
          'Serveur injoignable. Vérifiez votre connexion internet (et que le backend est démarré).');
    }
    throw ArgumentError('Méthode HTTP inconnue : $method');
  }

  /// [full] : renvoie l'enveloppe complète (avec `pagination`) au lieu du seul champ `data`.
  static dynamic _decode(http.Response r, {bool full = false}) {
    dynamic decoded;
    try {
      decoded = jsonDecode(utf8.decode(r.bodyBytes));
    } catch (_) {
      decoded = null;
    }
    final ok = r.statusCode >= 200 && r.statusCode < 300;
    if (!ok) {
      var msg = decoded is Map
          ? '${decoded['message'] ?? decoded['error'] ?? ''}'
          : '';
      if (msg.isEmpty) {
        msg = switch (r.statusCode) {
          401 => 'Session expirée. Veuillez vous reconnecter.',
          403 => 'Accès refusé : rôle ou vérification conducteur requis.',
          404 => 'Ressource introuvable.',
          _ => 'Requête refusée (${r.statusCode}).',
        };
      }
      throw ApiException(r.statusCode, msg);
    }
    if (decoded is Map && decoded['success'] == false) {
      throw ApiException(r.statusCode, '${decoded['message'] ?? 'Erreur'}');
    }
    if (full) return decoded;
    return decoded is Map && decoded.containsKey('data')
        ? decoded['data']
        : decoded;
  }

  static Future<dynamic> request(String method, String path,
      {Map<String, dynamic>? query,
      Object? body,
      bool authenticated = true,
      bool optionalAuth = false,
      bool full = false}) async {
    String? token;
    if (authenticated || optionalAuth) {
      token = await AuthService.validAccessToken();
      if (token == null && authenticated) {
        if (AuthService.refreshRejected) await AuthService.expireSession();
        throw ApiException(401, 'Session expirée. Veuillez vous reconnecter.');
      }
    }
    var response = await _send(method, path, query, body, token);
    if (response.statusCode == 401 && token != null) {
      final fresh = await AuthService.refresh();
      if (fresh != null) {
        response = await _send(method, path, query, body, fresh);
      } else if (AuthService.refreshRejected) {
        await AuthService.expireSession();
      }
    }
    return _decode(response, full: full);
  }

  static List<dynamic> _list(dynamic x) =>
      x is List ? List<dynamic>.from(x) : <dynamic>[];
  static Map<String, dynamic> _map(dynamic x) =>
      x is Map ? Map<String, dynamic>.from(x) : <String, dynamic>{};

  // --- Utilisateur ---
  static Future<Map<String, dynamic>> profile() async =>
      _map(await request('GET', '/users/me'));
  static Future<Map<String, dynamic>> updateProfile(
          Map<String, dynamic> body) async =>
      _map(await request('PATCH', '/users/me', body: body));

  // --- Trajets (recherche et détail publics) ---
  static Future<List<dynamic>> searchTrips(Map<String, dynamic> filters) async =>
      _list(await request('GET', '/trips/search',
          query: {...filters, ..._bigPage}, authenticated: false));

  /// Recherche filtrée et paginée par le serveur (villes, date, prix, places, tri, sens inverse).
  static Future<TripSearchPage> searchTripsPage(Map<String, dynamic> filters,
      {int page = 0, int size = 20}) async {
    final r = _map(await request('GET', '/trips/search',
        query: {...filters, 'page': page, 'size': size},
        authenticated: false,
        full: true));
    final meta = _map(r['pagination']);
    return TripSearchPage(
      _list(r['data']),
      (meta['totalElements'] as num?)?.toInt() ?? 0,
      (meta['totalPages'] as num?)?.toInt() ?? 0,
    );
  }

  static Future<Map<String, dynamic>> trip(String id) async =>
      _map(await request('GET', '/trips/$id', authenticated: false));

  // --- Réservations ---
  static Future<Map<String, dynamic>> book(String tripId, int seats) async =>
      _map(await request('POST', '/bookings',
          body: {'tripId': tripId, 'numberOfSeats': seats}));
  static Future<List<dynamic>> myBookings() async =>
      _list(await request('GET', '/bookings/me', query: _bigPage));
  static Future<List<dynamic>> receivedBookings() async =>
      _list(await request('GET', '/bookings/received', query: _bigPage));
  static Future<Map<String, dynamic>> cancelBooking(
          String id, String reason) async =>
      _map(await request('POST', '/bookings/$id/cancel',
          body: {'reason': reason}));

  // --- Service client ---
  static Future<void> sendSupportMessage(String message) async {
    await request('POST', '/support/messages', body: {'message': message});
  }

  /// Échange avec le service client : mes messages et les réponses de l'équipe, du plus ancien au plus récent.
  static Future<List<dynamic>> mySupportMessages() async =>
      _list(await request('GET', '/support/messages/me', query: _bigPage));

  // --- Paiements ---
  /// [feePaymentMethod] (WAVE ou ORANGE_MONEY) : pour une réservation payée en espèces,
  /// moyen en ligne des frais de réservation (le prix du trajet se règle au conducteur).
  static Future<Map<String, dynamic>> pay(String bookingId, String method,
          {String? feePaymentMethod}) async =>
      _map(await request('POST', '/payments', body: {
        'bookingId': bookingId,
        'paymentMethod': method,
        if (feePaymentMethod != null) 'feePaymentMethod': feePaymentMethod,
      }));
  /// Moyens de paiement réellement proposés par le serveur (Wave, Orange Money… selon sa configuration).
  /// Avec [bookingId] : seulement ceux que le conducteur accepte pour ce trajet (espèces comprises).
  static Future<List<String>> paymentMethodCodes({String? bookingId}) async => [
        for (final m in _list(await request('GET', '/payments/methods',
            query: bookingId == null ? null : {'bookingId': bookingId})))
          '$m'
      ];
  static Future<List<dynamic>> myPayments() async =>
      _list(await request('GET', '/payments/me', query: _bigPage));
  static Future<Map<String, dynamic>> payment(String id) async =>
      _map(await request('GET', '/payments/$id'));

  // --- Conducteur ---
  static Future<Map<String, dynamic>> driverProfile() async =>
      _map(await request('GET', '/drivers/me'));
  static Future<List<dynamic>> vehicles() async =>
      _list(await request('GET', '/drivers/me/vehicles'));
  static Future<Map<String, dynamic>> addVehicle(
          Map<String, dynamic> body) async =>
      _map(await request('POST', '/drivers/me/vehicles', body: body));
  static Future<List<dynamic>> driverTrips() async =>
      _list(await request('GET', '/drivers/me/trips', query: _bigPage));
  static Future<Map<String, dynamic>> createTrip(
          Map<String, dynamic> body) async =>
      _map(await request('POST', '/trips', body: body));
  static Future<Map<String, dynamic>> publishTrip(String id) async =>
      _map(await request('POST', '/trips/$id/publish'));
  static Future<Map<String, dynamic>> cancelTrip(
          String id, String reason) async =>
      _map(await request('POST', '/trips/$id/cancel',
          body: {'reason': reason}));

  /// L'API attend l'URL d'un document déjà hébergé, pas un fichier.
  /// Envoi du permis et de la carte grise en fichiers (multipart), comme l'exige le serveur.
  /// Formats acceptés : PDF, JPG, PNG, 10 Mo maximum par fichier.
  // Le serveur contrôle le type déclaré de chaque fichier (PDF, JPG, PNG) ; sans type explicite,
  // le paquet http envoie application/octet-stream et le fichier est refusé.
  static MediaType _mediaTypeOf(String path) {
    final p = path.toLowerCase();
    if (p.endsWith('.pdf')) return MediaType('application', 'pdf');
    if (p.endsWith('.png')) return MediaType('image', 'png');
    return MediaType('image', 'jpeg');
  }

  static Future<void> submitVerificationFiles({
    required String licensePath,
    required String registrationPath,
    String? licenseNumber,
    String? registrationNumber,
  }) async {
    Future<http.Response> send(String token) async {
      final req = http.MultipartRequest(
          'POST', Uri.parse('${AppConfig.apiBase}/drivers/me/verification'))
        ..headers['Authorization'] = 'Bearer $token'
        ..headers['Accept'] = 'application/json'
        ..files.add(await http.MultipartFile.fromPath('drivingLicense', licensePath,
            contentType: _mediaTypeOf(licensePath)))
        ..files.add(await http.MultipartFile.fromPath(
            'vehicleRegistration', registrationPath,
            contentType: _mediaTypeOf(registrationPath)));
      if (licenseNumber != null && licenseNumber.isNotEmpty) {
        req.fields['drivingLicenseNumber'] = licenseNumber;
      }
      if (registrationNumber != null && registrationNumber.isNotEmpty) {
        req.fields['vehicleRegistrationNumber'] = registrationNumber;
      }
      final streamed = await _client.send(req).timeout(const Duration(seconds: 90));
      return http.Response.fromStream(streamed);
    }

    final token = await AuthService.validAccessToken();
    if (token == null) {
      if (AuthService.refreshRejected) await AuthService.expireSession();
      throw ApiException(401, 'Session expirée. Veuillez vous reconnecter.');
    }
    try {
      var response = await send(token);
      if (response.statusCode == 401) {
        final fresh = await AuthService.refresh();
        if (fresh != null) {
          response = await send(fresh);
        } else if (AuthService.refreshRejected) {
          await AuthService.expireSession();
        }
      }
      _decode(response);
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException(0,
          'Envoi impossible. Vérifiez votre connexion et la taille des fichiers (10 Mo maximum).');
    }
  }

  /// Le conducteur termine son trajet (après l'heure de départ) : ouvre les avis.
  static Future<Map<String, dynamic>> completeTrip(String id) async =>
      _map(await request('POST', '/trips/$id/complete'));

  /// Frais de réservation et politique d'annulation (public).
  static Future<Map<String, dynamic>> pricing() async =>
      _map(await request('GET', '/pricing', authenticated: false));

  // --- Notifications ---
  static Future<List<dynamic>> notifications() async =>
      _list(await request('GET', '/notifications/me', query: _bigPage));
  static Future<void> markRead(String id) async {
    await request('POST', '/notifications/$id/read');
  }

  // --- Photo de profil ---
  static final Map<String, Future<Uint8List?>> _photoCache = {};

  /// Octets de la photo d'un utilisateur (null si absente ou illisible). La version sert de
  /// clé de cache : une nouvelle photo change la version, donc l'ancienne n'est plus servie.
  static Future<Uint8List?> userPhoto(String userId, Object version) {
    final key = '$userId:$version';
    return _photoCache.putIfAbsent(key, () async {
      try {
        final token = await AuthService.validAccessToken();
        if (token == null) return null;
        final r = await _send('GET', '/users/$userId/photo', {'v': version}, null, token);
        if (r.statusCode != 200 || r.bodyBytes.isEmpty) return null;
        return r.bodyBytes;
      } catch (_) {
        return null;
      }
    }).then((bytes) {
      if (bytes == null) _photoCache.remove(key); // on réessaiera plus tard
      return bytes;
    });
  }

  /// Envoie une nouvelle photo de profil (JPEG, PNG ou WebP, 2 Mo maximum) ; renvoie le profil à jour.
  static Future<Map<String, dynamic>> uploadPhoto(String path) async {
    Future<http.Response> send(String token) async {
      final req = http.MultipartRequest('PUT', Uri.parse('${AppConfig.apiBase}/users/me/photo'))
        ..headers['Authorization'] = 'Bearer $token'
        ..headers['Accept'] = 'application/json'
        ..files.add(await http.MultipartFile.fromPath('file', path,
            contentType: _mediaTypeOf(path)));
      final streamed = await _client.send(req).timeout(const Duration(seconds: 60));
      return http.Response.fromStream(streamed);
    }

    final token = await AuthService.validAccessToken();
    if (token == null) {
      throw ApiException(401, 'Session expirée. Veuillez vous reconnecter.');
    }
    try {
      var response = await send(token);
      if (response.statusCode == 401) {
        final fresh = await AuthService.refresh();
        if (fresh != null) response = await send(fresh);
      }
      return _map(_decode(response));
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException(0, 'Envoi impossible. Vérifiez votre connexion et réessayez.');
    }
  }

  /// Supprime mon compte et efface mes données personnelles (irréversible ; refusé tant que des réservations,
  /// trajets ou remboursements sont en cours).
  static Future<void> deleteAccount() async {
    await request('DELETE', '/users/me');
  }

  static Future<Map<String, dynamic>> removePhoto() async =>
      _map(await request('DELETE', '/users/me/photo'));

  // --- Avis et signalements ---
  static Future<List<dynamic>> userReviews(String userId) async =>
      _list(await request('GET', '/users/$userId/reviews',
          query: _bigPage, authenticated: false, optionalAuth: true));
  /// Avis que j'ai rédigés (sert à masquer « Laisser un avis » une fois l'avis envoyé).
  static Future<List<dynamic>> myReviews() async =>
      _list(await request('GET', '/reviews/me', query: _bigPage));
  static Future<Map<String, dynamic>> createReview(
          Map<String, dynamic> body) async =>
      _map(await request('POST', '/reviews', body: body));
  static Future<Map<String, dynamic>> createReport(
          Map<String, dynamic> body) async =>
      _map(await request('POST', '/reports', body: body));

  // --- Compléments conducteur ---
  static Future<Map<String, dynamic>> updateTrip(
          String id, Map<String, dynamic> body) async =>
      _map(await request('PUT', '/trips/$id', body: body));
  static Future<Map<String, dynamic>> updateVehicle(
          String id, Map<String, dynamic> body) async =>
      _map(await request('PUT', '/drivers/me/vehicles/$id', body: body));
  static Future<void> deleteVehicle(String id) async {
    await request('DELETE', '/drivers/me/vehicles/$id');
  }

  static Future<Map<String, dynamic>> updateDriverProfile(
          Map<String, dynamic> body) async =>
      _map(await request('PUT', '/drivers/me', body: body));
  static Future<Map<String, dynamic>> driverPublic(String id) async => _map(
      await request('GET', '/drivers/$id',
          authenticated: false, optionalAuth: true));

  /// `TripResponse.driverId` peut être un id de profil conducteur ou d'utilisateur ;
  /// on tente de résoudre l'id utilisateur via /drivers/{id}, sinon on garde l'id.
  static Future<String> driverUserId(String driverId) async {
    try {
      final p = await driverPublic(driverId);
      final u = p['userId'];
      return u != null ? '$u' : driverId;
    } catch (_) {
      return driverId;
    }
  }

  // --- Avis (modification / suppression) ---
  static Future<Map<String, dynamic>> updateReview(
          String id, Map<String, dynamic> body) async =>
      _map(await request('PUT', '/reviews/$id', body: body));
  static Future<void> deleteReview(String id) async {
    await request('DELETE', '/reviews/$id');
  }

  // --- Litiges et signalements ---
  static Future<List<dynamic>> myDisputes() async =>
      _list(await request('GET', '/disputes/me', query: _bigPage));
  static Future<Map<String, dynamic>> createDispute(
          Map<String, dynamic> body) async =>
      _map(await request('POST', '/disputes', body: body));
  static Future<List<dynamic>> myReports() async =>
      _list(await request('GET', '/reports/me', query: _bigPage));
}
