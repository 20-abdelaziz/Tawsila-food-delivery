import 'package:flutter/material.dart';

import '../app/config.dart';
import '../app/theme.dart';
import '../models/order.dart';
import '../models/voucher.dart';
import '../services/auth_service.dart';
import '../services/catalog_store.dart';
import '../services/order_service.dart';
import '../widgets/common.dart';
import '../widgets/user_avatar.dart';
import 'edit_profile_page.dart';
import 'help_page.dart';
import 'orders_page.dart';
import 'shell_page.dart';
import 'vouchers_page.dart';

class AccountPage extends StatefulWidget {
  const AccountPage({super.key});

  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  late final Stream<List<FoodOrder>> _orders;
  late final Stream<List<Voucher>> _vouchers = VoucherService.instance.watchUsable();

  @override
  void initState() {
    super.initState();
    final uid = AuthService.instance.firebaseUser?.uid ?? '';
    _orders = OrderService.instance.watchForUser(uid);
  }

  Future<void> _logout() async {
    final ok = await confirmDialog(context, title: 'Log out?', message: 'You can sign back in at any time.', confirm: 'Log out');
    if (!ok) return;
    await AuthService.instance.signOut();
  }

  @override
  Widget build(BuildContext context) {
    final auth = AuthService.instance;
    return ListenableBuilder(
      listenable: auth,
      builder: (context, _) {
        final u = auth.user;
        if (u == null) return const Center(child: CircularProgressIndicator());
        return Scaffold(
          appBar: AppBar(title: const Text('Account'), automaticallyImplyLeading: false),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 104), // room for the Voice button
            children: [
              MaxWidth(
                maxWidth: 760,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  FadeInUp(
                    child: Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(gradient: AppColors.brandGradient, borderRadius: BorderRadius.circular(22)),
                      child: Row(children: [
                        const EditableAvatar(size: 72, onBrand: true),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(u.fullName, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700)),
                            Text(u.email,
                                maxLines: 1, overflow: TextOverflow.ellipsis, softWrap: false,
                                style: TextStyle(color: Colors.white.withValues(alpha: 0.9))),
                            if (u.phone.isNotEmpty) Text(u.phone, style: TextStyle(color: Colors.white.withValues(alpha: 0.9))),
                          ]),
                        ),
                        IconButton(
                          tooltip: 'Edit profile',
                          onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const EditProfilePage())),
                          icon: const Icon(Icons.edit_outlined, color: Colors.white),
                        ),
                      ]),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(children: [
                    Expanded(
                      child: StreamBuilder<List<FoodOrder>>(
                        stream: _orders,
                        builder: (context, s) {
                          final orders = s.data ?? const [];
                          final completed = orders.where((o) => o.status == OrderStatus.delivered).toList();
                          return _Stat(
                            label: 'Orders',
                            value: s.hasData ? '${orders.length}' : '–',
                            sub: s.hasData ? '${formatMoney(completed.fold<double>(0, (a, o) => a + o.total))} spent' : '',
                            onTap: () => ShellPage.switchTab(context, 3),
                          );
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: StreamBuilder<List<Voucher>>(
                        stream: _vouchers,
                        builder: (context, s) => _Stat(
                          label: 'Vouchers',
                          value: s.hasData ? '${s.data!.length}' : '–',
                          sub: 'available',
                          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const VouchersPage())),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _Stat(
                        label: 'Favorites',
                        value: '${u.favorites.where((id) => CatalogStore.instance.itemById(id) != null).length}',
                        sub: 'dishes',
                        onTap: () => ShellPage.switchTab(context, 2),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 16),
                  Container(
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
                    child: Column(children: [
                      _Tile(Icons.person_outline_rounded, 'Personal details', u.hasAddress ? u.formattedAddress : 'Add your phone and address',
                          () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const EditProfilePage()))),
                      const Divider(indent: 56),
                      _Tile(Icons.receipt_long_outlined, 'Order history', 'Track, review and reorder',
                          () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const OrdersPage(standalone: true)))),
                      const Divider(indent: 56),
                      _Tile(Icons.local_offer_outlined, 'Available vouchers', 'Discount codes you can use',
                          () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const VouchersPage()))),
                      const Divider(indent: 56),
                      _Tile(Icons.smart_toy_outlined, 'Food assistant', 'Get a personal recommendation', () => ShellPage.switchTab(context, 1)),
                      const Divider(indent: 56),
                      _Tile(Icons.support_agent_rounded, 'Help & support', 'FAQ and contact us',
                          () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const HelpPage()))),
                    ]),
                  ),
                  const SizedBox(height: 16),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(foregroundColor: AppColors.danger, side: const BorderSide(color: AppColors.danger)),
                    onPressed: _logout,
                    icon: const Icon(Icons.logout_rounded),
                    label: const Text('Log out'),
                  ),
                  const SizedBox(height: 16),
                  const Center(child: Text('${AppConfig.appName} v1.0.0', style: TextStyle(color: AppColors.muted, fontSize: 12))),
                ]),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Stat extends StatelessWidget {
  final String label, value, sub;
  final VoidCallback onTap;
  const _Stat({required this.label, required this.value, required this.sub, required this.onTap});

  @override
  Widget build(BuildContext context) => Pressable(
        onTap: onTap,
        child: Ink(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 10),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
          child: Column(children: [
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              child: Text(value, key: ValueKey(value), style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: AppColors.primary)),
            ),
            Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
            if (sub.isNotEmpty)
              Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted, fontSize: 11.5)),
          ]),
        ),
      );
}

class _Tile extends StatelessWidget {
  final IconData icon;
  final String title, subtitle;
  final VoidCallback onTap;
  const _Tile(this.icon, this.title, this.subtitle, this.onTap);

  @override
  Widget build(BuildContext context) => ListTile(
        leading: Icon(icon),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
        trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
        onTap: onTap,
      );
}
