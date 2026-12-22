import 'package:flutter/material.dart';

import '../../app/config.dart';
import '../../app/theme.dart';
import '../../models/restaurant.dart';
import '../../services/auth_service.dart';
import '../../services/catalog_store.dart';
import '../../widgets/common.dart';

String? validateImageUrl(String? v) {
  final s = v?.trim() ?? '';
  if (s.isEmpty) return 'Please enter an image URL';
  if (s.startsWith('assets/')) return null;
  final uri = Uri.tryParse(s);
  if (uri == null || !(uri.isScheme('http') || uri.isScheme('https')) || uri.host.isEmpty) return 'Enter a valid http(s) URL';
  return null;
}

List<String> splitList(String s) => s.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();

class ManageRestaurantsPage extends StatelessWidget {
  const ManageRestaurantsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final catalog = CatalogStore.instance;
    return ListenableBuilder(
      listenable: catalog,
      builder: (context, _) {
        final list = catalog.allRestaurants;
        return Scaffold(
          appBar: AppBar(title: Text('Restaurants (${list.length})')),
          floatingActionButton: catalog.usingSeed
              ? null
              : FloatingActionButton.extended(
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const RestaurantFormPage())),
                  icon: const Icon(Icons.add),
                  label: const Text('Add restaurant'),
                ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
            children: [
              if (catalog.usingSeed)
                const Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: Text('Load the starter catalog from the dashboard before editing.', style: TextStyle(color: AppColors.danger)),
                ),
              for (final r in list)
                MaxWidth(
                  maxWidth: 900,
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                      leading: SmartImage(r.imgUrl, width: 52, height: 52, fit: BoxFit.contain, borderRadius: BorderRadius.circular(10)),
                      title: Text(r.name, style: TextStyle(fontWeight: FontWeight.w700, color: r.active ? AppColors.ink : AppColors.muted)),
                      subtitle: Text(
                        '${r.cuisines.join(', ')} · ${r.area}\n${catalog.allItems.where((i) => i.restaurantId == r.id).length} items · '
                        'delivery ${formatMoney(r.deliveryFee)} · ${r.deliveryMinutes} min${r.active ? '' : ' · HIDDEN'}',
                      ),
                      isThreeLine: true,
                      trailing: catalog.usingSeed
                          ? null
                          : Row(mainAxisSize: MainAxisSize.min, children: [
                              Switch(
                                value: r.active,
                                onChanged: (v) async {
                                  try {
                                    await catalog.saveRestaurant(r.copyWith(active: v));
                                  } catch (e) {
                                    if (context.mounted) showAppSnack(context, authErrorMessage(e), error: true);
                                  }
                                },
                              ),
                              IconButton(
                                tooltip: 'Delete',
                                icon: const Icon(Icons.delete_outline, color: AppColors.danger),
                                onPressed: () async {
                                  final ok = await confirmDialog(context,
                                      title: 'Delete ${r.name}?',
                                      message: 'This permanently deletes the restaurant and all of its menu items. Past orders are kept.',
                                      confirm: 'Delete',
                                      destructive: true);
                                  if (!ok) return;
                                  try {
                                    await catalog.deleteRestaurant(r.id);
                                    if (context.mounted) showAppSnack(context, '${r.name} deleted');
                                  } catch (e) {
                                    if (context.mounted) showAppSnack(context, authErrorMessage(e), error: true);
                                  }
                                },
                              ),
                            ]),
                      onTap: catalog.usingSeed
                          ? null
                          : () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => RestaurantFormPage(existing: r))),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class RestaurantFormPage extends StatefulWidget {
  final Restaurant? existing;
  const RestaurantFormPage({super.key, this.existing});

  @override
  State<RestaurantFormPage> createState() => _RestaurantFormPageState();
}

class _RestaurantFormPageState extends State<RestaurantFormPage> {
  final _key = GlobalKey<FormState>();
  late final TextEditingController _name, _img, _cuisines, _area, _areas, _fee, _minutes, _desc, _sort;
  late Set<String> _services;
  bool _active = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final r = widget.existing;
    _name = TextEditingController(text: r?.name ?? '');
    _img = TextEditingController(text: r?.imgUrl ?? '');
    _cuisines = TextEditingController(text: r?.cuisines.join(', ') ?? '');
    _area = TextEditingController(text: r?.area ?? '');
    _areas = TextEditingController(text: r?.deliveryAreas.join(', ') ?? '');
    _fee = TextEditingController(text: r == null ? '20' : r.deliveryFee.toStringAsFixed(r.deliveryFee % 1 == 0 ? 0 : 2));
    _minutes = TextEditingController(text: '${r?.deliveryMinutes ?? 30}');
    _desc = TextEditingController(text: r?.description ?? '');
    _sort = TextEditingController(text: '${r?.sortOrder ?? CatalogStore.instance.allRestaurants.length}');
    _services = {...(r?.services ?? ServiceMode.all)};
    _active = r?.active ?? true;
  }

  @override
  void dispose() {
    for (final c in [_name, _img, _cuisines, _area, _areas, _fee, _minutes, _desc, _sort]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_key.currentState!.validate()) return;
    if (_services.isEmpty) {
      showAppSnack(context, 'Select at least one service option', error: true);
      return;
    }
    final r = Restaurant(
      id: widget.existing?.id ?? '',
      name: _name.text.trim(),
      imgUrl: _img.text.trim(),
      cuisines: splitList(_cuisines.text),
      area: _area.text.trim(),
      deliveryAreas: splitList(_areas.text),
      deliveryFee: double.parse(_fee.text.trim()),
      deliveryMinutes: int.parse(_minutes.text.trim()),
      services: ServiceMode.all.where(_services.contains).toList(),
      description: _desc.text.trim(),
      active: _active,
      sortOrder: int.tryParse(_sort.text.trim()) ?? 0,
    );
    setState(() => _saving = true);
    try {
      await CatalogStore.instance.saveRestaurant(r, isNew: widget.existing == null);
      if (!mounted) return;
      showAppSnack(context, widget.existing == null ? 'Restaurant added' : 'Restaurant updated');
      Navigator.of(context).pop();
    } catch (e) {
      if (mounted) showAppSnack(context, authErrorMessage(e), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    String? req(String? v) => (v == null || v.trim().isEmpty) ? 'Required' : null;
    String? num0(String? v) {
      final d = double.tryParse(v?.trim() ?? '');
      return d == null || d < 0 ? 'Enter a number ≥ 0' : null;
    }

    return Scaffold(
      appBar: AppBar(title: Text(widget.existing == null ? 'New restaurant' : 'Edit restaurant')),
      body: Form(
        key: _key,
        child: ListView(padding: const EdgeInsets.all(20), children: [
          MaxWidth(
            maxWidth: 680,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Center(child: ValueListenableBuilder(
                valueListenable: _img,
                builder: (_, v, __) => SmartImage(v.text.trim(), width: 110, height: 110, fit: BoxFit.contain, borderRadius: BorderRadius.circular(18)),
              )),
              const SizedBox(height: 16),
              TextFormField(controller: _name, decoration: const InputDecoration(labelText: 'Name'), validator: req),
              const SizedBox(height: 12),
              TextFormField(controller: _img, decoration: const InputDecoration(labelText: 'Logo image URL'), validator: validateImageUrl),
              const SizedBox(height: 12),
              TextFormField(controller: _desc, maxLines: 2, decoration: const InputDecoration(labelText: 'Short description')),
              const SizedBox(height: 12),
              TextFormField(controller: _cuisines, decoration: const InputDecoration(labelText: 'Cuisines (comma separated)', hintText: 'Egyptian, Grills'), validator: req),
              const SizedBox(height: 12),
              TextFormField(controller: _area, decoration: const InputDecoration(labelText: 'Location area', hintText: 'Zamalek'), validator: req),
              const SizedBox(height: 12),
              TextFormField(controller: _areas, decoration: const InputDecoration(labelText: 'Also delivers to (comma separated)', hintText: 'Dokki, Downtown')),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(child: TextFormField(controller: _fee, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Delivery fee (EGP)'), validator: num0)),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _minutes,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Delivery time (min)'),
                    validator: (v) => (int.tryParse(v?.trim() ?? '') ?? 0) <= 0 ? 'Enter minutes' : null,
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox(width: 90, child: TextFormField(controller: _sort, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Order'))),
              ]),
              const SizedBox(height: 16),
              const Text('Service options', style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Wrap(spacing: 8, children: [
                for (final m in ServiceMode.all)
                  FilterChip(
                    label: Text(ServiceMode.label(m)),
                    selected: _services.contains(m),
                    onSelected: (v) => setState(() => v ? _services.add(m) : _services.remove(m)),
                  ),
              ]),
              SwitchListTile(
                value: _active,
                onChanged: (v) => setState(() => _active = v),
                title: const Text('Visible to customers'),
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
