import 'package:flutter/material.dart';

import '../app/config.dart';
import '../app/theme.dart';
import '../models/restaurant.dart';
import '../services/catalog_store.dart';
import '../widgets/common.dart';
import '../services/voice_service.dart';
import '../widgets/food_widgets.dart';
import '../widgets/voice_assistant.dart';

class RestaurantPage extends StatefulWidget {
  final String restaurantId;
  const RestaurantPage({super.key, required this.restaurantId});

  @override
  State<RestaurantPage> createState() => _RestaurantPageState();
}

class _RestaurantPageState extends State<RestaurantPage> {
  String _filter = 'all';
  Restaurant? _voiceRestaurant;

  @override
  void dispose() {
    if (_voiceRestaurant != null) VoiceContext.hideRestaurant(_voiceRestaurant!);
    super.dispose();
  }

  static const _filters = [
    ('all', 'All'),
    ('mains', 'Mains'),
    ('vegetarian', 'Vegetarian'),
    ('side', 'Sides'),
    ('sweet', 'Desserts'),
    ('drink', 'Drinks'),
    ('sharing', 'For sharing'),
  ];

  @override
  Widget build(BuildContext context) {
    final catalog = CatalogStore.instance;
    return ListenableBuilder(
      listenable: catalog,
      builder: (context, _) {
        final r = catalog.restaurantById(widget.restaurantId);
        if (r == null) {
          return Scaffold(appBar: AppBar(), body: const EmptyState(icon: Icons.storefront_outlined, title: 'Restaurant not found'));
        }
        VoiceContext.showRestaurant(r);
        _voiceRestaurant = r;
        final all = catalog.itemsFor(r.id);
        final items = all.where((i) {
          switch (_filter) {
            case 'all':
              return true;
            case 'mains':
              return !i.has('side') && !i.has('sweet') && !i.has('drink') && !i.has('sharing');
            default:
              return i.has(_filter);
          }
        }).toList();
        final available = _filters.where((f) => f.$1 == 'all' || all.any((i) => f.$1 == 'mains' ? true : i.has(f.$1))).toList();

        return Scaffold(
          body: CustomScrollView(
            slivers: [
              SliverAppBar(
                pinned: true,
                expandedHeight: 230,
                actions: [
                  ReadAloudButton(text: (ar) => VoiceText.restaurant(r, ar)),
                  const VoiceMicButton(),
                  const CartIconButton(),
                ],
                flexibleSpace: FlexibleSpaceBar(
                  title: Text(r.name, style: const TextStyle(color: AppColors.ink, fontWeight: FontWeight.w700)),
                  titlePadding: const EdgeInsetsDirectional.only(start: 56, bottom: 14),
                  background: Container(
                    color: Colors.white,
                    padding: const EdgeInsets.fromLTRB(24, 70, 24, 56),
                    child: Hero(
                      tag: 'rest-${r.id}',
                      child: SmartImage(r.imgUrl, fit: BoxFit.contain, fallbackIcon: Icons.storefront_rounded),
                    ),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: MaxWidth(
                  maxWidth: 900,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      if (r.description.isNotEmpty)
                        Text(r.description, style: const TextStyle(color: AppColors.muted, fontSize: 15)),
                      const SizedBox(height: 12),
                      Wrap(spacing: 8, runSpacing: 8, children: [
                        for (final c in r.cuisines) Pill(c, icon: Icons.restaurant_menu_rounded),
                        if (r.area.isNotEmpty) Pill(r.area, icon: Icons.location_on_outlined, color: AppColors.ink),
                        if (r.offers(ServiceMode.delivery))
                          Pill('${r.deliveryMinutes} min · ${formatMoney(r.deliveryFee)} delivery', icon: Icons.delivery_dining_rounded, color: AppColors.success),
                        for (final s in r.services.where((s) => s != ServiceMode.delivery))
                          Pill(ServiceMode.label(s), icon: s == ServiceMode.takeaway ? Icons.shopping_bag_outlined : Icons.table_restaurant_outlined, color: AppColors.muted),
                      ]),
                      if (r.deliveryAreas.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Text('Delivers to: ${[r.area, ...r.deliveryAreas].join(', ')}', style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
                      ],
                      const SizedBox(height: 16),
                      SizedBox(
                        height: 40,
                        child: ListView(scrollDirection: Axis.horizontal, children: [
                          for (final f in available)
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ChoiceChip(
                                label: Text(f.$2),
                                selected: _filter == f.$1,
                                onSelected: (_) => setState(() => _filter = f.$1),
                              ),
                            ),
                        ]),
                      ),
                    ]),
                  ),
                ),
              ),
              if (items.isEmpty)
                const SliverToBoxAdapter(child: EmptyState(icon: Icons.no_food_outlined, title: 'Nothing here yet'))
              else
                SliverList.separated(
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, i) => MaxWidth(
                    maxWidth: 900,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: FadeInUp(key: ValueKey(items[i].id), delay: FadeInUp.stagger(i), child: FoodTile(item: items[i])),
                    ),
                  ),
                ),
              const SliverToBoxAdapter(child: SizedBox(height: 32)),
            ],
          ),
        );
      },
    );
  }
}
