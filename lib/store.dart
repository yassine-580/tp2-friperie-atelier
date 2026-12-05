import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

typedef Json = Map<String, dynamic>;

class StoreException implements Exception {
  const StoreException(this.message);
  final String message;
}

enum AccountRole {
  client,
  seller;

  static AccountRole fromJson(Object? value) => switch (value) {
    'client' => AccountRole.client,
    'seller' => AccountRole.seller,
    _ => throw const StoreException('Le rôle du compte est invalide.'),
  };
}

class Product {
  Product.fromJson(Json json, Uri origin)
    : id = json['id'] as int,
      title = json['title'] as String,
      category = json['category'] as String,
      size = json['size'] as String,
      brand = json['brand'] as String,
      priceCents = json['priceCents'] as int,
      stock = json['stock'] as int? ?? 1,
      image = origin.resolve(json['imageUrl'] as String);

  final int id;
  final String title, category, size, brand;
  final int priceCents, stock;
  final Uri image;

  Product copyWith({String? size}) => Product._(
    id: id,
    title: title,
    category: category,
    size: size ?? this.size,
    brand: brand,
    priceCents: priceCents,
    stock: stock,
    image: image,
  );

  Product._({
    required this.id,
    required this.title,
    required this.category,
    required this.size,
    required this.brand,
    required this.priceCents,
    required this.stock,
    required this.image,
  });
}

String formatPrice(int cents) {
  final rest = cents % 100;
  final amount = cents ~/ 100;
  final decimals = rest.toString().padLeft(2, '0');
  return rest == 0 ? '$amount DH' : '$amount,$decimals DH';
}

class StoreApi {
  StoreApi({http.Client? client, Uri? origin})
    : _client = client ?? http.Client(),
      _origin = origin ?? _defaultOrigin;

  static Uri get _defaultOrigin {
    const configured = String.fromEnvironment('API_ORIGIN');
    if (configured.isNotEmpty) return Uri.parse(configured);
    if (Uri.base.port == 8765) return Uri.base;
    return Uri.parse('http://127.0.0.1:8765');
  }

  final http.Client _client;
  final Uri _origin;
  String? _token;

  bool get connected => _token != null;

  Future<http.Response> _sendRequest(String method, String path, Json? body) {
    final request = http.Request(method, _origin.resolve('/api/$path'));
    if (_token case final token?) {
      request.headers['Authorization'] = 'Bearer $token';
    }
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }
    return _client.send(request).then(http.Response.fromStream);
  }

  Future<Json> _send(String method, String path, [Json? body]) async {
    try {
      final response = await _sendRequest(
        method,
        path,
        body,
      ).timeout(const Duration(seconds: 15));
      final result = jsonDecode(utf8.decode(response.bodyBytes)) as Json;
      if (response.statusCode >= 400) {
        throw StoreException(
          result['error'] as String? ?? 'Opération impossible.',
        );
      }
      return result;
    } on http.ClientException {
      throw const StoreException(
        'Serveur indisponible. Lancez python server/app.py.',
      );
    } on TimeoutException {
      throw const StoreException('Le serveur a mis trop de temps à répondre.');
    } on FormatException {
      throw const StoreException('La réponse du serveur est invalide.');
    }
  }

  Future<void> register(String login, String password) async {
    await _send('POST', 'register', {'login': login, 'password': password});
  }

  Future<AccountRole> login(String login, String password) async {
    final result = await _send('POST', 'login', {
      'login': login,
      'password': password,
    });
    final role = AccountRole.fromJson(result['role']);
    _token = result['token'] as String;
    return role;
  }

  Future<void> logout() async {
    try {
      await _send('POST', 'logout');
    } finally {
      _token = null;
    }
  }

  Future<List<Product>> catalogue() async {
    final result = await _send('GET', 'products');
    return _products(result);
  }

  Future<({List<Product> items, int total})> cart() async {
    final result = await _send('GET', 'cart');
    return (items: _products(result), total: result['totalCents'] as int);
  }

  List<Product> _products(Json result) => (result['items'] as List<dynamic>)
      .map((item) => Product.fromJson(item as Json, _origin))
      .toList();

  Future<void> addToCart(
    Product product, {
    required String selectedSize,
  }) async {
    await _send(
      'PUT',
      'cart/${product.id}/${Uri.encodeComponent(selectedSize)}',
    );
  }

  Future<void> removeFromCart(Product product) async {
    await _send('DELETE', 'cart/${product.id}');
  }

  Future<List<Product>> favorites() async {
    return _products(await _send('GET', 'favorites'));
  }

  Future<void> saveFavorite(Product product, {required bool selected}) async {
    await _send(selected ? 'PUT' : 'DELETE', 'favorites/${product.id}');
  }

  Future<void> updateInventory(int id, Json fields) async {
    await _send('PUT', 'seller/products/$id', fields);
  }

  Future<List<Json>> sellerOrders() async {
    final result = await _send('GET', 'seller/orders');
    return (result['items'] as List).cast<Json>();
  }

  Future<void> updateOrderStatus(int id, String status) async {
    await _send('PUT', 'seller/orders/$id', {'status': status});
  }

  Future<Json> sellerDashboard({int days = 7}) =>
      _send('GET', 'seller/dashboard/$days');

  Future<Json> checkout(String payment) =>
      _send('POST', 'orders', {'payment': payment});

  Future<List<Json>> orders() async {
    final result = await _send('GET', 'orders');
    return (result['items'] as List).cast<Json>();
  }

  Future<Json> profile() => _send('GET', 'profile');

  Future<void> saveProfile(Json fields) async {
    await _send('PUT', 'profile', fields);
  }

  Future<String> classify(String sample) async {
    final result = await _send('POST', 'classify', {'sample': sample});
    return result['category'] as String;
  }

  Future<void> publish(Json fields) async {
    await _send('POST', 'products', fields);
  }

  void close() => _client.close();
}

class StoreSession extends ChangeNotifier {
  StoreSession(this.api);
  final StoreApi api;
  final _favorites = <int, Product>{};
  final _pendingFavorites = <int>{};
  int _sessionVersion = 0;
  AccountRole? _role;
  bool _favoritesReady = false;
  bool _favoritesLoading = false;
  String? _favoritesError;

  bool get connected => api.connected;
  AccountRole? get role => _role;
  bool get favoritesLoading => _favoritesLoading;
  String? get favoritesError => _favoritesError;
  Iterable<Product> get favorites => _favorites.values;

  bool isFavorite(Product product) => _favorites.containsKey(product.id);

  bool canToggleFavorite(Product product) =>
      _role == AccountRole.client &&
      _favoritesReady &&
      !_pendingFavorites.contains(product.id);

  Future<void> login(String login, String password) async {
    final version = _sessionVersion;
    final role = await api.login(login, password);
    if (version != _sessionVersion) return;
    _role = role;
    notifyListeners();
    if (role == AccountRole.client) unawaited(loadFavorites());
  }

  Future<void> loadFavorites() async {
    if (_favoritesLoading || _favoritesReady || !connected) return;
    final version = _sessionVersion;
    _favoritesLoading = true;
    _favoritesError = null;
    notifyListeners();
    try {
      final products = await api.favorites();
      if (version != _sessionVersion) return;
      _favorites.addEntries(
        products.map((product) => MapEntry(product.id, product)),
      );
      _favoritesReady = true;
    } on StoreException catch (error) {
      if (version == _sessionVersion) _favoritesError = error.message;
    } finally {
      if (version == _sessionVersion) {
        _favoritesLoading = false;
        notifyListeners();
      }
    }
  }

  Future<void> toggleFavorite(Product product) async {
    if (!canToggleFavorite(product)) return;
    final version = _sessionVersion;
    final selected = !isFavorite(product);
    _pendingFavorites.add(product.id);
    notifyListeners();
    try {
      await api.saveFavorite(product, selected: selected);
      if (version != _sessionVersion) return;
      if (selected) {
        _favorites[product.id] = product;
      } else {
        _favorites.remove(product.id);
      }
    } finally {
      if (version == _sessionVersion) {
        _pendingFavorites.remove(product.id);
        notifyListeners();
      }
    }
  }

  Future<void> logout() async {
    _sessionVersion++;
    _favoritesReady = false;
    try {
      await api.logout();
    } on StoreException {
      // The local session is cleared even when the server is unreachable.
    } finally {
      _role = null;
      _favorites.clear();
      _pendingFavorites.clear();
      _favoritesLoading = false;
      _favoritesError = null;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _sessionVersion++;
    api.close();
    super.dispose();
  }
}
