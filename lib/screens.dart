import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'forms.dart';
import 'seller_dashboard.dart';
import 'products.dart';
import 'store.dart';
import 'ui_components.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _form = GlobalKey<FormState>();
  final _login = TextEditingController();
  final _password = TextEditingController();
  bool _loading = false;
  bool _hidden = true;
  String? _error;

  @override
  void dispose() {
    _login.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_loading || !_form.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await context.read<StoreSession>().login(
        _login.text.trim(),
        _password.text,
      );
    } on StoreException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final form = AutofillGroup(
      child: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Heading(
              'Connexion',
              subtitle: 'Accédez à votre espace pour découvrir le catalogue.',
            ),
            const SizedBox(height: 28),
            TextFormField(
              controller: _login,
              enabled: !_loading,
              autofillHints: const [AutofillHints.username],
              decoration: const InputDecoration(
                labelText: 'Identifiant',
                prefixIcon: Icon(Icons.person_outline),
              ),
              textInputAction: TextInputAction.next,
              validator: (text) =>
                  text!.trim().isEmpty ? 'Saisissez votre login.' : null,
            ),
            gap,
            TextFormField(
              controller: _password,
              enabled: !_loading,
              obscureText: _hidden,
              autofillHints: const [AutofillHints.password],
              decoration: InputDecoration(
                labelText: 'Mot de passe',
                prefixIcon: const Icon(Icons.lock_outline),
                suffixIcon: IconButton(
                  tooltip: _hidden ? 'Afficher' : 'Masquer',
                  onPressed: () => setState(() => _hidden = !_hidden),
                  icon: Icon(
                    _hidden
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                ),
              ),
              onFieldSubmitted: (_) => _submit(),
              validator: (text) =>
                  text!.isEmpty ? 'Saisissez votre mot de passe.' : null,
            ),
            if (_error case final error?) ...[
              gap,
              Semantics(
                liveRegion: true,
                child: Text(
                  error,
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ),
            ],
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _loading ? null : _submit,
              child: Text(_loading ? 'Connexion…' : 'Se connecter'),
            ),
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: _loading
                  ? null
                  : () async {
                      final login = await Navigator.of(context).push<String>(
                        MaterialPageRoute(builder: (_) => const RegisterPage()),
                      );
                      if (!mounted || !context.mounted || login == null) return;
                      _login.text = login;
                      _password.clear();
                      setState(() => _error = null);
                      showMessage(context, 'Compte créé. Connectez-vous.');
                    },
              child: const Text('Créer un compte'),
            ),
          ],
        ),
      ),
    );
    final panel = Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: .88),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: form,
    );

    return Scaffold(
      appBar: AppBar(title: const AtelierWordmark()),
      body: AtelierBackdrop(
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 760;
              return Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: wide ? 920 : 430),
                    child: wide
                        ? Row(
                            children: [
                              Expanded(child: panel),
                              const SizedBox(width: 26),
                              Expanded(
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(28),
                                  child: AspectRatio(
                                    aspectRatio: 1,
                                    child: Image.asset(
                                      'server/catalogue/robe.jpg',
                                      excludeFromSemantics: true,
                                      fit: BoxFit.contain,
                                      errorBuilder: (_, __, ___) => ColoredBox(
                                        color:
                                            theme.colorScheme.primaryContainer,
                                        child: Icon(
                                          Icons.checkroom_outlined,
                                          size: 96,
                                          color: theme.colorScheme.primary,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          )
                        : panel,
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final _form = GlobalKey<FormState>();
  final _login = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  bool _hidden = true;
  String? _error;

  @override
  void dispose() {
    _login.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await context.read<StoreSession>().api.register(
        _login.text.trim(),
        _password.text,
      );
      if (mounted) Navigator.of(context).pop(_login.text.trim());
    } on StoreException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const AtelierWordmark()),
      body: AtelierBackdrop(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Container(
                  padding: const EdgeInsets.all(32),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: colors.outlineVariant),
                  ),
                  child: AutofillGroup(
                    child: Form(
                      key: _form,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'REJOIGNEZ ATELIER',
                            style: TextStyle(
                              color: colors.primary,
                              letterSpacing: 2,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 16),
                          const Heading(
                            'Créer un compte',
                            subtitle: 'Votre espace personnel pour une mode responsable.',
                          ),
                          const SizedBox(height: 28),
                          TextFormField(
                            controller: _login,
                            enabled: !_busy,
                            maxLength: 100,
                            autofillHints: const [AutofillHints.username],
                            decoration: const InputDecoration(
                              labelText: 'Identifiant',
                              prefixIcon: Icon(Icons.person_outline),
                              counterText: '',
                            ),
                            validator: (v) => (v ?? '').trim().length < 3
                                ? 'Au moins 3 caractères.'
                                : null,
                          ),
                          gap,
                          TextFormField(
                            controller: _password,
                            enabled: !_busy,
                            obscureText: _hidden,
                            autofillHints: const [AutofillHints.newPassword],
                            decoration: InputDecoration(
                              labelText: 'Mot de passe',
                              prefixIcon: const Icon(Icons.lock_outline),
                              suffixIcon: IconButton(
                                tooltip: _hidden ? 'Afficher' : 'Masquer',
                                onPressed: () =>
                                    setState(() => _hidden = !_hidden),
                                icon: Icon(
                                  _hidden
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                ),
                              ),
                            ),
                            validator: (v) =>
                                (v ?? '').length < 8 || (v ?? '').length > 128
                                ? 'Entre 8 et 128 caractères.'
                                : null,
                          ),
                          gap,
                          TextFormField(
                            controller: _confirm,
                            enabled: !_busy,
                            obscureText: _hidden,
                            decoration: const InputDecoration(
                              labelText: 'Confirmer le mot de passe',
                              prefixIcon: Icon(Icons.lock_outline),
                            ),
                            validator: (v) => v != _password.text
                                ? 'Les mots de passe ne correspondent pas.'
                                : null,
                            onFieldSubmitted: (_) => _submit(),
                          ),
                          if (_error case final error?) ...[
                            gap,
                            Semantics(
                              liveRegion: true,
                              child: Text(
                                error,
                                style: TextStyle(color: colors.error),
                              ),
                            ),
                          ],
                          const SizedBox(height: 24),
                          FilledButton(
                            onPressed: _busy ? null : _submit,
                            child: Text(
                              _busy ? 'Création…' : 'Créer mon compte',
                            ),
                          ),
                          TextButton(
                            onPressed: _busy
                                ? null
                                : () => Navigator.of(context).pop(),
                            child: const Text('Déjà inscrit ? Se connecter'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class ShopShell extends StatefulWidget {
  const ShopShell({super.key});

  @override
  State<ShopShell> createState() => _ShopShellState();
}

class _ShopShellState extends State<ShopShell> {
  int _index = 0;
  int _catalogueRevision = 0;

  Future<void> _addProduct() async {
    final published = await Navigator.of(context)
        .push<bool>(MaterialPageRoute(builder: (_) => const PublishPage()));
    if (published == true && mounted) {
      setState(() {
        _catalogueRevision++;
        _index = 0;
      });
      showMessage(context, 'Vêtement publié dans le catalogue.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isSeller = context.watch<StoreSession>().role == AccountRole.seller;
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final labels = isSeller
        ? ['Catalogue', 'Dashboard', 'Profil']
        : ['Acheter', 'Favoris', 'Panier', 'Profil'];
    final icons = isSeller
        ? [
            Icons.checkroom_outlined,
            Icons.dashboard_outlined,
            Icons.person_outline,
          ]
        : [
            Icons.checkroom_outlined,
            Icons.favorite_border_rounded,
            Icons.shopping_bag_outlined,
            Icons.person_outline,
          ];
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        title: const AtelierWordmark(),
        titleSpacing: 24,
        toolbarHeight: 78,
        actions: [
          if (wide)
            for (var i = 0; i < labels.length; i++)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 12,
                ),
                child: TextButton.icon(
                  onPressed: () => setState(() => _index = i),
                  icon: Icon(icons[i], size: 20),
                  label: Text(labels[i]),
                  style: TextButton.styleFrom(
                    foregroundColor: _index == i
                        ? theme.colorScheme.primary
                        : theme.colorScheme.onSurfaceVariant,
                    backgroundColor: _index == i
                        ? theme.colorScheme.primaryContainer
                        : Colors.transparent,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                  ),
                ),
              ),
          if (isSeller)
            IconButton(
              tooltip: 'Ajouter un vêtement',
              onPressed: _addProduct,
              icon: const Icon(Icons.add_circle_outline),
            ),
          const SizedBox(width: 18),
        ],
      ),
      body: AtelierBackdrop(
        child: SafeArea(
          child: isSeller
              ? switch (_index) {
                  0 => CataloguePage(
                    key: ValueKey(_catalogueRevision),
                    canBuy: false,
                  ),
                  1 => const SellerDashboard(),
                  _ => const ProfilePage(),
                }
              : switch (_index) {
                  0 => CataloguePage(canBuy: true, onCartRequested: _showCart),
                  1 => FavoritesPage(onCartRequested: _showCart),
                  2 => const CartPage(),
                  _ => const ProfilePage(),
                },
        ),
      ),
      bottomNavigationBar: wide
          ? null
          : BottomNavigationBar(
              type: BottomNavigationBarType.fixed,
              currentIndex: _index,
              onTap: (index) => setState(() => _index = index),
              backgroundColor: Colors.white,
              elevation: 6,
              selectedItemColor: theme.colorScheme.primary,
              selectedLabelStyle: const TextStyle(fontWeight: FontWeight.w800),
              selectedFontSize: 12,
              unselectedItemColor: theme.colorScheme.onSurfaceVariant,
              items: isSeller
                  ? const [
                      BottomNavigationBarItem(
                        icon: Icon(Icons.checkroom_outlined),
                        activeIcon: Icon(Icons.checkroom_rounded),
                        label: 'Catalogue',
                      ),
                      BottomNavigationBarItem(
                        icon: Icon(Icons.dashboard_outlined),
                        label: 'Dashboard',
                      ),
                      BottomNavigationBarItem(
                        icon: Icon(Icons.person_outline),
                        activeIcon: Icon(Icons.person_rounded),
                        label: 'Profil',
                      ),
                    ]
                  : const [
                      BottomNavigationBarItem(
                        icon: Icon(Icons.checkroom_outlined),
                        activeIcon: Icon(Icons.checkroom_rounded),
                        label: 'Acheter',
                      ),
                      BottomNavigationBarItem(
                        icon: Icon(Icons.favorite_border_rounded),
                        activeIcon: Icon(Icons.favorite_rounded),
                        label: 'Favoris',
                      ),
                      BottomNavigationBarItem(
                        icon: Icon(Icons.shopping_bag_outlined),
                        activeIcon: Icon(Icons.shopping_bag_rounded),
                        label: 'Panier',
                      ),
                      BottomNavigationBarItem(
                        icon: Icon(Icons.person_outline),
                        activeIcon: Icon(Icons.person_rounded),
                        label: 'Profil',
                      ),
                    ],
            ),
    );
  }

  void _showCart() => setState(() => _index = 2);
}

class _CartProductRow extends StatelessWidget {
  const _CartProductRow({required this.product, required this.remove});
  final Product product;
  final Widget remove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: colors.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: SizedBox(
                  width: 86,
                  height: 78,
                  child: ProductPhoto(product),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(product.title, style: theme.textTheme.titleMedium),
                    Text('Taille ${product.size}'),
                    if (product.stock <= 0)
                      Text('Épuisé', style: TextStyle(color: colors.error)),
                    Text(
                      formatPrice(product.priceCents),
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: colors.primary,
                      ),
                    ),
                  ],
                ),
              ),
              remove,
            ],
          ),
        ),
      ),
    );
  }
}

enum _PaymentMethod { card, delivery }

typedef Cart = ({List<Product> items, int total});

class CartPage extends StatefulWidget {
  const CartPage({super.key});

  @override
  State<CartPage> createState() => _CartPageState();
}

class _CartPageState extends State<CartPage> {
  late Future<Cart> _cart;
  int? _removingId;
  bool _ordering = false;

  @override
  void initState() {
    super.initState();
    _cart = context.read<StoreSession>().api.cart();
  }

  Future<void> _remove(Product product) async {
    final api = context.read<StoreSession>().api;
    setState(() => _removingId = product.id);
    try {
      await api.removeFromCart(product);
      if (mounted) {
        final refreshedCart = api.cart();
        setState(() {
          _cart = refreshedCart;
        });
      }
    } on StoreException catch (error) {
      if (mounted) showMessage(context, error.message);
    } finally {
      if (mounted) setState(() => _removingId = null);
    }
  }

  Future<void> _choosePaymentMethod() async {
    if (_ordering) return;
    final api = context.read<StoreSession>().api;
    var selectedMethod = _PaymentMethod.delivery;
    final method = await showDialog<_PaymentMethod>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Choisir le mode de paiement'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                selected: selectedMethod == _PaymentMethod.card,
                title: const Text('Carte bancaire (simulation)'),
                leading: const Icon(Icons.credit_card_outlined),
                trailing: Icon(
                  selectedMethod == _PaymentMethod.card
                      ? Icons.radio_button_checked
                      : Icons.radio_button_off,
                ),
                onTap: () =>
                    setDialogState(() => selectedMethod = _PaymentMethod.card),
              ),
              ListTile(
                selected: selectedMethod == _PaymentMethod.delivery,
                title: const Text('Paiement à la livraison'),
                leading: const Icon(Icons.local_shipping_outlined),
                trailing: Icon(
                  selectedMethod == _PaymentMethod.delivery
                      ? Icons.radio_button_checked
                      : Icons.radio_button_off,
                ),
                onTap: () => setDialogState(
                  () => selectedMethod = _PaymentMethod.delivery,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, selectedMethod),
              child: const Text('Continuer'),
            ),
          ],
        ),
      ),
    );
    if (method == null || !mounted || _ordering) return;
    setState(() => _ordering = true);
    try {
      final result = await api.checkout(method.name);
      if (!mounted) return;
      setState(() {
        _cart = api.cart();
      });
      showMessage(context, 'Commande #${result['id']} enregistrée.');
    } on StoreException catch (error) {
      if (mounted) {
        showMessage(context, error.message);
        setState(() {
          _cart = api.cart();
        });
      }
    } finally {
      if (mounted) setState(() => _ordering = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Pane(
      child: FutureBuilder<Cart>(
        future: _cart,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return StatusPane(
              snapshotError(snapshot),
              icon: Icons.cloud_off_outlined,
            );
          }

          final cart = snapshot.requireData;
          final theme = Theme.of(context);
          return Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
                  children: [
                    const Heading('Mon panier'),
                    TextButton.icon(
                      onPressed: () => Navigator.of(context).push<void>(
                        MaterialPageRoute(builder: (_) => const OrdersPage()),
                      ),
                      icon: const Icon(Icons.history),
                      label: const Text('Mes commandes'),
                    ),
                    gap,
                    if (cart.items.isEmpty)
                      const StatusPane(
                        'Votre panier est vide.',
                        icon: Icons.shopping_bag_outlined,
                      ),
                    for (final product in cart.items)
                      _CartProductRow(
                        product: product,
                        remove: IconButton(
                          tooltip: 'Retirer ${product.title}',
                          onPressed: _removingId == null && !_ordering
                              ? () => _remove(product)
                              : null,
                          icon: const Icon(Icons.close),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            theme.colorScheme.primaryContainer,
                            theme.colorScheme.secondaryContainer,
                          ],
                        ),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Total général'),
                          Text(
                            formatPrice(cart.total),
                            style: theme.textTheme.titleLarge,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed:
                            _ordering ||
                                _removingId != null ||
                                cart.items.isEmpty ||
                                cart.items.any((p) => p.stock <= 0)
                            ? null
                            : _choosePaymentMethod,
                        child: const Text('Valider la commande'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class OrdersPage extends StatefulWidget {
  const OrdersPage({super.key});
  @override
  State<OrdersPage> createState() => _OrdersPageState();
}

class _OrdersPageState extends State<OrdersPage> {
  late Future<List<Json>> _orders;
  String _filter = 'all';
  static const _labels = <String, String>{
    'confirmed': 'Confirmée',
    'preparing': 'En préparation',
    'shipped': 'Expédiée',
    'delivered': 'Livrée',
    'cancelled': 'Annulée',
  };
  static const _steps = ['confirmed', 'preparing', 'shipped', 'delivered'];

  @override
  void initState() {
    super.initState();
    _orders = context.read<StoreSession>().api.orders();
  }

  Future<void> _refresh() async {
    final request = context.read<StoreSession>().api.orders();
    setState(() {
      _orders = request;
    });
    try {
      await request;
    } catch (_) {
      /* FutureBuilder displays the error. */
    }
  }

  Widget _orderCard(Json order) {
    final status = order['status'] as String? ?? 'unknown';
    final cancelled = status == 'cancelled';
    final index = _steps.indexOf(status);
    final colors = Theme.of(context).colorScheme;
    final accent = cancelled ? colors.error : colors.primary;
    final items = order['items'] as List;
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 8,
              children: [
                Text(
                  'Commande #${order['id']}',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                Chip(
                  label: Text(
                    _labels[status] ?? 'Statut inconnu',
                    style: TextStyle(color: accent),
                  ),
                  backgroundColor: cancelled
                      ? colors.errorContainer
                      : colors.primaryContainer,
                ),
              ],
            ),
            Text('${order['createdAt']} UTC'),
            Text(
              order['payment'] == 'card'
                  ? 'Carte simulée'
                  : 'Paiement à la livraison',
            ),
            const Divider(height: 28),
            for (final item in items)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.checkroom_outlined),
                title: Text(item['title'] as String),
                subtitle: Text('Taille ${item['size']}'),
                trailing: Text(formatPrice(item['price_cents'] as int)),
              ),
            const Divider(height: 28),
            Text(
              'Suivi de la commande',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            if (cancelled)
              Text('Commande annulée', style: TextStyle(color: colors.error))
            else if (index < 0)
              const Text('Le suivi est momentanément indisponible.')
            else
              for (var i = 0; i < _steps.length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: Row(
                    children: [
                      Icon(
                        i <= index
                            ? Icons.check_circle
                            : Icons.radio_button_unchecked,
                        color: i <= index ? colors.primary : colors.outline,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          _labels[_steps[i]]!,
                          style: TextStyle(
                            fontWeight: i == index
                                ? FontWeight.bold
                                : FontWeight.normal,
                          ),
                        ),
                      ),
                      if (i == index) const Text('Actuel'),
                    ],
                  ),
                ),
            const Divider(height: 28),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Montant total'),
                Text(
                  formatPrice(order['totalCents'] as int),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Mes commandes'),
      actions: [
        IconButton(
          onPressed: _refresh,
          tooltip: 'Actualiser',
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: FutureBuilder<List<Json>>(
      future: _orders,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                StatusPane(
                  snapshotError(snapshot),
                  icon: Icons.cloud_off_outlined,
                ),
                TextButton(onPressed: _refresh, child: const Text('Réessayer')),
              ],
            ),
          );
        }
        final orders = snapshot.requireData;
        final visible = orders
            .where((o) => _filter == 'all' || o['status'] == _filter)
            .toList();
        return Pane(
          width: 980,
          child: RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(20),
              children: [
                Heading(
                  'Historique de mes achats',
                  subtitle: '${orders.length} commande(s)',
                ),
                const SizedBox(height: 18),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('Toutes'),
                      selected: _filter == 'all',
                      onSelected: (_) => setState(() => _filter = 'all'),
                    ),
                    for (final entry in _labels.entries)
                      ChoiceChip(
                        label: Text(entry.value),
                        selected: _filter == entry.key,
                        onSelected: (_) => setState(() => _filter = entry.key),
                      ),
                  ],
                ),
                const SizedBox(height: 20),
                if (visible.isEmpty)
                  const StatusPane(
                    'Aucune commande pour ce filtre.',
                    icon: Icons.shopping_bag_outlined,
                  ),
                for (final order in visible) _orderCard(order),
              ],
            ),
          ),
        );
      },
    ),
  );
}
