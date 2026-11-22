import 'package:flutter/material.dart';

import '../logistics_api.dart';
import '../ui/tokens.dart';
import '../ui/widgets.dart';

/// Read-only catalog of rental items that currently have available stock.
/// Items with zero stock are hidden. No decorative icons: a clean, grouped
/// list with right-aligned, tabular prices.
class RentalCatalogScreen extends StatefulWidget {
  const RentalCatalogScreen({super.key});

  @override
  State<RentalCatalogScreen> createState() => _RentalCatalogScreenState();
}

class _RentalCatalogScreenState extends State<RentalCatalogScreen> {
  static const _categories = ['All', 'Equipment', 'Cover & Tela'];
  static const _pad = EdgeInsets.fromLTRB(
    FinSpace.x16,
    FinSpace.x4,
    FinSpace.x16,
    FinSpace.x24,
  );

  List<InventoryItem>? _items;
  Object? _error;
  bool _loading = true;
  String _category = 'All';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = _withStock(await listPublicRentalItems());
      if (!mounted) return;
      setState(() {
        _items = items;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  Future<void> _refresh() async {
    try {
      final items = _withStock(await listPublicRentalItems());
      if (!mounted) return;
      setState(() {
        _items = items;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    }
  }

  List<InventoryItem> _withStock(List<InventoryItem> items) {
    return items
        .where((i) => (double.tryParse(i.availableQuantity) ?? 0) > 0)
        .toList();
  }

  List<InventoryItem> get _visible {
    final items = _items ?? const <InventoryItem>[];
    if (_category == 'All') return items;
    final value = _category == 'Equipment' ? 'EQUIPMENT' : 'COVER_AND_TELA';
    return items.where((i) => i.category == value).toList();
  }

  @override
  Widget build(BuildContext context) {
    final count = _visible.length;
    return Scaffold(
      backgroundColor: FinColors.page,
      body: SafeArea(
        child: Column(
          children: [
            FinAppBar(
              title: 'Available for Rent',
              subtitle: _loading
                  ? 'Loading…'
                  : '$count ${count == 1 ? 'item' : 'items'}',
              bottom: FinFilterBar(
                options: _categories,
                selected: _category,
                onSelected: (value) => setState(() => _category = value),
              ),
            ),
            Expanded(child: _body()),
          ],
        ),
      ),
    );
  }

  Widget _body() {
    if (_loading) return const SkeletonList();

    if (_error != null) {
      return RefreshIndicator(
        onRefresh: _refresh,
        color: FinColors.blue,
        child: ListView(
          padding: _pad,
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            EmptyRow(
              title: 'Could not load items',
              subtitle: _error.toString(),
              action: TextButton(
                onPressed: _load,
                child: const Text('Retry'),
              ),
            ),
          ],
        ),
      );
    }

    if (_visible.isEmpty) {
      return RefreshIndicator(
        onRefresh: _refresh,
        color: FinColors.blue,
        child: ListView(
          padding: _pad,
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            EmptyRow(
              title: _category == 'All'
                  ? 'No items available'
                  : 'No $_category items available',
              subtitle: 'Items with available stock will appear here.',
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _refresh,
      color: FinColors.blue,
      child: ListView(
        padding: _pad,
        physics: const AlwaysScrollableScrollPhysics(),
        children: _sections(),
      ),
    );
  }

  List<Widget> _sections() {
    final groups = <String, List<InventoryItem>>{};
    for (final item in _visible) {
      groups.putIfAbsent(item.category, () => []).add(item);
    }

    const order = ['EQUIPMENT', 'COVER_AND_TELA'];
    final widgets = <Widget>[];
    for (final key in order) {
      final items = groups[key];
      if (items == null || items.isEmpty) continue;
      if (_category == 'All') {
        widgets.add(SectionLabel(_categoryLabel(key)));
      } else if (widgets.isNotEmpty) {
        widgets.add(const SizedBox(height: FinSpace.x8));
      }
      widgets.add(ListGroup(children: [for (final item in items) _row(item)]));
    }
    return widgets;
  }

  Widget _row(InventoryItem item) {
    return ListRow(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: FinText.rowTitle,
                ),
                const SizedBox(height: 3),
                Text(
                  '${item.availableQuantity} ${item.unit} available',
                  style: FinText.meta,
                ),
              ],
            ),
          ),
          const SizedBox(width: FinSpace.x12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Money('₱${item.price}'),
              const SizedBox(height: 2),
              Text('per ${item.unit}', style: FinText.meta),
            ],
          ),
        ],
      ),
    );
  }
}

String _categoryLabel(String category) => switch (category) {
      'EQUIPMENT' => 'Equipment',
      'COVER_AND_TELA' => 'Cover & Tela',
      _ => category.replaceAll('_', ' '),
    };
