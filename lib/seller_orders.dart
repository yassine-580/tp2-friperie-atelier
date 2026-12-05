import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'store.dart';

const _labels = {
  'confirmed': 'Confirmée',
  'preparing': 'En préparation',
  'shipped': 'Expédiée',
  'delivered': 'Livrée',
  'cancelled': 'Annulée',
};
const _next = <String, List<String>>{
  'confirmed': ['preparing', 'cancelled'],
  'preparing': ['shipped', 'cancelled'],
  'shipped': ['delivered'],
};

class SellerOrders extends StatefulWidget {
  const SellerOrders({super.key});
  @override
  State<SellerOrders> createState() => _SellerOrdersState();
}

class _SellerOrdersState extends State<SellerOrders> {
  late Future<List<Json>> _orders;
  String _filter = 'all';
  bool _busy = false;
  @override
  void initState() {
    super.initState();
    _orders = context.read<StoreSession>().api.sellerOrders();
  }

  void _refresh() {
    setState(() {
      _orders = context.read<StoreSession>().api.sellerOrders();
    });
  }

  Future<void> _change(int id, String status) async {
    final api = context.read<StoreSession>().api;
    if (status == 'cancelled') {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Annuler la commande ?'),
          content: const Text(
            'Les articles seront remis en stock. Cette action est définitive.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Retour'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Confirmer'),
            ),
          ],
        ),
      );
      if (!mounted || confirmed != true) {
        return;
      }
    }
    setState(() => _busy = true);
    try {
      await api.updateOrderStatus(id, status);
      if (mounted) {
        _refresh();
      }
    } on StoreException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Gestion des commandes'),
      actions: [
        IconButton(
          onPressed: _busy ? null : _refresh,
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1000),
        child: FutureBuilder<List<Json>>(
          future: _orders,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Center(
                child: TextButton(
                  onPressed: _refresh,
                  child: Text('${snapshot.error} · Réessayer'),
                ),
              );
            }
            final rows = snapshot.requireData
                .where((r) => _filter == 'all' || r['status'] == _filter)
                .toList();
            return ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Text(
                  'Commandes clients',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('Toutes'),
                      selected: _filter == 'all',
                      onSelected: (_) => setState(() => _filter = 'all'),
                    ),
                    for (final e in _labels.entries)
                      ChoiceChip(
                        label: Text(e.value),
                        selected: _filter == e.key,
                        onSelected: (_) => setState(() => _filter = e.key),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                if (rows.isEmpty) const Text('Aucune commande.'),
                for (final r in rows)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Commande #${r['id']} · ${r['login']}',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          Text(
                            '${r['created_at']} UTC · ${_labels[r['status']]}',
                          ),
                          Text(
                            'Total : ${formatPrice(r['total_cents'] as int)}',
                          ),
                          const Divider(),
                          for (final i in r['items'] as List)
                            Text(
                              '${i['title']} · Taille ${i['size']} · ${formatPrice(i['price_cents'] as int)}',
                            ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final status
                                  in _next[r['status']] ?? const <String>[])
                                OutlinedButton(
                                  onPressed: _busy
                                      ? null
                                      : () => _change(r['id'] as int, status),
                                  child: Text(
                                    status == 'cancelled'
                                        ? 'Annuler'
                                        : _labels[status]!,
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    ),
  );
}
