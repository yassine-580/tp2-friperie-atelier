import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'store.dart';
import 'ui_components.dart';

class CataloguePage extends StatefulWidget {
  const CataloguePage({super.key, required this.canBuy, this.onCartRequested});

  final bool canBuy;
  final VoidCallback? onCartRequested;

  @override
  State<CataloguePage> createState() => _CataloguePageState();
}

class _CataloguePageState extends State<CataloguePage> {
  late Future<List<Product>> _items;
  String _query = '';
  String? _category;
  String _sort = 'default';
  String? _brand;
  String? _size;
  final _searchController = TextEditingController();
  final _searchKey = GlobalKey();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Widget _filter(
    String label,
    String? value,
    List<String> values,
    ValueChanged<String?> onChanged,
  ) {
    return SizedBox(
      width: 220,
      child: DropdownButtonFormField<String>(
        key: ValueKey('$label:$value'),
        initialValue: value,
        isExpanded: true,
        decoration: InputDecoration(labelText: label),
        items: [
          const DropdownMenuItem<String>(value: null, child: Text('Toutes')),
          for (final item in values)
            DropdownMenuItem(
              value: item,
              child: Text(item, overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: onChanged,
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _items = context.read<StoreSession>().api.catalogue();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Product>>(
      future: _items,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return _CollectionStatus(
            message: snapshotError(snapshot),
            onRetry: () => setState(_load),
          );
        }
        final allProducts = snapshot.requireData;

        final categories = allProducts.map((p) => p.category).toSet().toList()
          ..sort();

        final brands = allProducts.map((p) => p.brand).toSet().toList()..sort();
        final sizes = allProducts.map((p) => p.size).toSet().toList()..sort();
        final products = allProducts.where((p) {
          final query = _query.trim().toLowerCase();
          final matchesQuery = '${p.title} ${p.brand} ${p.category} ${p.size}'
              .toLowerCase()
              .contains(query);

          return matchesQuery &&
              (_category == null || p.category == _category) &&
              (_brand == null || p.brand == _brand) &&
              (_size == null || p.size == _size);
        }).toList();

        if (_sort == 'asc') {
          products.sort((a, b) => a.priceCents.compareTo(b.priceCents));
        } else if (_sort == 'desc') {
          products.sort((a, b) => b.priceCents.compareTo(a.priceCents));
        }
        return _ProductCollection(
          products: products,
          canBuy: widget.canBuy,
          onCartRequested: widget.onCartRequested,
          header: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _CatalogueBanner(
                count: allProducts.length,
                products: allProducts,
                onDiscover: () {
                  final target = _searchKey.currentContext;
                  if (target != null) {
                    Scrollable.ensureVisible(
                      target,
                      duration: const Duration(milliseconds: 450),
                      curve: Curves.easeOut,
                    );
                  }
                },
              ),
              const SizedBox(height: 28),
              TextField(
                key: _searchKey,
                controller: _searchController,
                onChanged: (value) => setState(() => _query = value),
                decoration: const InputDecoration(
                  hintText: 'Rechercher un article, une marque...',
                  prefixIcon: Icon(Icons.search),
                ),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  ChoiceChip(
                    label: const Text('Tout'),
                    selected: _category == null,
                    onSelected: (_) => setState(() => _category = null),
                  ),
                  for (final category in categories)
                    ChoiceChip(
                      label: Text(category),
                      selected: _category == category,
                      onSelected: (selected) => setState(
                        () => _category = selected ? category : null,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _filter(
                    'Marque',
                    _brand,
                    brands,
                    (v) => setState(() => _brand = v),
                  ),
                  _filter(
                    'Taille',
                    _size,
                    sizes,
                    (v) => setState(() => _size = v),
                  ),
                  TextButton.icon(
                    onPressed: () => setState(() {
                      _query = '';
                      _searchController.clear();
                      _brand = null;
                      _size = null;
                      _category = null;
                      _sort = 'default';
                    }),
                    icon: const Icon(Icons.refresh),
                    label: const Text('Réinitialiser'),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 16,
                runSpacing: 12,
                children: [
                  Text(
                    '${products.length} articles',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  DropdownButton<String>(
                    value: _sort,
                    underline: const SizedBox.shrink(),
                    items: const [
                      DropdownMenuItem(
                        value: 'default',
                        child: Text('Recommandations'),
                      ),
                      DropdownMenuItem(
                        value: 'asc',
                        child: Text('Prix croissant'),
                      ),
                      DropdownMenuItem(
                        value: 'desc',
                        child: Text('Prix decroissant'),
                      ),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        setState(() => _sort = value);
                      }
                    },
                  ),
                ],
              ),
            ],
          ),
          empty: 'Aucun article ne correspond à votre recherche.',
        );
      },
    );
  }
}

class FavoritesPage extends StatelessWidget {
  const FavoritesPage({super.key, required this.onCartRequested});

  final VoidCallback onCartRequested;

  @override
  Widget build(BuildContext context) {
    final session = context.watch<StoreSession>();
    if (session.favoritesLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (session.favoritesError case final error?) {
      return _CollectionStatus(message: error, onRetry: session.loadFavorites);
    }
    final products = session.favorites.toList();
    final count = products.length;
    return _ProductCollection(
      products: products,
      canBuy: true,
      onCartRequested: onCartRequested,
      header: Heading(
        'Mes favoris',
        subtitle: count == 1
            ? '1 article enregistré'
            : '$count articles enregistrés',
      ),
      empty: 'Appuyez sur le cœur d’un vêtement pour le retrouver ici.',
    );
  }
}

class _CollectionStatus extends StatelessWidget {
  const _CollectionStatus({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          StatusPane(message, icon: Icons.cloud_off_outlined),
          TextButton(onPressed: onRetry, child: const Text('Réessayer')),
        ],
      ),
    );
  }
}

class _ProductCollection extends StatelessWidget {
  const _ProductCollection({
    required this.products,
    required this.canBuy,
    required this.onCartRequested,
    required this.header,
    required this.empty,
  });

  final List<Product> products;
  final bool canBuy;
  final VoidCallback? onCartRequested;
  final Widget header;
  final String empty;

  @override
  Widget build(BuildContext context) {
    return Pane(
      width: 1440,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final columns = width >= 1150
              ? 4
              : (width >= 750 ? 3 : (width >= 355 ? 2 : 1));
          final spacing = width >= 600 ? 18.0 : 12.0;
          final side = width >= 600 ? 24.0 : 16.0;
          final cardWidth =
              (width - side * 2 - spacing * (columns - 1)) / columns;
          final photoHeight = (cardWidth * 1.15).clamp(140.0, 350.0);
          final textScale = MediaQuery.textScalerOf(context).scale(1);
          final height = photoHeight + 36 + 112 * textScale;
          return CustomScrollView(
            slivers: [
              SliverPadding(
                padding: EdgeInsets.fromLTRB(side, 18, side, 20),
                sliver: SliverToBoxAdapter(child: header),
              ),
              if (products.isEmpty)
                SliverToBoxAdapter(
                  child: StatusPane(empty, icon: Icons.checkroom_outlined),
                )
              else
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(side, 0, side, 28),
                  sliver: SliverGrid.builder(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: columns,
                      crossAxisSpacing: spacing,
                      mainAxisSpacing: spacing,
                      mainAxisExtent: height,
                    ),
                    itemCount: products.length,
                    itemBuilder: (_, index) => _ProductCard(
                      key: ValueKey(products[index].id),
                      product: products[index],
                      photoHeight: photoHeight,
                      canBuy: canBuy,
                      onCartRequested: onCartRequested,
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _CatalogueBanner extends StatelessWidget {
  const _CatalogueBanner({
    required this.count,
    required this.products,
    required this.onDiscover,
  });
  final int count;
  final List<Product> products;
  final VoidCallback onDiscover;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 650;

        final content = Padding(
          padding: EdgeInsets.all(wide ? 42 : 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text(
                'ATELIER / MODE CIRCULAIRE',
                style: TextStyle(
                  color: Color(0xFFC6A477),
                  fontSize: 11,
                  letterSpacing: 3,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Une seconde vie.\nUn nouveau style.',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: wide ? 42 : 29,
                  height: 1.08,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -1.4,
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Des pièces uniques, une mode responsable.',
                style: TextStyle(
                  color: Color(0xFFD7DED8),
                  fontSize: 15,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 22),
              FilledButton.icon(
                onPressed: onDiscover,
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFF1E6D6),
                  foregroundColor: const Color(0xFF192E27),
                ),
                icon: const Icon(Icons.arrow_downward),
                label: Text('Découvrir les $count articles'),
              ),
            ],
          ),
        );

        final featured = products.take(3).toList();
        final photo = ColoredBox(
          color: const Color(0xFFF6F1E9),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                for (final item in featured)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: ProductPhoto(item, fit: BoxFit.contain),
                    ),
                  ),
              ],
            ),
          ),
        );

        return Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: const Color(0xFF192E27),
            borderRadius: BorderRadius.circular(20),
          ),
          child: wide
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(flex: 3, child: content),
                    Expanded(
                      flex: 2,
                      child: SizedBox(height: 350, child: photo),
                    ),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    content,
                    SizedBox(height: 200, child: photo),
                  ],
                ),
        );
      },
    );
  }
}

class _ProductCard extends StatefulWidget {
  const _ProductCard({
    super.key,
    required this.product,
    required this.photoHeight,
    required this.canBuy,
    required this.onCartRequested,
  });
  final Product product;
  final double photoHeight;
  final bool canBuy;
  final VoidCallback? onCartRequested;

  @override
  State<_ProductCard> createState() => _ProductCardState();
}

class _ProductCardState extends State<_ProductCard> {
  bool _hover = false;
  @override
  Widget build(BuildContext context) {
    final product = widget.product;
    final photoHeight = widget.photoHeight;
    final canBuy = widget.canBuy;
    final onCartRequested = widget.onCartRequested;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            if (_hover)
              const BoxShadow(
                color: Color(0x22000000),
                blurRadius: 16,
                offset: Offset(0, 5),
              ),
          ],
        ),
        child: Material(
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: colors.outlineVariant),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              Positioned.fill(
                child: InkWell(
                  onTap: () => Navigator.of(context).push<void>(
                    MaterialPageRoute(
                      builder: (_) => _ProductPage(
                        product,
                        canBuy: canBuy,
                        onAdded: onCartRequested,
                      ),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        height: photoHeight,
                        child: ColoredBox(
                          color: const Color(0xFFF0EEE9),
                          child: ClipRect(
                            child: AnimatedScale(
                              scale: _hover ? 1.035 : 1,
                              duration: const Duration(milliseconds: 200),
                              child: ProductPhoto(product, fit: BoxFit.contain),
                            ),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 9, 12, 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              product.brand.toUpperCase(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: colors.onSurfaceVariant,
                                letterSpacing: 1,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              product.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              'Taille ${product.size} · ${product.stock > 0 ? "En stock" : "Épuisé"}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              formatPrice(product.priceCents),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleSmall?.copyWith(
                                color: colors.primary,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (canBuy)
                Positioned(top: 8, right: 8, child: _FavoriteButton(product)),
            ],
          ),
        ),
      ),
    );
  }
}

class ProductPhoto extends StatelessWidget {
  const ProductPhoto(this.product, {super.key, this.fit = BoxFit.cover});
  final Product product;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Image.network(
      product.image.toString(),
      fit: fit,
      filterQuality: FilterQuality.high,
      excludeFromSemantics: true,
      width: double.infinity,
      height: double.infinity,
      errorBuilder: (context, error, stack) => ColoredBox(
        color: colors.primaryContainer,
        child: Center(
          child: Icon(Icons.checkroom_outlined, color: colors.primary),
        ),
      ),
    );
  }
}

class _FavoriteButton extends StatelessWidget {
  const _FavoriteButton(this.product);
  final Product product;

  @override
  Widget build(BuildContext context) {
    final session = context.watch<StoreSession>();
    final selected = session.isFavorite(product);
    final colors = Theme.of(context).colorScheme;
    return IconButton.filled(
      tooltip: selected ? 'Retirer des favoris' : 'Ajouter aux favoris',
      isSelected: selected,
      icon: const Icon(Icons.favorite_border_rounded),
      selectedIcon: const Icon(Icons.favorite_rounded),
      style: IconButton.styleFrom(
        backgroundColor: selected ? colors.secondaryContainer : Colors.white,
        foregroundColor: selected ? colors.secondary : colors.primary,
        disabledBackgroundColor: colors.surface,
      ),
      onPressed: session.canToggleFavorite(product)
          ? () async {
              try {
                await session.toggleFavorite(product);
              } on StoreException catch (error) {
                if (context.mounted) showMessage(context, error.message);
              }
            }
          : null,
    );
  }
}

class _ProductPage extends StatefulWidget {
  const _ProductPage(
    this.product, {
    required this.canBuy,
    required this.onAdded,
  });
  final Product product;
  final bool canBuy;
  final VoidCallback? onAdded;

  @override
  State<_ProductPage> createState() => _ProductPageState();
}

class _ProductPageState extends State<_ProductPage> {
  bool _adding = false;
  Future<void> _add() async {
    setState(() => _adding = true);
    try {
      await context.read<StoreSession>().api.addToCart(
        widget.product,
        selectedSize: widget.product.size,
      );
      if (mounted) {
        showMessage(context, 'Vêtement ajouté au panier.');
        widget.onAdded?.call();
        Navigator.of(context).pop();
      }
    } on StoreException catch (error) {
      if (mounted) showMessage(context, error.message);
    } finally {
      if (mounted) setState(() => _adding = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final product = widget.product;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final details = Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: colors.outlineVariant),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            product.brand.toUpperCase(),
            style: theme.textTheme.labelLarge?.copyWith(
              letterSpacing: 2,
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          Heading(product.title),
          const SizedBox(height: 6),
          Text(
            formatPrice(product.priceCents),
            style: theme.textTheme.headlineSmall?.copyWith(
              color: colors.primary,
              fontWeight: FontWeight.w800,
            ),
          ),
          gap,
          const Divider(),
          const SizedBox(height: 8),
          Text('Catégorie · ${product.category}'),
          const SizedBox(height: 7),
          Text('Taille disponible : ${product.size}'),
          const SizedBox(height: 8),
          Text(
            product.stock > 0 ? 'En stock : ${product.stock}' : 'Épuisé',
            style: TextStyle(
              color: product.stock > 0 ? colors.primary : colors.error,
            ),
          ),
          const SizedBox(height: 12),
          Text('Marque · ${product.brand}'),
          if (widget.canBuy) ...[
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _adding || product.stock <= 0 ? null : _add,
              icon: const Icon(Icons.shopping_bag_outlined),
              label: Text(
                product.stock <= 0
                    ? 'Article indisponible'
                    : (_adding ? 'Ajout en cours…' : 'Ajouter au panier'),
              ),
            ),
          ],
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Retour'),
          ),
        ],
      ),
    );
    final photo = ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: Stack(
        children: [
          AspectRatio(
            aspectRatio: 1,
            child: ColoredBox(
              color: colors.surface,
              child: ProductPhoto(product, fit: BoxFit.contain),
            ),
          ),
          if (widget.canBuy)
            Positioned(top: 12, right: 12, child: _FavoriteButton(product)),
        ],
      ),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Détail du vêtement')),
      body: AtelierBackdrop(
        child: SafeArea(
          child: Pane(
            width: 1010,
            child: LayoutBuilder(
              builder: (context, constraints) => ListView(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
                children: [
                  if (constraints.maxWidth >= 720)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: photo),
                        const SizedBox(width: 24),
                        Expanded(child: details),
                      ],
                    )
                  else ...[
                    photo,
                    gap,
                    details,
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
