import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../app/config.dart';
import '../../app/theme.dart';
import '../../models/order.dart';
import '../../services/auth_service.dart';
import '../../services/catalog_store.dart';
import '../../services/order_service.dart';
import '../../widgets/app_logo.dart';
import '../../widgets/common.dart';
import 'admin_orders_page.dart';
import 'manage_items_page.dart';
import 'manage_restaurants_page.dart';
import 'manage_vouchers_page.dart';

class AdminDashboardPage extends StatefulWidget {
  const AdminDashboardPage({super.key});

  @override
  State<AdminDashboardPage> createState() => _AdminDashboardPageState();
}

class _AdminDashboardPageState extends State<AdminDashboardPage> {
  late final Stream<List<FoodOrder>> _orders = OrderService.instance.watchAll();
  late final Stream<int> _customers = FirebaseFirestore.instance
      .collection('users')
      .where('role', isEqualTo: 'customer')
      .snapshots()
      .map((s) => s.size);
  bool _seeding = false;

  Future<void> _seed() async {
    final ok = await confirmDialog(context,
        title: 'Load starter catalog?',
        message: 'This writes the 10 starter restaurants, 70 dishes and 3 vouchers to Firestore. '
            'Starter documents with the same IDs are overwritten; anything else you added is kept.',
        confirm: 'Load catalog');
    if (!ok) return;
    setState(() => _seeding = true);
    try {
      await CatalogStore.instance.seedDatabase();
      if (mounted) showAppSnack(context, 'Starter catalog loaded into Firestore');
    } catch (e) {
      if (mounted) showAppSnack(context, 'Seeding failed: ${authErrorMessage(e)}', error: true);
    } finally {
      if (mounted) setState(() => _seeding = false);
    }
  }

  void _open(Widget page) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    final catalog = CatalogStore.instance;
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Row(children: [AppLogo(size: 34), SizedBox(width: 10), Text('Admin dashboard')]),
        actions: [
          IconButton(
            tooltip: 'Log out',
            icon: const Icon(Icons.logout_rounded),
            onPressed: () async {
              if (await confirmDialog(context, title: 'Log out?', message: 'Sign out of the admin dashboard?', confirm: 'Log out')) {
                await AuthService.instance.signOut();
              }
            },
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: catalog,
        builder: (context, _) => StreamBuilder<List<FoodOrder>>(
          stream: _orders,
          builder: (context, snap) {
            final orders = snap.data ?? const <FoodOrder>[];
            final now = DateTime.now();
            final today = orders.where((o) => o.createdAt.year == now.year && o.createdAt.month == now.month && o.createdAt.day == now.day).toList();
            final delivered = orders.where((o) => o.status == OrderStatus.delivered).toList();
            final revenue = delivered.fold<double>(0, (s, o) => s + o.total);
            final active = orders.where((o) => OrderStatus.isActive(o.status)).length;
            final avg = delivered.isEmpty ? 0.0 : revenue / delivered.length;

            final cards = <Widget>[
              _StatCard(icon: Icons.receipt_long_rounded, label: 'Total orders', value: snap.hasData ? '${orders.length}' : '–', sub: '${today.length} today'),
              _StatCard(icon: Icons.pending_actions_rounded, label: 'Active orders', value: snap.hasData ? '$active' : '–', sub: 'need attention', color: AppColors.accent),
              _StatCard(icon: Icons.payments_rounded, label: 'Revenue', value: snap.hasData ? formatMoney(revenue) : '–', sub: 'from ${delivered.length} delivered', color: AppColors.success),
              _StatCard(icon: Icons.shopping_basket_rounded, label: 'Avg. order', value: snap.hasData ? formatMoney(avg) : '–', sub: 'delivered orders', color: AppColors.ink),
              StreamBuilder<int>(
                stream: _customers,
                builder: (context, s) => _StatCard(icon: Icons.people_alt_rounded, label: 'Customers', value: s.hasData ? '${s.data}' : '–', sub: 'registered', color: const Color(0xFF6C5CE7)),
              ),
              _StatCard(icon: Icons.restaurant_menu_rounded, label: 'Menu', value: '${catalog.allItems.length}', sub: '${catalog.allRestaurants.length} restaurants', color: AppColors.primaryDark),
            ];

            return ListView(
              padding: const EdgeInsets.all(20),
              children: [
                MaxWidth(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    if (snap.hasError)
                      _Banner(color: AppColors.danger, icon: Icons.error_outline, text: 'Could not load orders: ${authErrorMessage(snap.error!)}'),
                    if (catalog.usingSeed)
                      _Banner(
                        color: AppColors.accent,
                        icon: Icons.cloud_upload_outlined,
                        text: 'The Firestore catalog is empty — customers currently see the built-in starter menu. '
                            'Load it into the database to manage it here.',
                        action: FilledButton(
                          onPressed: _seeding ? null : _seed,
                          child: _seeding
                              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                              : const Text('Load starter catalog'),
                        ),
                      ),
                    LayoutBuilder(builder: (context, c) {
                      final cols = c.maxWidth > 900 ? 3 : 2;
                      final w = (c.maxWidth - (cols - 1) * 12) / cols;
                      return Wrap(spacing: 12, runSpacing: 12, children: [
                        for (final (i, card) in cards.indexed)
                          SizedBox(width: w, child: FadeInUp(delay: FadeInUp.stagger(i), child: card)),
                      ]);
                    }),
                    const SizedBox(height: 24),
                    const SectionTitle('Manage'),
                    Container(
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
                      child: Column(children: [
                        _NavTile(Icons.receipt_long_outlined, 'Orders', '$active active · update statuses', () => _open(const AdminOrdersPage())),
                        const Divider(indent: 56),
                        _NavTile(Icons.storefront_outlined, 'Restaurants', 'Add, edit, hide or delete restaurants', () => _open(const ManageRestaurantsPage())),
                        const Divider(indent: 56),
                        _NavTile(Icons.fastfood_outlined, 'Menu items', 'Prices, descriptions, tags and availability', () => _open(const ManageItemsPage())),
                        const Divider(indent: 56),
                        _NavTile(Icons.local_offer_outlined, 'Vouchers', 'Create and manage discount codes', () => _open(const ManageVouchersPage())),
                      ]),
                    ),
                    const SizedBox(height: 24),
                    SectionTitle('Recent orders', trailing: TextButton(onPressed: () => _open(const AdminOrdersPage()), child: const Text('See all'))),
                    if (orders.isEmpty)
                      const Padding(padding: EdgeInsets.all(20), child: Center(child: Text('No orders yet', style: TextStyle(color: AppColors.muted))))
                    else
                      for (final o in orders.take(5)) AdminOrderTile(order: o),
                  ]),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final IconData icon;
  final String label, value, sub;
  final Color color;
  const _StatCard({required this.icon, required this.label, required this.value, required this.sub, this.color = AppColors.primary});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
        child: Row(children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(14)),
            child: Icon(icon, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(value, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 20)),
              ),
              Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.muted, fontSize: 11.5)),
            ]),
          ),
        ]),
      );
}

class _Banner extends StatelessWidget {
  final Color color;
  final IconData icon;
  final String text;
  final Widget? action;
  const _Banner({required this.color, required this.icon, required this.text, this.action});

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(14)),
        child: Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 12, runSpacing: 10, children: [
          Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, color: color),
            const SizedBox(width: 10),
            ConstrainedBox(constraints: const BoxConstraints(maxWidth: 640), child: Text(text)),
          ]),
          if (action != null) action!,
        ]),
      );
}

class _NavTile extends StatelessWidget {
  final IconData icon;
  final String title, subtitle;
  final VoidCallback onTap;
  const _NavTile(this.icon, this.title, this.subtitle, this.onTap);

  @override
  Widget build(BuildContext context) => ListTile(
        leading: Icon(icon),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: onTap,
      );
}
