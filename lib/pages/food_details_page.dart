import 'package:flutter/material.dart';

import '../app/config.dart';
import '../app/theme.dart';
import '../models/food_item.dart';
import '../services/catalog_store.dart';
import '../widgets/common.dart';
import '../services/voice_service.dart';
import '../widgets/food_widgets.dart';
import '../widgets/voice_assistant.dart';

class FoodDetailsPage extends StatefulWidget {
  final String itemId;
  const FoodDetailsPage({super.key, required this.itemId});

  @override
  State<FoodDetailsPage> createState() => _FoodDetailsPageState();
}

class _FoodDetailsPageState extends State<FoodDetailsPage> {
  int _qty = 1;
  FoodItem? _voiceItem;

  @override
  void dispose() {
    if (_voiceItem != null) VoiceContext.hideItem(_voiceItem!);
    super.dispose();
  }

  static const _tagInfo = {
    FoodTag.vegetarian: ('Vegetarian', Icons.eco_outlined, AppColors.success),
    FoodTag.vegan: ('Vegan', Icons.spa_outlined, AppColors.success),
    FoodTag.spicy: ('Spicy', Icons.local_fire_department_outlined, AppColors.danger),
    FoodTag.sharing: ('Great for sharing', Icons.groups_outlined, AppColors.ink),
    FoodTag.light: ('Light', Icons.wb_sunny_outlined, AppColors.accent),
  };
  static const _allergenLabels = {
    FoodTag.gluten: 'Gluten',
    FoodTag.dairy: 'Dairy',
    FoodTag.nuts: 'Nuts',
    FoodTag.egg: 'Egg',
    FoodTag.seafood: 'Seafood',
  };

  @override
  Widget build(BuildContext context) {
    final catalog = CatalogStore.instance;
    final item = catalog.itemById(widget.itemId);
    if (item == null) {
      return Scaffold(appBar: AppBar(), body: const EmptyState(icon: Icons.no_food_outlined, title: 'This dish is no longer available'));
    }
    final restaurant = catalog.restaurantById(item.restaurantId);
    // Lets voice commands like "read this" / "add to cart" act on this dish.
    VoiceContext.showItem(item);
    _voiceItem = item;
    final size = MediaQuery.sizeOf(context);
    final allergens = item.tags.where(_allergenLabels.containsKey).map((t) => _allergenLabels[t]!).toList();

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            expandedHeight: (size.height * 0.42).clamp(260, 420),
            backgroundColor: Colors.white,
            leading: Padding(
              padding: const EdgeInsets.all(6),
              child: CircleAvatar(
                backgroundColor: Colors.white.withValues(alpha: 0.92),
                child: const BackButton(color: AppColors.ink),
              ),
            ),
            actions: [
              _RoundAction(child: ReadAloudButton(text: (ar) => VoiceText.item(item, ar))),
              const _RoundAction(child: VoiceMicButton()),
              Padding(padding: const EdgeInsets.symmetric(horizontal: 6), child: FavoriteHeart(itemId: item.id)),
              const Padding(padding: EdgeInsets.only(right: 6), child: CartIconButton()),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: Hero(
                tag: 'food-${item.id}',
                child: SmartImage(item.imgUrl, fallbackIcon: Icons.fastfood_rounded),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: MaxWidth(
              maxWidth: 760,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
                child: FadeInUp(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(item.name, style: Theme.of(context).textTheme.headlineSmall!.copyWith(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    if (restaurant != null)
                      InkWell(
                        onTap: () => openRestaurant(context, restaurant),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          const Icon(Icons.storefront_rounded, size: 16, color: AppColors.primary),
                          const SizedBox(width: 4),
                          Text(restaurant.name, style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600)),
                          const Icon(Icons.chevron_right_rounded, size: 18, color: AppColors.primary),
                        ]),
                      ),
                    const SizedBox(height: 18),
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
                      child: IntrinsicHeight(
                        child: Row(children: [
                          _Prop('Price', formatMoney(item.price)),
                          const VerticalDivider(),
                          _Prop('Calories', item.calories > 0 ? '${item.calories} kcal' : '—'),
                          const VerticalDivider(),
                          _Prop('Prep time', '${item.prepMinutes} min'),
                        ]),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      for (final t in item.tags.where(_tagInfo.containsKey))
                        Pill(_tagInfo[t]!.$1, icon: _tagInfo[t]!.$2, color: _tagInfo[t]!.$3),
                    ]),
                    const SizedBox(height: 14),
                    Text('About this dish', style: Theme.of(context).textTheme.titleMedium!.copyWith(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 6),
                    Text(item.description.isEmpty ? 'A house favorite at ${restaurant?.name ?? 'this restaurant'}.' : item.description,
                        style: const TextStyle(color: AppColors.muted, fontSize: 15, height: 1.5)),
                    const SizedBox(height: 14),
                    Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Icon(Icons.info_outline_rounded, size: 18, color: AppColors.muted),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          allergens.isEmpty ? 'No common allergens listed.' : 'Contains: ${allergens.join(', ')}',
                          style: const TextStyle(color: AppColors.muted),
                        ),
                      ),
                    ]),
                  ]),
                ),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          decoration: BoxDecoration(
            color: Colors.white,
            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.06), blurRadius: 16, offset: const Offset(0, -4))],
          ),
          child: MaxWidth(
            maxWidth: 760,
            child: Row(children: [
              QuantityStepper(value: _qty, onChanged: (v) => setState(() => _qty = v)),
              const SizedBox(width: 16),
              Expanded(
                child: ElevatedButton(
                  onPressed: () {
                    addToCartWithFeedback(context, item, quantity: _qty);
                    setState(() => _qty = 1);
                  },
                  child: FittedBox(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      child: Text('Add to cart · ${formatMoney(item.price * _qty)}', key: ValueKey(_qty)),
                    ),
                  ),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// White circle so app bar icons stay visible on top of the food photo.
class _RoundAction extends StatelessWidget {
  final Widget child;
  const _RoundAction({required this.child});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: CircleAvatar(
          radius: 20,
          backgroundColor: Colors.white.withValues(alpha: 0.92),
          child: IconTheme(data: const IconThemeData(color: AppColors.ink), child: child),
        ),
      );
}

class _Prop extends StatelessWidget {
  final String label;
  final String value;
  const _Prop(this.label, this.value);

  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(children: [
          Text(label, style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
          const SizedBox(height: 4),
          Text(value, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
        ]),
      );
}
