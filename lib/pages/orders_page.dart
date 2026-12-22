import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../app/config.dart';
import '../app/theme.dart';
import '../models/order.dart';
import '../services/auth_service.dart';
import '../services/cart_store.dart';
import '../services/catalog_store.dart';
import '../services/order_service.dart';
import '../widgets/common.dart';
import 'cart_page.dart';
import 'order_tracking_page.dart';
import 'shell_page.dart';

class OrdersPage extends StatelessWidget {
  final bool standalone;
  const OrdersPage({super.key, this.standalone = false});

  @override
  Widget build(BuildContext context) {
    final uid = AuthService.instance.firebaseUser?.uid;
    final body = uid == null
        ? const EmptyState(icon: Icons.lock_outline, title: 'Please sign in')
        : StreamBuilder<List<FoodOrder>>(
            stream: OrderService.instance.watchForUser(uid),
            builder: (context, snap) {
              if (snap.hasError) {
                return EmptyState(icon: Icons.error_outline, title: 'Could not load your orders', message: authErrorMessage(snap.error!));
              }
              if (!snap.hasData) return const _OrdersSkeleton();
              final orders = snap.data!;
              if (orders.isEmpty) {
                return EmptyState(
                  icon: Icons.receipt_long_outlined,
                  title: 'No orders yet',
                  message: 'Your orders will appear here so you can track and reorder them.',
                  action: standalone
                      ? null
                      : ElevatedButton(onPressed: () => ShellPage.switchTab(context, 0), child: const Text('Start ordering')),
                );
              }
              final active = orders.where((o) => OrderStatus.isActive(o.status)).toList();
              final past = orders.where((o) => !OrderStatus.isActive(o.status)).toList();
              var i = 0;
              return ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 104), // room for the Voice button
                children: [
                  MaxWidth(
                    maxWidth: 800,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      if (active.isNotEmpty) ...[
                        const SectionTitle('Active'),
                        for (final o in active) FadeInUp(delay: FadeInUp.stagger(i++), child: _OrderCard(order: o)),
                        const SizedBox(height: 12),
                      ],
                      if (past.isNotEmpty) ...[
                        const SectionTitle('Past orders'),
                        for (final o in past) FadeInUp(delay: FadeInUp.stagger(i++), child: _OrderCard(order: o)),
                      ],
                    ]),
                  ),
                ],
              );
            },
          );

    return Scaffold(
      appBar: AppBar(title: const Text('My orders'), automaticallyImplyLeading: standalone),
      body: body,
    );
  }
}

class _OrderCard extends StatelessWidget {
  final FoodOrder order;
  const _OrderCard({required this.order});

  Color _statusColor() => switch (order.status) {
        OrderStatus.delivered => AppColors.success,
        OrderStatus.cancelled => AppColors.muted,
        _ => AppColors.primary,
      };

  void _reorder(BuildContext context) {
    final cart = CartStore.instance;
    var added = 0;
    for (final l in order.lines) {
      final item = CatalogStore.instance.itemById(l.itemId);
      if (item != null && item.available) {
        cart.add(item, quantity: l.quantity);
        added++;
      }
    }
    if (added == 0) {
      showAppSnack(context, 'These items are no longer available.', error: true);
      return;
    }
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CartPage()));
  }

  @override
  Widget build(BuildContext context) {
    final first = order.lines.isNotEmpty ? order.lines.first : null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Pressable(
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => OrderTrackingPage(orderId: order.id))),
        child: Ink(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              SmartImage(first?.imgUrl ?? '', width: 56, height: 56, borderRadius: BorderRadius.circular(12)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(order.restaurantNames, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                  Text(
                    order.lines.map((l) => '${l.quantity}× ${l.name}').join(', '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: AppColors.muted, fontSize: 12.5),
                  ),
                  const SizedBox(height: 2),
                  Text(DateFormat('d MMM yyyy, h:mm a').format(order.createdAt), style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                ]),
              ),
              Text(formatMoney(order.total), style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.primary)),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              Pill(OrderStatus.label(order.status, mode: order.mode), color: _statusColor()),
              const Spacer(),
              if (!OrderStatus.isActive(order.status))
                TextButton.icon(onPressed: () => _reorder(context), icon: const Icon(Icons.replay_rounded, size: 18), label: const Text('Reorder'))
              else
                const Text('Track ›', style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700)),
            ]),
          ]),
        ),
      ),
    );
  }
}

class _OrdersSkeleton extends StatelessWidget {
  const _OrdersSkeleton();

  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.all(20),
        children: [
          for (var i = 0; i < 4; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Shimmer(height: 104, borderRadius: BorderRadius.circular(16)),
            ),
        ],
      );
}
