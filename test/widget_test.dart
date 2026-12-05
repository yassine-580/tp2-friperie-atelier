import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tp2_friperie_atelier/main.dart';
import 'package:tp2_friperie_atelier/store.dart';
import 'package:material_ui/material_ui.dart';

http.Response response(Map<String, dynamic> json, [int status = 200]) {
  return http.Response.bytes(
    utf8.encode(jsonEncode(json)),
    status,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );
}

Future<void> revealProduct(WidgetTester tester) async {
  final product = find.text('T-shirt écru');
  await tester.scrollUntilVisible(
    product,
    200,
    scrollable: find
        .descendant(
          of: find.byType(CustomScrollView),
          matching: find.byType(Scrollable),
        )
        .first,
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'La connexion masque le mot de passe et valide les champs vides',
    (tester) async {
      final api = StoreApi(
        client: MockClient(
          (_) async => throw StateError('Unexpected HTTP call'),
        ),
      );
      await tester.pumpWidget(MyApp(api: api));

      final password = tester.widget<EditableText>(
        find.byType(EditableText).last,
      );
      expect(password.obscureText, isTrue);

      await tester.tap(find.text('Se connecter'));
      await tester.pumpAndSettle();

      expect(find.text('Saisissez votre login.'), findsOneWidget);
      expect(find.text('Saisissez votre mot de passe.'), findsOneWidget);
    },
  );

  testWidgets(
    'Le cœur reste synchronisé entre la fiche, le catalogue et les favoris',
    (tester) async {
      const product = {
        'id': 1,
        'title': 'T-shirt écru',
        'category': 'Haut',
        'size': 'M',
        'brand': 'Atelier',
        'priceCents': 14900,
        'stock': 1,
        'imageUrl': '/api/images/1',
      };
      var saved = false;
      final api = StoreApi(
        client: MockClient((request) async {
          if (request.url.path.endsWith('/login')) {
            expect(jsonDecode(request.body), {
              'login': 'yassine',
              'password': 'Atelier2026!',
            });
            return response({'token': 'client-token', 'role': 'client'});
          }
          expect(request.headers['Authorization'], 'Bearer client-token');
          switch (request.url.path) {
            case '/api/products':
              return response({
                'items': [product],
              });
            case '/api/favorites':
              return response({
                'items': [if (saved) product],
              });
            case '/api/favorites/1':
              expect(request.method, saved ? 'DELETE' : 'PUT');
              saved = request.method == 'PUT';
              return response({});
            default:
              throw StateError('Unexpected HTTP call');
          }
        }),
      );
      await tester.pumpWidget(MyApp(api: api));

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.first, 'yassine');
      await tester.enterText(fields.last, 'Atelier2026!');
      await tester.tap(find.text('Se connecter'));
      await tester.pumpAndSettle();

      expect(find.text('Découvrir les 1 articles'), findsOneWidget);
      expect(find.text('Acheter'), findsOneWidget);
      expect(find.text('Favoris'), findsOneWidget);
      expect(find.text('Panier'), findsOneWidget);
      expect(find.text('Profil'), findsOneWidget);

      await revealProduct(tester);
      await tester.tap(find.text('T-shirt écru'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Ajouter aux favoris'));
      await tester.pumpAndSettle();
      expect(saved, isTrue);
      expect(find.byTooltip('Retirer des favoris'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await revealProduct(tester);
      expect(find.byTooltip('Retirer des favoris'), findsOneWidget);

      await tester.tap(find.text('Favoris'));
      await tester.pumpAndSettle();
      expect(find.text('T-shirt écru'), findsOneWidget);
      await tester.ensureVisible(find.byTooltip('Retirer des favoris'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Retirer des favoris'));
      await tester.pumpAndSettle();
      expect(saved, isFalse);
      expect(find.text('T-shirt écru'), findsNothing);

      await tester.tap(find.text('Acheter'));
      await tester.pumpAndSettle();
      await revealProduct(tester);
      expect(find.byTooltip('Ajouter aux favoris'), findsOneWidget);
    },
  );

  testWidgets(
    'La taille réelle est envoyée au panier et la commande est enregistrée',
    (tester) async {
      const product = {
        'id': 1,
        'title': 'T-shirt écru',
        'category': 'Haut',
        'size': 'M',
        'brand': 'Atelier',
        'priceCents': 14900,
        'stock': 1,
        'imageUrl': '/api/images/1',
      };
      var inCart = false;
      var ordered = false;
      final api = StoreApi(
        client: MockClient((request) async {
          if (request.url.path.endsWith('/login')) {
            return response({'token': 'client-token', 'role': 'client'});
          }
          if (request.url.path == '/api/products') {
            return response({
              'items': [product],
            });
          }
          if (request.url.path == '/api/favorites') {
            return response({'items': []});
          }
          if (request.url.path == '/api/cart') {
            return response({
              'items': [if (inCart) product],
              'totalCents': inCart ? 14900 : 0,
            });
          }
          if (request.url.path == '/api/cart/1/M') {
            expect(request.method, 'PUT');
            inCart = true;
            return response({});
          }
          if (request.url.path == '/api/orders' && request.method == 'POST') {
            expect(inCart, isTrue);
            expect(jsonDecode(request.body), {'payment': 'card'});
            ordered = true;
            inCart = false;
            return response({'id': 1}, 201);
          }
          if (request.url.path == '/api/cart/1') {
            expect(request.method, 'DELETE');
            inCart = false;
            return response({});
          }
          throw StateError('Unexpected HTTP call: ${request.url.path}');
        }),
      );
      await tester.pumpWidget(MyApp(api: api));

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.first, 'yassine');
      await tester.enterText(fields.last, 'Atelier2026!');
      await tester.tap(find.text('Se connecter'));
      await tester.pumpAndSettle();

      await revealProduct(tester);
      await tester.tap(find.text('T-shirt écru'));
      await tester.pumpAndSettle();
      expect(find.text('Taille disponible : M'), findsOneWidget);
      expect(find.text('XL'), findsNothing);
      await tester.tap(find.text('Ajouter au panier'));
      await tester.pumpAndSettle();

      expect(find.text('Vêtement ajouté au panier.'), findsOneWidget);
      expect(find.text('T-shirt écru'), findsOneWidget);
      expect(find.text('Taille M'), findsOneWidget);

      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Valider la commande'));
      await tester.pumpAndSettle();
      expect(find.text('Choisir le mode de paiement'), findsOneWidget);
      expect(find.text('Carte bancaire (simulation)'), findsOneWidget);
      expect(find.text('Paiement à la livraison'), findsOneWidget);

      await tester.tap(find.text('Carte bancaire (simulation)'));
      await tester.tap(find.text('Continuer'));
      await tester.pumpAndSettle();
      expect(ordered, isTrue);
      expect(inCart, isFalse);
      expect(find.text('Commande #1 enregistrée.'), findsOneWidget);
      expect(find.text('Votre panier est vide.'), findsOneWidget);
    },
  );

  testWidgets('Le vendeur peut ajouter un vêtement mais pas acheter', (
    tester,
  ) async {
    const product = {
      'id': 1,
      'title': 'T-shirt écru',
      'category': 'Haut',
      'size': 'M',
      'brand': 'Atelier',
      'priceCents': 14900,
      'stock': 1,
      'imageUrl': '/api/images/1',
    };
    final api = StoreApi(
      client: MockClient((request) async {
        if (request.url.path.endsWith('/login')) {
          expect(jsonDecode(request.body), {
            'login': 'demo',
            'password': 'Demo2026!',
          });
          return response({'token': 'seller-token', 'role': 'seller'});
        }
        expect(request.headers['Authorization'], 'Bearer seller-token');
        if (request.url.path == '/api/products') {
          return response({
            'items': [product],
          });
        }
        throw StateError('Unexpected HTTP call: ${request.url.path}');
      }),
    );
    await tester.pumpWidget(MyApp(api: api));

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.first, 'demo');
    await tester.enterText(fields.last, 'Demo2026!');
    await tester.tap(find.text('Se connecter'));
    await tester.pumpAndSettle();

    expect(find.text('Catalogue'), findsOneWidget);
    expect(find.text('Acheter'), findsNothing);
    expect(find.text('Favoris'), findsNothing);
    expect(find.text('Panier'), findsNothing);
    expect(find.byTooltip('Ajouter un vêtement'), findsOneWidget);

    await revealProduct(tester);
    await tester.tap(find.text('T-shirt écru'));
    await tester.pumpAndSettle();
    expect(find.text('Ajouter au panier'), findsNothing);
    expect(find.byTooltip('Ajouter aux favoris'), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Ajouter un vêtement'));
    await tester.pumpAndSettle();
    expect(find.text('Choisir une image'), findsOneWidget);
    expect(find.text('Valider'), findsOneWidget);
  });
}
