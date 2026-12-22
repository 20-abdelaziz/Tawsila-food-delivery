import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../app/config.dart';
import '../../app/theme.dart';
import '../../models/order.dart';
import '../../models/restaurant.dart';
import '../../services/auth_service.dart';
import '../../services/order_service.dart';
import '../../widgets/common.dart';

class AdminOrdersPage extends StatefulWidget {
  const AdminOrdersPage({super.key});

  @override
  State<AdminOrdersPage> createState() => _AdminOrdersPageState();
}

class _AdminOrdersPageState extends State<AdminOrdersPage> {
  late final Stream<List<FoodOrder>> _stream = OrderService.instance.watchAll();
  String _filter = 'active';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Orders')),
      body: StreamBuilder<List<FoodOrder>>(
        stream: _stream,
        builder: (context, snap) {
          if (snap.hasError) return EmptyState(icon: Icons.error_outline, title: 'Could not load orders', message: authErrorMessage(snap.error!));
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final all = snap.data!;
          final list = all.where((o) => switch (_filter) {
                'active' => OrderStatus.isActive(o.status),
                'delivered' => o.status == OrderStatus.delivered,
                'cancelled' => o.status == OrderStatus.cancelled,
                _ => true,
              }).toList();
          return Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
              child: SegmentedButton<String>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(value: 'active', label: Text('Active (${all.where((o) => OrderStatus.isActive(o.status)).length})')),
                  const ButtonSegment(value: 'delivered', label: Text('Completed')),
                  const ButtonSegment(value: 'cancelled', label: Text('Cancelled')),
                  const ButtonSegment(value: 'all', label: Text('All')),
                ],
                selected: {_filter},
                onSelectionChanged: (s) => setState(() => _filter = s.first),
              ),
            ),
            Expanded(
              child: list.isEmpty
                  ? const EmptyState(icon: Icons.inbox_outlined, title: 'No orders here')
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                      children: [for (final o in list) MaxWidth(maxWidth: 900, child: AdminOrderTile(order: o, expanded: true))],
                    ),
            ),
          ]);
        },
      ),
    );
  }
}

class AdminOrderTile extends StatelessWidget {
  final FoodOrder order;
  final bool expanded;
  const AdminOrderTile({super.key, required this.order, this.expanded = false});

  Future<void> _set(BuildContext context, String status) async {
    try {
      await OrderService.instance.updateStatus(order.id, status);
      if (context.mounted) showAppSnack(context, 'Order marked "${OrderStatus.label(status, mode: order.mode)}"');
    } catch (e) {
      if (context.mounted) showAppSnack(context, authErrorMessage(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final next = OrderStatus.next(order.status, order.mode);
    final color = switch (order.status) {
      OrderStatus.delivered => AppColors.success,
      OrderStatus.cancelled => AppColors.muted,
      _ => AppColors.primary,
    };
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
      child: ExpansionTile(
        shape: const Border(),
        collapsedShape: const Border(),
        initiallyExpanded: false,
        title: Row(children: [
          Expanded(
            child: Text('#${order.id.substring(0, order.id.length.clamp(0, 6)).toUpperCase()} · ${order.userName}',
                maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
          Text(formatMoney(order.total), style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.primary)),
        ]),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Row(children: [
            Pill(OrderStatus.label(order.status, mode: order.mode), color: color),
            const SizedBox(width: 8),
            Flexible(
              child: Text('${ServiceMode.label(order.mode)} · ${DateFormat('d MMM, h:mm a').format(order.createdAt)}',
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
            ),
          ]),
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final l in order.lines)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(children: [
                Expanded(child: Text('${l.quantity}× ${l.name}  ·  ${l.restaurantName}')),
                Text(formatMoney(l.lineTotal)),
              ]),
            ),
          const Divider(height: 18),
          Text('Subtotal ${formatMoney(order.subtotal)} · Delivery ${formatMoney(order.deliveryFee)} · Service ${formatMoney(order.serviceFee)}'
              '${order.discount > 0 ? ' · Discount −${formatMoney(order.discount)} (${order.voucherCode})' : ''}',
              style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
          const SizedBox(height: 6),
          Text('📞 ${order.userPhone}   ·   ${order.paymentMethod == 'card' ? 'Card (POS)' : 'Cash'}', style: const TextStyle(fontSize: 13)),
          const SizedBox(height: 2),
          Text('📍 ${order.address}', style: const TextStyle(fontSize: 13)),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            if (next != null)
              FilledButton.icon(
                onPressed: () => _set(context, next),
                icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                label: Text('Mark: ${OrderStatus.label(next, mode: order.mode)}'),
              ),
            if (OrderStatus.isActive(order.status))
              OutlinedButton(
                style: OutlinedButton.styleFrom(foregroundColor: AppColors.danger, side: const BorderSide(color: AppColors.danger), minimumSize: const Size(0, 40)),
                onPressed: () async {
                  if (await confirmDialog(context, title: 'Cancel order?', message: 'The customer will see this order as cancelled.', confirm: 'Cancel order', destructive: true)) {
                    if (context.mounted) await _set(context, OrderStatus.cancelled);
                  }
                },
                child: const Text('Cancel'),
              ),
          ]),
        ],
      ),
    );
  }
}
