import 'package:flutter/material.dart';

import '../../app/config.dart';
import '../../app/theme.dart';
import '../../models/food_item.dart';
import '../../services/auth_service.dart';
import '../../services/catalog_store.dart';
import '../../widgets/common.dart';
import 'manage_restaurants_page.dart';

class ManageItemsPage extends StatefulWidget {
  const ManageItemsPage({super.key});

  @override
  State<ManageItemsPage> createState() => _ManageItemsPageState();
}

class _ManageItemsPageState extends State<ManageItemsPage> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final catalog = CatalogStore.instance;
    return ListenableBuilder(
      listenable: catalog,
      builder: (context, _) {
        final q = _search.text.trim().toLowerCase();
        final editable = !catalog.usingSeed;
        return Scaffold(
          appBar: AppBar(title: Text('Menu items (${catalog.allItems.length})')),
          floatingActionButton: editable
              ? FloatingActionButton.extended(
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ItemFormPage())),
                  icon: const Icon(Icons.add),
                  label: const Text('Add item'),
                )
              : null,
          body: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
            children: [
              MaxWidth(
                maxWidth: 900,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (!editable)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 12),
                      child: Text('Load the starter catalog from the dashboard before editing.', style: TextStyle(color: AppColors.danger)),
                    ),
                  TextField(
                    controller: _search,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(hintText: 'Search items', prefixIcon: Icon(Icons.search)),
                  ),
                  const SizedBox(height: 12),
                  for (final r in catalog.allRestaurants)
                    Builder(builder: (context) {
                      final items = catalog.allItems
                          .where((i) => i.restaurantId == r.id && (q.isEmpty || i.name.toLowerCase().contains(q)))
                          .toList();
                      if (items.isEmpty && q.isNotEmpty) return const SizedBox.shrink();
                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
                        child: ExpansionTile(
                          shape: const Border(),
                          initiallyExpanded: q.isNotEmpty,
                          leading: SmartImage(r.imgUrl, width: 40, height: 40, fit: BoxFit.contain, borderRadius: BorderRadius.circular(8)),
                          title: Text(r.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                          subtitle: Text('${items.length} items'),
                          children: [
                            for (final i in items)
                              ListTile(
                                leading: SmartImage(i.imgUrl, width: 48, height: 48, borderRadius: BorderRadius.circular(10)),
                                title: Text(i.name, style: TextStyle(color: i.available ? AppColors.ink : AppColors.muted)),
                                subtitle: Text('${formatMoney(i.price)}${i.available ? '' : ' · unavailable'}'),
                                trailing: editable
                                    ? Row(mainAxisSize: MainAxisSize.min, children: [
                                        Switch(
                                          value: i.available,
                                          onChanged: (v) async {
                                            try {
                                              await catalog.saveItem(i.copyWith(available: v));
                                            } catch (e) {
                                              if (context.mounted) showAppSnack(context, authErrorMessage(e), error: true);
                                            }
                                          },
                                        ),
                                        IconButton(
                                          tooltip: 'Delete',
                                          icon: const Icon(Icons.delete_outline, color: AppColors.danger),
                                          onPressed: () async {
                                            if (!await confirmDialog(context, title: 'Delete ${i.name}?', message: 'This permanently removes the item from the menu.', confirm: 'Delete', destructive: true)) return;
                                            try {
                                              await catalog.deleteItem(i.id);
                                              if (context.mounted) showAppSnack(context, '${i.name} deleted');
                                            } catch (e) {
                                              if (context.mounted) showAppSnack(context, authErrorMessage(e), error: true);
                                            }
                                          },
                                        ),
                                      ])
                                    : null,
                                onTap: editable
                                    ? () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ItemFormPage(existing: i)))
                                    : null,
                              ),
                          ],
                        ),
                      );
                    }),
                ]),
              ),
            ],
          ),
        );
      },
    );
  }
}

class ItemFormPage extends StatefulWidget {
  final FoodItem? existing;
  const ItemFormPage({super.key, this.existing});

  @override
  State<ItemFormPage> createState() => _ItemFormPageState();
}

class _ItemFormPageState extends State<ItemFormPage> {
  final _key = GlobalKey<FormState>();
  late final TextEditingController _name, _img, _price, _desc, _cal, _prep;
  String? _restaurantId;
  late Set<String> _tags;
  bool _available = true;
  bool _saving = false;

  static const _tagOptions = {
    FoodTag.chicken: 'Chicken',
    FoodTag.beef: 'Meat',
    FoodTag.seafood: 'Seafood',
    FoodTag.vegetarian: 'Vegetarian',
    FoodTag.vegan: 'Vegan',
    FoodTag.spicy: 'Spicy',
    FoodTag.light: 'Light',
    FoodTag.sweet: 'Dessert',
    FoodTag.drink: 'Drink',
    FoodTag.side: 'Side',
    FoodTag.sharing: 'Sharing',
  };
  static const _allergenOptions = {
    FoodTag.gluten: 'Gluten',
    FoodTag.dairy: 'Dairy',
    FoodTag.nuts: 'Nuts',
    FoodTag.egg: 'Egg',
  };

  @override
  void initState() {
    super.initState();
    final i = widget.existing;
    _name = TextEditingController(text: i?.name ?? '');
    _img = TextEditingController(text: i?.imgUrl ?? '');
    _price = TextEditingController(text: i == null ? '' : i.price.toStringAsFixed(i.price % 1 == 0 ? 0 : 2));
    _desc = TextEditingController(text: i?.description ?? '');
    _cal = TextEditingController(text: i == null || i.calories == 0 ? '' : '${i.calories}');
    _prep = TextEditingController(text: '${i?.prepMinutes ?? 15}');
    _restaurantId = i?.restaurantId;
    _tags = {...(i?.tags ?? const [])};
    _available = i?.available ?? true;
  }

  @override
  void dispose() {
    for (final c in [_name, _img, _price, _desc, _cal, _prep]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_key.currentState!.validate()) return;
    final item = FoodItem(
      id: widget.existing?.id ?? '',
      name: _name.text.trim(),
      imgUrl: _img.text.trim(),
      price: double.parse(_price.text.trim()),
      restaurantId: _restaurantId!,
      description: _desc.text.trim(),
      tags: _tags.toList(),
      calories: int.tryParse(_cal.text.trim()) ?? 0,
      prepMinutes: int.tryParse(_prep.text.trim()) ?? 15,
      available: _available,
    );
    setState(() => _saving = true);
    try {
      await CatalogStore.instance.saveItem(item, isNew: widget.existing == null);
      if (!mounted) return;
      showAppSnack(context, widget.existing == null ? 'Item added' : 'Item updated');
      Navigator.of(context).pop();
    } catch (e) {
      if (mounted) showAppSnack(context, authErrorMessage(e), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final restaurants = CatalogStore.instance.allRestaurants;
    Widget chips(Map<String, String> opts) => Wrap(spacing: 8, runSpacing: 8, children: [
          for (final e in opts.entries)
            FilterChip(
              label: Text(e.value),
              selected: _tags.contains(e.key),
              onSelected: (v) => setState(() => v ? _tags.add(e.key) : _tags.remove(e.key)),
            ),
        ]);
    return Scaffold(
      appBar: AppBar(title: Text(widget.existing == null ? 'New menu item' : 'Edit menu item')),
      body: Form(
        key: _key,
        child: ListView(padding: const EdgeInsets.all(20), children: [
          MaxWidth(
            maxWidth: 680,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Center(child: ValueListenableBuilder(
                valueListenable: _img,
                builder: (_, v, __) => SmartImage(v.text.trim(), width: 140, height: 110, borderRadius: BorderRadius.circular(16)),
              )),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                value: _restaurantId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Restaurant'),
                items: [for (final r in restaurants) DropdownMenuItem(value: r.id, child: Text(r.name))],
                onChanged: (v) => setState(() => _restaurantId = v),
                validator: (v) => v == null ? 'Choose a restaurant' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(controller: _name, decoration: const InputDecoration(labelText: 'Name'), validator: (v) => (v ?? '').trim().isEmpty ? 'Required' : null),
              const SizedBox(height: 12),
              TextFormField(controller: _img, decoration: const InputDecoration(labelText: 'Image URL'), validator: validateImageUrl),
              const SizedBox(height: 12),
              TextFormField(controller: _desc, maxLines: 3, decoration: const InputDecoration(labelText: 'Description')),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                  child: TextFormField(
                    controller: _price,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Price (EGP)'),
                    validator: (v) {
                      final d = double.tryParse(v?.trim() ?? '');
                      if (d == null || d <= 0) return 'Enter a price > 0';
                      if (d > 100000) return 'Too high';
                      return null;
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(child: TextFormField(controller: _cal, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Calories (kcal)'))),
                const SizedBox(width: 12),
                Expanded(child: TextFormField(controller: _prep, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Prep (min)'))),
              ]),
              const SizedBox(height: 16),
              const Text('Tags (used for filters and the assistant)', style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              chips(_tagOptions),
              const SizedBox(height: 16),
              const Text('Contains allergens', style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              chips(_allergenOptions),
              SwitchListTile(
                value: _available,
                onChanged: (v) => setState(() => _available = v),
                title: const Text('Available to order'),
                contentPadding: EdgeInsets.zero,
              ),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: _saving ? null : _save,
                child: _saving ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white)) : const Text('Save'),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}
