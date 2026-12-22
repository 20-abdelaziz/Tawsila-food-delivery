import 'package:flutter/material.dart';

import '../models/food_item.dart';
import '../services/auth_service.dart';
import '../services/catalog_store.dart';
import '../widgets/common.dart';
import '../widgets/food_widgets.dart';
import 'shell_page.dart';

class FavoritesPage extends StatelessWidget {
  const FavoritesPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([AuthService.instance, CatalogStore.instance]),
      builder: (context, _) {
        final ids = AuthService.instance.user?.favorites ?? const <String>[];
        final items = ids.map(CatalogStore.instance.itemById).whereType<FoodItem>().toList();
        return Scaffold(
          appBar: AppBar(title: const Text('Favorites'), automaticallyImplyLeading: false, actions: const [CartIconButton()]),
          body: items.isEmpty
              ? EmptyState(
                  icon: Icons.favorite_border_rounded,
                  title: 'No favorites yet',
                  message: 'Tap the heart on any dish to save it here.',
                  action: ElevatedButton(onPressed: () => ShellPage.switchTab(context, 0), child: const Text('Explore dishes')),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 104), // room for the Voice button
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, i) => MaxWidth(
                    maxWidth: 800,
                    child: FadeInUp(
                      key: ValueKey(items[i].id),
                      delay: FadeInUp.stagger(i),
                      child: FoodTile(
                        item: items[i],
                        showRestaurant: true,
                        trailing: Column(mainAxisSize: MainAxisSize.min, children: [
                          FavoriteHeart(itemId: items[i].id, filledBackground: false),
                          IconButton(
                            tooltip: 'Add to cart',
                            onPressed: () => addToCartWithFeedback(context, items[i]),
                            icon: const Icon(Icons.add_shopping_cart_rounded),
                          ),
                        ]),
                      ),
                    ),
                  ),
                ),
        );
      },
    );
  }
}
