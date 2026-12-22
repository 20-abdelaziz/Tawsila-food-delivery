import 'package:flutter/material.dart';

import '../app/config.dart';
import '../app/theme.dart';
import '../models/food_item.dart';
import '../models/restaurant.dart';
import '../pages/cart_page.dart';
import '../pages/food_details_page.dart';
import '../pages/restaurant_page.dart';
import '../services/auth_service.dart';
import '../services/cart_store.dart';
import '../services/catalog_store.dart';
import 'common.dart';

/// Animated heart that toggles the item in the user's favorites.
class FavoriteHeart extends StatelessWidget {
  final String itemId;
  final double size;
  final bool filledBackground;
  const FavoriteHeart({super.key, required this.itemId, this.size = 20, this.filledBackground = true});

  @override
  Widget build(BuildContext context) {
    final auth = AuthService.instance;
    return ListenableBuilder(
      listenable: auth,
      builder: (context, _) {
        final fav = auth.isFavorite(itemId);
        return Material(
          color: filledBackground ? Colors.white.withValues(alpha: 0.92) : Colors.transparent,
          shape: const CircleBorder(),
          elevation: filledBackground ? 1 : 0,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () async {
              try {
                await auth.toggleFavorite(itemId);
              } catch (e) {
                if (context.mounted) showAppSnack(context, 'Could not update favorites. ${authErrorMessage(e)}', error: true);
              }
            },
            child: Padding(
              padding: EdgeInsets.all(size * 0.35),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 260),
                transitionBuilder: (c, a) => ScaleTransition(
                  scale: Tween(begin: 0.5, end: 1.0).animate(CurvedAnimation(parent: a, curve: Curves.elasticOut)),
                  child: c,
                ),
                child: Icon(
                  fav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                  key: ValueKey(fav),
                  color: fav ? AppColors.primary : AppColors.muted,
                  size: size,
                  semanticLabel: fav ? 'Remove from favorites' : 'Add to favorites',
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

void openFood(BuildContext context, FoodItem item) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => FoodDetailsPage(itemId: item.id)));

void openRestaurant(BuildContext context, Restaurant r) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => RestaurantPage(restaurantId: r.id)));

void addToCartWithFeedback(BuildContext context, FoodItem item, {int quantity = 1}) {
  CartStore.instance.add(item, quantity: quantity);
  showAppSnack(
    context,
    '${quantity > 1 ? '$quantity × ' : ''}${item.name} added to cart',
    action: SnackBarAction(
      label: 'VIEW CART',
      textColor: AppColors.accent,
      onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CartPage())),
    ),
  );
}

/// Grid card for a menu item.
class FoodCard extends StatelessWidget {
  final FoodItem item;
  final bool showRestaurant;
  const FoodCard({super.key, required this.item, this.showRestaurant = true});

  @override
  Widget build(BuildContext context) {
    final restaurant = CatalogStore.instance.restaurantById(item.restaurantId);
    return Pressable(
      onTap: () => openFood(context, item),
      child: Ink(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 12, offset: const Offset(0, 4))],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Hero(
                    tag: 'food-${item.id}',
                    child: SmartImage(
                      item.imgUrl,
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
                      fallbackIcon: Icons.fastfood_rounded,
                    ),
                  ),
                  Positioned(top: 8, right: 8, child: FavoriteHeart(itemId: item.id, size: 18)),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
                  if (showRestaurant && restaurant != null)
                    Text(restaurant.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: Text(formatMoney(item.price),
                            style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700, fontSize: 14.5)),
                      ),
                      _AddButton(item: item),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AddButton extends StatelessWidget {
  final FoodItem item;
  const _AddButton({required this.item});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: CartStore.instance,
      builder: (context, _) {
        final q = CartStore.instance.quantityOf(item.id);
        return Tooltip(
          message: 'Add to cart',
          child: Material(
            color: AppColors.primary,
            borderRadius: BorderRadius.circular(10),
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => addToCartWithFeedback(context, item),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                height: 32,
                padding: EdgeInsets.symmetric(horizontal: q > 0 ? 10 : 6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.add_rounded, color: Colors.white, size: 20),
                    if (q > 0) Text('$q', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Horizontal list row for a menu item (restaurant menus, favorites, search).
class FoodTile extends StatelessWidget {
  final FoodItem item;
  final Widget? trailing;
  final bool showRestaurant;
  const FoodTile({super.key, required this.item, this.trailing, this.showRestaurant = false});

  @override
  Widget build(BuildContext context) {
    final restaurant = CatalogStore.instance.restaurantById(item.restaurantId);
    return Pressable(
      onTap: () => openFood(context, item),
      child: Ink(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
        child: Row(
          children: [
            Hero(
              tag: 'food-${item.id}',
              child: SmartImage(item.imgUrl, width: 84, height: 84, borderRadius: BorderRadius.circular(12), fallbackIcon: Icons.fastfood_rounded),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                  if (showRestaurant && restaurant != null)
                    Text(restaurant.name, style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
                  if (item.description.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Text(item.description, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
                    ),
                  const SizedBox(height: 6),
                  Text(formatMoney(item.price), style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700)),
                ],
              ),
            ),
            trailing ?? _AddButton(item: item),
          ],
        ),
      ),
    );
  }
}

class RestaurantCard extends StatelessWidget {
  final Restaurant restaurant;
  final bool selected;
  final VoidCallback? onTap;
  const RestaurantCard({super.key, required this.restaurant, this.selected = false, this.onTap});

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap ?? () => openRestaurant(context, restaurant),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        width: 104,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(color: (selected ? AppColors.primary : Colors.black).withValues(alpha: selected ? 0.28 : 0.04), blurRadius: 12, offset: const Offset(0, 4)),
          ],
        ),
        child: Column(
          children: [
            Expanded(
              child: Hero(
                tag: 'rest-${restaurant.id}',
                child: SmartImage(restaurant.imgUrl, fit: BoxFit.contain, borderRadius: BorderRadius.circular(12), fallbackIcon: Icons.storefront_rounded),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              restaurant.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: selected ? Colors.white : AppColors.ink),
            ),
          ],
        ),
      ),
    );
  }
}

/// App-bar cart button with an animated count badge.
class CartIconButton extends StatelessWidget {
  final Color? color;
  const CartIconButton({super.key, this.color});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: CartStore.instance,
      builder: (context, _) {
        final count = CartStore.instance.count;
        return IconButton(
          tooltip: 'Cart',
          onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CartPage())),
          icon: Badge(
            isLabelVisible: count > 0,
            backgroundColor: AppColors.primary,
            label: Text('$count'),
            child: Icon(Icons.shopping_bag_outlined, color: color),
          ),
        );
      },
    );
  }
}

/// Grid that adapts its column count to the available width.
class ResponsiveFoodGrid extends StatelessWidget {
  final List<FoodItem> items;
  final bool showRestaurant;
  const ResponsiveFoodGrid({super.key, required this.items, this.showRestaurant = true});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final cols = (c.maxWidth / 210).floor().clamp(2, 6);
      return GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: items.length,
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: cols,
          mainAxisSpacing: 14,
          crossAxisSpacing: 14,
          childAspectRatio: 0.76,
        ),
        itemBuilder: (context, i) => FadeInUp(
          key: ValueKey(items[i].id),
          delay: FadeInUp.stagger(i),
          child: FoodCard(item: items[i], showRestaurant: showRestaurant),
        ),
      );
    });
  }
}
