import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'store.dart';

class SellerInventory extends StatefulWidget {
  const SellerInventory({super.key});
  @override
  State<SellerInventory> createState() => _SellerInventoryState();
}

class _SellerInventoryState extends State<SellerInventory> {
  late Future<List<Product>> _items;
  String _query = '';
  bool _onlySoldOut = false;
  @override
  void initState() {
    super.initState();
    _items = context.read<StoreSession>().api.catalogue();
  }

  void _refresh() {
    setState(() {
      _items = context.read<StoreSession>().api.catalogue();
    });
  }

  Future<void> _edit(Product p) async {
    final api = context.read<StoreSession>().api;
    final changed = await showDialog<bool>(
      context: context,
      builder: (_) => _InventoryEdit(product: p, api: api),
    );
    if (!mounted || changed != true) return;
    _refresh();
  }

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 1200),
      child: FutureBuilder<List<Product>>(
        future: _items,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            final e = snapshot.error;
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    e is StoreException ? e.message : 'Chargement impossible.',
                  ),
                  TextButton(
                    onPressed: _refresh,
                    child: const Text('Réessayer'),
                  ),
                ],
              ),
            );
          }
          final all = snapshot.requireData;
          final items = all
              .where(
                (p) =>
                    (!_onlySoldOut || p.stock == 0) &&
                    '${p.title} ${p.brand} ${p.size}'.toLowerCase().contains(
                      _query.toLowerCase(),
                    ),
              )
              .toList();
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Gestion des articles',
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                  ),
                  IconButton(
                    onPressed: _refresh,
                    icon: const Icon(Icons.refresh),
                    tooltip: 'Actualiser',
                  ),
                ],
              ),
              Text(
                '${all.length} articles · ${all.where((p) => p.stock == 0).length} épuisés',
              ),
              const SizedBox(height: 16),
              TextField(
                onChanged: (v) => setState(() => _query = v),
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Rechercher un article, une marque...',
                ),
              ),
              SwitchListTile(
                title: const Text('Articles épuisés uniquement'),
                value: _onlySoldOut,
                onChanged: (v) => setState(() => _onlySoldOut = v),
              ),
              if (items.isEmpty)
                const Center(child: Text('Aucun article correspondant.')),
              for (final p in items)
                Card(
                  child: ListTile(
                    leading: Image.network(
                      p.image.toString(),
                      width: 56,
                      height: 56,
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) =>
                          const Icon(Icons.checkroom_outlined),
                    ),
                    title: Text(p.title),
                    subtitle: Text(
                      '${p.brand} · Taille ${p.size}\n${formatPrice(p.priceCents)} · ${p.stock == 0 ? "Épuisé" : "Stock : ${p.stock}"}',
                    ),
                    isThreeLine: true,
                    trailing: IconButton(
                      tooltip: 'Modifier',
                      onPressed: () => _edit(p),
                      icon: const Icon(Icons.edit_outlined),
                    ),
                    onTap: () => _edit(p),
                  ),
                ),
            ],
          );
        },
      ),
    ),
  );
}

class _InventoryEdit extends StatefulWidget {
  const _InventoryEdit({required this.product, required this.api});
  final Product product;
  final StoreApi api;
  @override
  State<_InventoryEdit> createState() => _InventoryEditState();
}

class _InventoryEditState extends State<_InventoryEdit> {
  final _form = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.product.title);
  late final _brand = TextEditingController(text: widget.product.brand);
  late final _size = TextEditingController(text: widget.product.size);
  late final _price = TextEditingController(
    text: (widget.product.priceCents / 100).toStringAsFixed(2),
  );
  late final _stock = TextEditingController(text: '${widget.product.stock}');
  bool _busy = false;
  String? _error;
  @override
  void dispose() {
    for (final c in [_title, _brand, _size, _price, _stock]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.api.updateInventory(widget.product.id, {
        'title': _title.text.trim(),
        'brand': _brand.text.trim(),
        'size': _size.text.trim(),
        'priceCents': (double.parse(_price.text.replaceAll(',', '.')) * 100)
            .round(),
        'stock': int.parse(_stock.text),
        'expectedStock': widget.product.stock,
      });
      if (mounted) Navigator.of(context).pop(true);
    } on StoreException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _busy = false;
        });
      }
    }
  }

  Widget _field(TextEditingController c, String label, int limit) =>
      TextFormField(
        controller: c,
        enabled: !_busy,
        maxLength: limit,
        decoration: InputDecoration(labelText: label, counterText: ''),
        validator: (v) =>
            v == null || v.trim().isEmpty ? 'Champ obligatoire' : null,
      );
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Modifier un article'),
    content: SizedBox(
      width: 450,
      child: Form(
        key: _form,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _field(_title, 'Nom', 100),
              const SizedBox(height: 12),
              _field(_brand, 'Marque', 80),
              const SizedBox(height: 12),
              _field(_size, 'Taille', 30),
              const SizedBox(height: 12),
              TextFormField(
                controller: _price,
                enabled: !_busy,
                decoration: const InputDecoration(labelText: 'Prix (DH)'),
                validator: (v) {
                  final text = (v ?? '').replaceAll(',', '.');
                  final n = double.tryParse(text);
                  return !RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(text) ||
                          n == null ||
                          n < .01 ||
                          n > 999999
                      ? 'Prix invalide'
                      : null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _stock,
                enabled: !_busy,
                decoration: const InputDecoration(labelText: 'Stock'),
                validator: (v) {
                  final n = int.tryParse(v ?? '');
                  return n == null || n < 0 || n > 9999
                      ? 'Stock invalide (0 à 9999)'
                      : null;
                },
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: _busy ? null : () => Navigator.of(context).pop(),
        child: const Text('Annuler'),
      ),
      FilledButton(
        onPressed: _busy ? null : _save,
        child: Text(_busy ? 'Enregistrement...' : 'Enregistrer'),
      ),
    ],
  );
}
