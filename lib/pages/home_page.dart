import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../models/food_item.dart';
import '../services/auth_service.dart';
import '../services/catalog_store.dart';
import '../utilities/app_assets.dart';
import '../widgets/app_logo.dart';
import '../widgets/common.dart';
import '../widgets/user_avatar.dart';
import '../widgets/food_widgets.dart';
import 'shell_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _search = TextEditingController();
  String? _restaurantId;
  String? _cuisine;
  String _sort = 'popular';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good morning';
    if (h < 17) return 'Good afternoon';
    return 'Good evening';
  }

  List<FoodItem> _filtered(CatalogStore catalog) {
    final q = _search.text.trim().toLowerCase();
    var list = catalog.items.where((i) {
      if (_restaurantId != null && i.restaurantId != _restaurantId) {
        return false;
      }
      final r = catalog.restaurantById(i.restaurantId);
      if (_cuisine != null && !(r?.cuisines.contains(_cuisine) ?? false)) {
        return false;
      }
      if (q.isEmpty) return true;
      return i.name.toLowerCase().contains(q) ||
          i.description.toLowerCase().contains(q) ||
          (r?.name.toLowerCase().contains(q) ?? false) ||
          i.tags.any((t) => t.contains(q));
    }).toList();
    switch (_sort) {
      case 'price_asc':
        list.sort((a, b) => a.price.compareTo(b.price));
      case 'price_desc':
        list.sort((a, b) => b.price.compareTo(a.price));
      case 'fast':
        list.sort((a, b) => a.prepMinutes.compareTo(b.prepMinutes));
    }
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final catalog = CatalogStore.instance;
    return ListenableBuilder(
      listenable: Listenable.merge([catalog, AuthService.instance]),
      builder: (context, _) {
        final user = AuthService.instance.user;
        final items = _filtered(catalog);
        final selected = _restaurantId == null
            ? null
            : catalog.restaurantById(_restaurantId!);
        return SafeArea(
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: MaxWidth(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 12, 0),
                    child: Row(children: [
                      const AppLogo(size: 40),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                  '${_greeting()}${user != null ? ', ${user.firstName.isEmpty ? user.fullName : user.firstName}' : ''} 👋',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 17)),
                              Row(children: [
                                const Icon(Icons.location_on_rounded,
                                    size: 14, color: AppColors.primary),
                                const SizedBox(width: 2),
                                Flexible(
                                  child: Text(
                                    (user?.hasAddress ?? false)
                                        ? user!.formattedAddress
                                        : 'Add your address in Account',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        color: AppColors.muted, fontSize: 12.5),
                                  ),
                                ),
                              ]),
                            ]),
                      ),
                      const CartIconButton(),
                      const SizedBox(width: 4),
                      Tooltip(
                        message: 'My account',
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () => ShellPage.switchTab(context, 4),
                          child: UserAvatar(user: user, size: 38),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ]),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: MaxWidth(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TextField(
                            controller: _search,
                            onChanged: (_) => setState(() {}),
                            textInputAction: TextInputAction.search,
                            decoration: InputDecoration(
                              hintText: 'Search dishes, restaurants, cravings…',
                              prefixIcon: const Icon(Icons.search_rounded),
                              suffixIcon: _search.text.isEmpty
                                  ? null
                                  : IconButton(
                                      tooltip: 'Clear search',
                                      icon: const Icon(Icons.close_rounded),
                                      onPressed: () => setState(_search.clear),
                                    ),
                            ),
                          ),
                          const SizedBox(height: 18),
                          FadeInUp(
                              child: _AssistantBanner(
                                  onTap: () =>
                                      ShellPage.switchTab(context, 1))),
                          if (catalog.error != null && catalog.usingSeed)
                            const Padding(
                              padding: EdgeInsets.only(top: 12),
                              child: Pill(
                                  'Offline menu — live updates unavailable',
                                  icon: Icons.cloud_off_rounded,
                                  color: AppColors.muted),
                            ),
                          const SizedBox(height: 22),
                          SectionTitle(
                            'Restaurants',
                            trailing: selected == null
                                ? null
                                : TextButton.icon(
                                    onPressed: () =>
                                        openRestaurant(context, selected),
                                    icon: const Icon(Icons.storefront_rounded,
                                        size: 18),
                                    label: const Text('View menu'),
                                  ),
                          ),
                        ]),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: MaxWidth(
                  child: SizedBox(
                    height: 124,
                    child: ListView.separated(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 20, vertical: 4),
                      scrollDirection: Axis.horizontal,
                      itemCount: catalog.restaurants.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 12),
                      itemBuilder: (context, i) {
                        final r = catalog.restaurants[i];
                        return FadeInUp(
                          delay: FadeInUp.stagger(i),
                          child: RestaurantCard(
                            restaurant: r,
                            selected: r.id == _restaurantId,
                            onTap: () => setState(() => _restaurantId =
                                _restaurantId == r.id ? null : r.id),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: MaxWidth(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            height: 40,
                            child: ListView(
                              scrollDirection: Axis.horizontal,
                              children: [
                                for (final c in [null, ...catalog.cuisines])
                                  Padding(
                                    padding: const EdgeInsets.only(right: 8),
                                    child: ChoiceChip(
                                      label: Text(c ?? 'All cuisines'),
                                      selected: _cuisine == c,
                                      onSelected: (_) =>
                                          setState(() => _cuisine = c),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 18),
                          SectionTitle(
                            selected?.name ??
                                (_cuisine ??
                                    (_search.text.isEmpty
                                        ? 'Popular dishes'
                                        : 'Results')),
                            trailing: PopupMenuButton<String>(
                              tooltip: 'Sort',
                              initialValue: _sort,
                              onSelected: (v) => setState(() => _sort = v),
                              itemBuilder: (_) => const [
                                PopupMenuItem(
                                    value: 'popular',
                                    child: Text('Recommended')),
                                PopupMenuItem(
                                    value: 'price_asc',
                                    child: Text('Price: low to high')),
                                PopupMenuItem(
                                    value: 'price_desc',
                                    child: Text('Price: high to low')),
                                PopupMenuItem(
                                    value: 'fast',
                                    child: Text('Fastest to prepare')),
                              ],
                              child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.sort_rounded,
                                        color: AppColors.muted, size: 20),
                                    SizedBox(width: 4),
                                    Text('Sort',
                                        style: TextStyle(
                                            color: AppColors.muted,
                                            fontWeight: FontWeight.w600)),
                                  ]),
                            ),
                          ),
                        ]),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: MaxWidth(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 104), // room for the Voice button
                    child: items.isEmpty
                        ? const Padding(
                            padding: EdgeInsets.only(top: 24),
                            child: EmptyState(
                                icon: Icons.search_off_rounded,
                                title: 'No dishes found',
                                message: 'Try another search or filter.'),
                          )
                        : ResponsiveFoodGrid(
                            items: items,
                            showRestaurant: _restaurantId == null),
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

class _AssistantBanner extends StatelessWidget {
  final VoidCallback onTap;
  const _AssistantBanner({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      borderRadius: BorderRadius.circular(22),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        // Grows with its text so nothing overflows on narrow phones or large fonts.
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 150),
          child: Stack(children: [
            Positioned.fill(
                child: Image.asset(AppAssets.burgerBanner, fit: BoxFit.cover)),
            Positioned.fill(
                child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: [
                  AppColors.ink.withValues(alpha: 0.85),
                  AppColors.ink.withValues(alpha: 0.15),
                ]),
              ),
            )),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Pill('NEW',
                      icon: Icons.auto_awesome_rounded,
                      color: AppColors.accent),
                  const SizedBox(height: 8),
                  const Text("Not sure what to eat?",
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text('Ask the Tawsila Assistant for a perfect match',
                      style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.85))),
                  const SizedBox(height: 10),
                  const Row(children: [
                    Text('Start chatting',
                        style: TextStyle(
                            color: AppColors.accent,
                            fontWeight: FontWeight.w700)),
                    SizedBox(width: 4),
                    Icon(Icons.arrow_forward_rounded,
                        color: AppColors.accent, size: 18),
                  ]),
                ],
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
