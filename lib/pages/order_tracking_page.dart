import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../app/config.dart';
import '../app/theme.dart';
import '../logic/pricing.dart';
import '../models/order.dart';
import '../models/restaurant.dart';
import '../services/auth_service.dart';
import '../services/order_service.dart';
import '../widgets/common.dart';
import 'cart_page.dart';

/// Live order status from Firestore (status is advanced by the admin).
class OrderTrackingPage extends StatefulWidget {
  final String orderId;
  final bool justPlaced;
  const OrderTrackingPage({super.key, required this.orderId, this.justPlaced = false});

  @override
  State<OrderTrackingPage> createState() => _OrderTrackingPageState();
}

class _OrderTrackingPageState extends State<OrderTrackingPage> {
  late final Stream<FoodOrder?> _stream = OrderService.instance.watch(widget.orderId);
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    // Refresh the countdown every 30s.
    _tick = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _cancel(FoodOrder o) async {
    final ok = await confirmDialog(context,
        title: 'Cancel order?', message: 'The restaurant has not started preparing it yet.', confirm: 'Cancel order', destructive: true);
    if (!ok) return;
    try {
      await OrderService.instance.cancel(o.id);
      if (mounted) showAppSnack(context, 'Your order was cancelled.');
    } catch (e) {
      if (mounted) showAppSnack(context, 'Could not cancel: ${authErrorMessage(e)}', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Order status')),
      body: StreamBuilder<FoodOrder?>(
        stream: _stream,
        builder: (context, snap) {
          if (snap.hasError) {
            return EmptyState(icon: Icons.error_outline, title: 'Could not load this order', message: authErrorMessage(snap.error!));
          }
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final o = snap.data;
          if (o == null) return const EmptyState(icon: Icons.receipt_long_outlined, title: 'Order not found');

          final flow = OrderStatus.flowFor(o.mode);
          final step = o.status == OrderStatus.cancelled ? -1 : flow.indexOf(o.status);
          final elapsed = DateTime.now().difference(o.createdAt).inMinutes;
          final remaining = (o.etaMinutes - elapsed).clamp(0, o.etaMinutes);
          final done = o.status == OrderStatus.delivered;
          final cancelled = o.status == OrderStatus.cancelled;

          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
            children: [
              MaxWidth(
                maxWidth: 760,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (widget.justPlaced) const FadeInUp(child: _PlacedBanner()),
                  FadeInUp(
                    delay: const Duration(milliseconds: 80),
                    child: Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        gradient: cancelled ? null : AppColors.brandGradient,
                        color: cancelled ? Colors.grey.shade300 : null,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(children: [
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(OrderStatus.label(o.status, mode: o.mode),
                                style: TextStyle(color: cancelled ? AppColors.ink : Colors.white, fontSize: 20, fontWeight: FontWeight.w700)),
                            const SizedBox(height: 4),
                            Text(
                              cancelled
                                  ? 'This order was cancelled.'
                                  : done
                                      ? 'Enjoy your meal! 🎉'
                                      : remaining > 0
                                          ? 'Estimated ${o.mode == ServiceMode.delivery ? 'arrival' : 'ready'} in ~$remaining min'
                                          : 'Almost there…',
                              style: TextStyle(color: cancelled ? AppColors.muted : Colors.white.withValues(alpha: 0.9)),
                            ),
                          ]),
                        ),
                        Icon(
                          cancelled ? Icons.cancel_outlined : (done ? Icons.check_circle_rounded : Icons.timelapse_rounded),
                          color: cancelled ? AppColors.muted : Colors.white,
                          size: 44,
                        ),
                      ]),
                    ),
                  ),
                  if (!cancelled) ...[
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
                      child: Column(children: [
                        for (var i = 0; i < flow.length; i++)
                          _StepRow(
                            label: OrderStatus.label(flow[i], mode: o.mode),
                            state: i < step ? _S.done : (i == step ? (done ? _S.done : _S.current) : _S.todo),
                            isLast: i == flow.length - 1,
                          ),
                      ]),
                    ),
                  ],
                  const SizedBox(height: 16),
                  _InfoCard(order: o),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Items (${o.itemCount})', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                      const SizedBox(height: 8),
                      for (final l in o.lines)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Row(children: [
                            SmartImage(l.imgUrl, width: 44, height: 44, borderRadius: BorderRadius.circular(10)),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text('${l.quantity}× ${l.name}', style: const TextStyle(fontWeight: FontWeight.w600)),
                                Text(l.restaurantName, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                              ]),
                            ),
                            Text(formatMoney(l.lineTotal), style: const TextStyle(fontWeight: FontWeight.w600)),
                          ]),
                        ),
                    ]),
                  ),
                  const SizedBox(height: 16),
                  PriceSummary(
                    price: PriceBreakdown(subtotal: o.subtotal, deliveryFee: o.deliveryFee, serviceFee: o.serviceFee, discount: o.discount),
                    mode: o.mode,
                    voucherCode: o.voucherCode,
                  ),
                  const SizedBox(height: 20),
                  if (o.status == OrderStatus.placed)
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(foregroundColor: AppColors.danger, side: const BorderSide(color: AppColors.danger)),
                      onPressed: () => _cancel(o),
                      icon: const Icon(Icons.close_rounded),
                      label: const Text('Cancel order'),
                    ),
                  const SizedBox(height: 10),
                  ElevatedButton(
                    onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
                    child: const Text('Back to home'),
                  ),
                ]),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _PlacedBanner extends StatelessWidget {
  const _PlacedBanner();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(children: [
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 700),
          curve: Curves.elasticOut,
          builder: (_, v, child) => Transform.scale(scale: v, child: child),
          child: Container(
            width: 84,
            height: 84,
            decoration: BoxDecoration(color: AppColors.success.withValues(alpha: 0.14), shape: BoxShape.circle),
            child: const Icon(Icons.check_rounded, color: AppColors.success, size: 52),
          ),
        ),
        const SizedBox(height: 10),
        const Text('Order placed!', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
        const Text('The restaurant has received your order.', style: TextStyle(color: AppColors.muted)),
      ]),
    );
  }
}

enum _S { done, current, todo }

class _StepRow extends StatelessWidget {
  final String label;
  final _S state;
  final bool isLast;
  const _StepRow({required this.label, required this.state, required this.isLast});

  @override
  Widget build(BuildContext context) {
    final color = state == _S.todo ? Colors.grey.shade300 : AppColors.primary;
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Column(children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 400),
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              color: state == _S.done ? AppColors.primary : Colors.white,
              shape: BoxShape.circle,
              border: Border.all(color: color, width: 2.5),
            ),
            child: state == _S.done
                ? const Icon(Icons.check_rounded, size: 16, color: Colors.white)
                : state == _S.current
                    ? const Padding(padding: EdgeInsets.all(4), child: CircularProgressIndicator(strokeWidth: 2.2, color: AppColors.primary))
                    : null,
          ),
          if (!isLast)
            Expanded(
              child: AnimatedContainer(duration: const Duration(milliseconds: 400), width: 2.5, margin: const EdgeInsets.symmetric(vertical: 2), color: state == _S.done ? AppColors.primary : Colors.grey.shade300),
            ),
        ]),
        const SizedBox(width: 14),
        Padding(
          padding: EdgeInsets.only(top: 3, bottom: isLast ? 0 : 22),
          child: Text(label,
              style: TextStyle(
                fontWeight: state == _S.current ? FontWeight.w700 : FontWeight.w500,
                color: state == _S.todo ? AppColors.muted : AppColors.ink,
              )),
        ),
      ]),
    );
  }
}

class _InfoCard extends StatelessWidget {
  final FoodOrder order;
  const _InfoCard({required this.order});

  @override
  Widget build(BuildContext context) {
    Widget row(IconData icon, String label, String value) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icon, size: 20, color: AppColors.primary),
            const SizedBox(width: 10),
            SizedBox(width: 92, child: Text(label, style: const TextStyle(color: AppColors.muted))),
            Expanded(child: Text(value, style: const TextStyle(fontWeight: FontWeight.w600))),
          ]),
        );
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
      child: Column(children: [
        row(Icons.tag_rounded, 'Order', '#${order.id.substring(0, order.id.length.clamp(0, 8)).toUpperCase()}'),
        row(Icons.schedule_rounded, 'Placed', DateFormat('d MMM yyyy, h:mm a').format(order.createdAt)),
        row(Icons.room_service_outlined, 'Service', ServiceMode.label(order.mode)),
        row(order.mode == ServiceMode.delivery ? Icons.location_on_outlined : Icons.storefront_outlined,
            order.mode == ServiceMode.delivery ? 'Deliver to' : 'Location', order.address),
        row(Icons.payments_outlined, 'Payment', order.paymentMethod == 'card' ? 'Card (POS)' : 'Cash'),
      ]),
    );
  }
}
