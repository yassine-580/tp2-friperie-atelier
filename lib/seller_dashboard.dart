import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'store.dart';
import 'export_csv_stub.dart'
    if (dart.library.js_interop) 'export_csv_web.dart';
import 'seller_inventory.dart';
import 'seller_orders.dart';

class SellerDashboard extends StatefulWidget {
  const SellerDashboard({super.key});
  @override
  State<SellerDashboard> createState() => _SellerDashboardState();
}

class _SellerDashboardState extends State<SellerDashboard> {
  late Future<Json> _data;
  int _days = 7;
  @override
  void initState() {
    super.initState();
    _data = context.read<StoreSession>().api.sellerDashboard(days: _days);
  }

  void _refresh() {
    setState(() {
      _data = context.read<StoreSession>().api.sellerDashboard(days: _days);
    });
  }

  Widget _panel(String title, Widget child) => Card(
    color: Colors.white,
    elevation: 0,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
    ),
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 18),
          child,
        ],
      ),
    ),
  );

  List<_Point> _points(List<dynamic> rows) => [
    for (final r in rows) _Point(r['label'] as String, r['value'] as int),
  ];

  Widget _ranking(List<_Point> points) {
    if (points.isEmpty) return const Text('Aucune vente enregistrée.');
    final maximum = points.fold<int>(1, (m, p) => math.max(m, p.value));
    return Column(
      children: [
        for (final p in points)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: Text(p.label)),
                    Text('${p.value}'),
                  ],
                ),
                const SizedBox(height: 7),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: p.value / maximum,
                    minHeight: 8,
                    color: const Color(0xFF34594A),
                    backgroundColor: const Color(0xFFE8EDE8),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _pair(Widget first, Widget second) => LayoutBuilder(
    builder: (context, box) {
      if (box.maxWidth < 760) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [first, const SizedBox(height: 12), second],
        );
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: first),
          const SizedBox(width: 12),
          Expanded(child: second),
        ],
      );
    },
  );

  String _status(String s) =>
      const {
        'confirmed': 'Confirmée',
        'preparing': 'En préparation',
        'shipped': 'Expédiée',
        'delivered': 'Livrée',
        'cancelled': 'Annulée',
      }[s] ??
      s;

  String _cell(Object? value) {
    var text = '${value ?? ''}';
    if (RegExp(r'^[=+@-]').hasMatch(text.trimLeft())) {
      text = "'$text";
    }
    return '"${text.replaceAll('"', '""')}"';
  }

  void _export(Json d) {
    final rows = <List<Object?>>[
      ['Section', 'Indicateur', 'Valeur', 'Unité'],
      ['Période', 'Jours', d['period'], 'jours'],
      ['KPI', 'Montant hors annulations', (d['revenue'] as int) / 100, 'DH'],
      ['KPI', 'Commandes non annulées', d['orders'], 'commandes'],
      ['KPI', 'Panier moyen', (d['average'] as int) / 100, 'DH'],
      ['KPI', 'Clients inscrits (global)', d['clients'], 'clients'],
      ['KPI', 'Articles disponibles (actuel)', d['available'], 'articles'],
      ['KPI', 'Articles vendus', d['sold'], 'articles'],
      for (final r in d['daily'] as List)
        ['Ventes', r['label'], (r['value'] as int) / 100, 'DH'],
      for (final r in d['categories'] as List)
        ['Catégories', r['label'], r['value'], 'articles'],
      for (final r in d['statuses'] as List)
        ['Statuts', _status(r['label'] as String), r['value'], 'commandes'],
      for (final r in d['top'] as List)
        ['Top articles', r['label'], r['value'], 'articles'],
    ];
    exportCsv(
      rows.map((r) => r.map(_cell).join(';')).join('\r\n'),
      'atelier_bi_${_days}j.csv',
    );
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Json>(
    future: _data,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Center(child: CircularProgressIndicator());
      }
      if (snapshot.hasError) {
        final error = snapshot.error;
        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                error is StoreException
                    ? error.message
                    : 'Chargement impossible.',
              ),
              TextButton(onPressed: _refresh, child: const Text('Réessayer')),
            ],
          ),
        );
      }
      final d = snapshot.requireData;
      final metrics = [
        (
          'Montant hors annulations',
          formatPrice(d['revenue'] as int),
          Icons.account_balance_wallet_outlined,
        ),
        (
          'Commandes non annulées',
          '${d['orders']}',
          Icons.shopping_bag_outlined,
        ),
        ('Panier moyen', formatPrice(d['average'] as int), Icons.receipt_long),
        ('Clients inscrits (global)', '${d['clients']}', Icons.people_outline),
        (
          'Articles disponibles (actuel)',
          '${d['available']}',
          Icons.checkroom_outlined,
        ),
        ('Articles vendus', '${d['sold']}', Icons.inventory_2_outlined),
      ];
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1250),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              return ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Tableau de bord vendeur',
                          style: Theme.of(context).textTheme.headlineMedium,
                        ),
                      ),
                      IconButton(
                        onPressed: _refresh,
                        tooltip: 'Actualiser',
                        icon: const Icon(Icons.refresh),
                      ),
                    ],
                  ),
                  const Text(
                    'Indicateurs réels · Paiements de démonstration · Dates UTC',
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    children: [
                      for (final days in [7, 30, 365])
                        ChoiceChip(
                          label: Text('$days jours'),
                          selected: _days == days,
                          onSelected: (_) {
                            _days = days;
                            _refresh();
                          },
                        ),
                      OutlinedButton.icon(
                        onPressed: () => _export(d),
                        icon: const Icon(Icons.download),
                        label: const Text('Exporter CSV'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: FilledButton.icon(
                      icon: const Icon(Icons.inventory_2_outlined),
                      label: const Text('Gérer les articles'),
                      onPressed: () async {
                        await Navigator.of(context).push<void>(
                          MaterialPageRoute(
                            builder: (_) => Scaffold(
                              appBar: AppBar(
                                title: const Text('Administration'),
                              ),
                              body: const SafeArea(child: SellerInventory()),
                            ),
                          ),
                        );
                        if (mounted) {
                          _refresh();
                        }
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.receipt_long),
                      label: const Text('Gérer les commandes'),
                      onPressed: () async {
                        await Navigator.of(context).push<void>(
                          MaterialPageRoute(
                            builder: (_) => const SellerOrders(),
                          ),
                        );
                        if (mounted) {
                          _refresh();
                        }
                      },
                    ),
                  ),
                  const SizedBox(height: 20),
                  GridView.count(
                    crossAxisCount: width >= 950
                        ? 3
                        : width >= 540
                        ? 2
                        : 1,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisExtent: 125,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    children: [
                      for (final m in metrics)
                        Card(
                          color: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                            side: BorderSide(
                              color: Theme.of(context)
                                  .colorScheme
                                  .outlineVariant,
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Row(
                                  children: [
                                    Icon(m.$3),
                                    const SizedBox(width: 8),
                                    Expanded(child: Text(m.$1)),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  m.$2,
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineSmall
                                      ?.copyWith(
                                        color: const Color(0xFF192E27),
                                        fontWeight: FontWeight.w800,
                                      ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  _panel(
                    _days == 365
                        ? 'Évolution mensuelle des ventes (DH)'
                        : 'Évolution journalière des ventes (DH)',
                    _SalesChart(
                      key: ValueKey(_days),
                      points: _points(d['daily'] as List),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _pair(
                    _panel(
                      'Commandes par statut',
                      _StatusDonut(
                        points: _points(d['statuses'] as List),
                        label: _status,
                      ),
                    ),
                    _panel(
                      'Articles vendus par catégorie',
                      _CategoryBars(points: _points(d['categories'] as List)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _panel(
                    'Top 10 · Articles les plus vendus',
                    _ranking(_points(d['top'] as List)),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Dernières commandes',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  if ((d['recent'] as List).isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('Aucune commande enregistrée.'),
                    ),
                  for (final r in d['recent'] as List)
                    Card(
                      child: ListTile(
                        title: Text('Commande #${r['id']} · ${r['login']}'),
                        subtitle: Text(
                          '${r['created_at']} UTC · ${_status(r['status'] as String)}',
                        ),
                        trailing: Text(formatPrice(r['total_cents'] as int)),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      );
    },
  );
}

class _Point {
  const _Point(this.label, this.value);
  final String label;
  final int value;
}

class _SalesChart extends StatefulWidget {
  const _SalesChart({super.key, required this.points});
  final List<_Point> points;
  @override
  State<_SalesChart> createState() => _SalesChartState();
}

class _SalesChartState extends State<_SalesChart> {
  int? _selected;
  bool _bars = false;
  void _pick(double x, double width) {
    if (widget.points.isEmpty || width <= 58) {
      return;
    }
    final index = ((x - 46) / (width - 58) * (widget.points.length - 1))
        .round()
        .clamp(0, widget.points.length - 1)
        .toInt();
    if (index != _selected) {
      setState(() => _selected = index);
    }
  }

  @override
  Widget build(BuildContext context) {
    final points = widget.points;
    if (points.isEmpty) return const Text('Aucune donnée disponible.');
    final selected = (_selected ?? points.length - 1)
        .clamp(0, points.length - 1)
        .toInt();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            ChoiceChip(
              label: const Text('Courbe'),
              selected: !_bars,
              onSelected: (_) => setState(() => _bars = false),
            ),
            ChoiceChip(
              label: const Text('Histogramme'),
              selected: _bars,
              onSelected: (_) => setState(() => _bars = true),
            ),
            Text(
              '${points[selected].label} · ${formatPrice(points[selected].value)}',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ],
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, constraints) => MouseRegion(
            onHover: (e) => _pick(e.localPosition.dx, constraints.maxWidth),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (e) => _pick(e.localPosition.dx, constraints.maxWidth),
              onHorizontalDragUpdate: (e) =>
                  _pick(e.localPosition.dx, constraints.maxWidth),
              child: SizedBox(
                height: 230,
                width: double.infinity,
                child: CustomPaint(
                  painter: _SalesPainter(
                    points,
                    selected,
                    _bars,
                    Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          points.every((p) => p.value == 0)
              ? 'Aucune vente sur cette période.'
              : 'Survolez ou touchez le graphique pour consulter une date.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}

class _SalesPainter extends CustomPainter {
  _SalesPainter(this.points, this.selected, this.bars, this.labelColor);
  final List<_Point> points;
  final int selected;
  final bool bars;
  final Color labelColor;
  static const ink = Color(0xFF34594A);
  void _text(Canvas canvas, String value, Offset at, {double maxWidth = 70}) {
    final tp = TextPainter(
      text: TextSpan(
        text: value,
        style: TextStyle(color: labelColor, fontSize: 10),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: maxWidth);
    tp.paint(canvas, at);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty || size.width <= 80 || size.height <= 50) return;
    const left = 46.0;
    const top = 12.0;
    final right = size.width - 12;
    final bottom = size.height - 30;
    final width = right - left;
    final height = bottom - top;
    final maximum = points.fold<int>(100, (m, p) => math.max(m, p.value));
    double x(int i) => points.length == 1
        ? (left + right) / 2
        : left + width * i / (points.length - 1);
    double y(int i) => bottom - height * points[i].value / maximum;
    for (int i = 0; i <= 4; i++) {
      final yy = bottom - height * i / 4;
      canvas.drawLine(
        Offset(left, yy),
        Offset(right, yy),
        Paint()..color = const Color(0xFFE3E8E4),
      );
      _text(
        canvas,
        (maximum * i / 400).toStringAsFixed(0),
        Offset(0, yy - 6),
        maxWidth: 43,
      );
    }
    final tick = math.max(
      1,
      (points.length / math.max(2, (width / 68).floor())).ceil(),
    );
    for (int i = 0; i < points.length; i++) {
      if (i % tick == 0 || i == points.length - 1) {
        if (i != points.length - 1 && points.length - 1 - i < tick && i != 0) {
          continue;
        }
        final label = points[i].label;
        final short = label.length == 10 ? label.substring(5) : label;
        _text(
          canvas,
          short,
          Offset(
            (x(i) - 20).clamp(0.0, size.width - 48).toDouble(),
            bottom + 10,
          ),
          maxWidth: 48,
        );
      }
    }
    if (bars) {
      final bw = math.min(28.0, width / math.max(1, points.length) * .64);
      for (int i = 0; i < points.length; i++) {
        final l = math.max(left, x(i) - bw / 2);
        final r = math.min(right, x(i) + bw / 2);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTRB(l, y(i), r, bottom),
            const Radius.circular(3),
          ),
          Paint()..color = i == selected ? const Color(0xFFC49A6C) : ink,
        );
      }
    } else {
      final line = Path()..moveTo(x(0), y(0));
      for (int i = 1; i < points.length; i++) {
        line.lineTo(x(i), y(i));
      }
      final area = Path.from(line)
        ..lineTo(x(points.length - 1), bottom)
        ..lineTo(x(0), bottom)
        ..close();
      canvas.drawPath(area, Paint()..color = const Color(0x1834594A));
      canvas.drawPath(
        line,
        Paint()
          ..color = ink
          ..strokeWidth = 2.5
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round,
      );
    }
    canvas.drawLine(
      Offset(x(selected), top),
      Offset(x(selected), bottom),
      Paint()
        ..color = const Color(0xFFC49A6C)
        ..strokeWidth = 1,
    );
    canvas.drawCircle(
      Offset(x(selected), y(selected)),
      4,
      Paint()..color = ink,
    );
  }

  @override
  bool shouldRepaint(covariant _SalesPainter old) =>
      old.points != points ||
      old.selected != selected ||
      old.bars != bars ||
      old.labelColor != labelColor;
}

const _statusColors = <String, Color>{
  'confirmed': Color(0xFF8AA49A),
  'preparing': Color(0xFFC49A6C),
  'shipped': Color(0xFF658BA5),
  'delivered': Color(0xFF34594A),
  'cancelled': Color(0xFFB65F61),
};

class _StatusDonut extends StatelessWidget {
  const _StatusDonut({required this.points, required this.label});
  final List<_Point> points;
  final String Function(String) label;
  @override
  Widget build(BuildContext context) {
    final total = points.fold<int>(0, (sum, p) => sum + p.value);
    return Column(
      children: [
        SizedBox(
          width: 160,
          height: 160,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned.fill(
                child: CustomPaint(painter: _DonutPainter(points, total)),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '$total',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const Text('Commandes'),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        for (final key in _statusColors.keys)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                Container(
                  width: 11,
                  height: 11,
                  decoration: BoxDecoration(
                    color: _statusColors[key],
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(child: Text(label(key))),
                Text(
                  '${points.where((p) => p.label == key).fold<int>(0, (s, p) => s + p.value)}',
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _DonutPainter extends CustomPainter {
  _DonutPainter(this.points, this.total);
  final List<_Point> points;
  final int total;
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromCircle(
      center: Offset(size.width / 2, size.height / 2),
      radius: math.min(size.width, size.height) / 2 - 15,
    );
    final brush = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 23;
    canvas.drawArc(
      rect,
      0,
      2 * math.pi,
      false,
      brush..color = const Color(0xFFE8EDE8),
    );
    if (total == 0) return;
    double start = -math.pi / 2;
    for (final p in points) {
      final angle = 2 * math.pi * p.value / total;
      canvas.drawArc(
        rect,
        start,
        angle,
        false,
        brush..color = _statusColors[p.label] ?? const Color(0xFF999999),
      );
      start += angle;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter old) =>
      old.points != points || old.total != total;
}

class _CategoryBars extends StatelessWidget {
  const _CategoryBars({required this.points});
  final List<_Point> points;
  @override
  Widget build(BuildContext context) {
    if (points.isEmpty) return const Text('Aucune vente enregistrée.');
    final maximum = points.fold<int>(1, (m, p) => math.max(m, p.value));
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final p in points)
            SizedBox(
              width: 76,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${p.value}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  Tooltip(
                    message: '${p.label} : ${p.value} article(s)',
                    child: Container(
                      width: 32,
                      height: 150.0 * p.value / maximum,
                      decoration: const BoxDecoration(
                        color: Color(0xFF34594A),
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(5),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    p.label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
