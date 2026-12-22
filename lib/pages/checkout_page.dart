import 'package:flutter/material.dart';

import '../app/config.dart';
import '../app/theme.dart';
import '../logic/pricing.dart';
import '../models/order.dart';
import '../models/restaurant.dart';
import '../services/auth_service.dart';
import '../services/cart_store.dart';
import '../services/catalog_store.dart';
import '../services/order_service.dart';
import '../widgets/common.dart';
import 'cart_page.dart';
import 'order_tracking_page.dart';

class CheckoutPage extends StatefulWidget {
  const CheckoutPage({super.key});

  @override
  State<CheckoutPage> createState() => _CheckoutPageState();
}

class _CheckoutPageState extends State<CheckoutPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _street, _city, _phone, _notes;
  String? _area;
  String _payment = 'cash';
  bool _saveAddress = true;
  bool _placing = false;

  @override
  void initState() {
    super.initState();
    final u = AuthService.instance.user;
    _street = TextEditingController(text: u?.street ?? '');
    _city = TextEditingController(text: (u?.city.isNotEmpty ?? false) ? u!.city : 'Cairo');
    _phone = TextEditingController(text: u?.phone ?? '');
    _notes = TextEditingController();
    final areas = _deliveryAreas();
    if (u != null && areas.contains(u.area)) _area = u.area;
  }

  @override
  void dispose() {
    for (final c in [_street, _city, _phone, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  /// Areas every restaurant in the cart can deliver to.
  List<String> _deliveryAreas() {
    final rs = CartStore.instance.restaurants;
    if (rs.isEmpty) return const [];
    final all = CatalogStore.instance.areas;
    return all.where((a) => rs.every((r) => r.deliversTo(a))).toList();
  }

  Future<void> _placeOrder() async {
    final cart = CartStore.instance;
    final auth = AuthService.instance;
    final user = auth.user;
    if (user == null || cart.isEmpty) return;
    if (!_formKey.currentState!.validate()) return;

    final isDelivery = cart.mode == ServiceMode.delivery;
    final rs = cart.restaurants;
    final price = cart.price;
    final address = isDelivery
        ? [_street.text.trim(), _area, _city.text.trim()].where((s) => s != null && s.isNotEmpty).join(', ')
        : rs.map((r) => '${r.name}${r.area.isNotEmpty ? ' — ${r.area}' : ''}').join(' | ');
    final eta = estimateEtaMinutes(
      prepMinutes: cart.lines.map((l) => l.item.prepMinutes),
      restaurants: rs,
      mode: cart.mode,
    );

    final order = FoodOrder(
      id: '',
      userId: user.uid,
      userName: user.fullName,
      userPhone: _phone.text.trim(),
      lines: [
        for (final l in cart.lines)
          OrderLine(
            itemId: l.item.id,
            name: l.item.name,
            imgUrl: l.item.imgUrl,
            unitPrice: l.item.price,
            quantity: l.quantity,
            restaurantId: l.item.restaurantId,
            restaurantName: CatalogStore.instance.restaurantById(l.item.restaurantId)?.name ?? '',
            note: l.note,
          ),
      ],
      subtotal: price.subtotal,
      deliveryFee: price.deliveryFee,
      serviceFee: price.serviceFee,
      discount: price.discount,
      total: price.total,
      voucherCode: price.discount > 0 ? (cart.voucher?.code ?? '') : '',
      mode: cart.mode,
      address: _notes.text.trim().isEmpty ? address : '$address\nNote: ${_notes.text.trim()}',
      paymentMethod: _payment,
      cardLast4: '',
      status: OrderStatus.placed,
      etaMinutes: eta,
      createdAt: DateTime.now(),
    );

    setState(() => _placing = true);
    try {
      final id = await OrderService.instance.place(order);
      if (_saveAddress) {
        try {
          await auth.updateProfile(user.copyWith(
            phone: _phone.text.trim(),
            street: isDelivery ? _street.text.trim() : null,
            area: isDelivery ? _area : null,
            city: isDelivery ? _city.text.trim() : null,
          ));
        } catch (_) {
          // Saving the address is best-effort; the order is already placed.
        }
      }
      cart.clear();
      if (!mounted) return;
      final nav = Navigator.of(context);
      nav.popUntil((r) => r.isFirst);
      nav.push(MaterialPageRoute(builder: (_) => OrderTrackingPage(orderId: id, justPlaced: true)));
    } catch (e) {
      if (mounted) showAppSnack(context, 'Could not place your order. ${authErrorMessage(e)}', error: true);
    } finally {
      if (mounted) setState(() => _placing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = CartStore.instance;
    final isDelivery = cart.mode == ServiceMode.delivery;
    final areas = _deliveryAreas();
    final price = cart.price;
    final title = Theme.of(context).textTheme.titleMedium!.copyWith(fontWeight: FontWeight.w700);

    return Scaffold(
      appBar: AppBar(title: const Text('Checkout')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            MaxWidth(
              maxWidth: 760,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                FadeInUp(
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(14)),
                    child: Row(children: [
                      Icon(isDelivery ? Icons.delivery_dining_rounded : (cart.mode == ServiceMode.takeaway ? Icons.shopping_bag_outlined : Icons.table_restaurant_outlined),
                          color: AppColors.primary),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          '${ServiceMode.label(cart.mode)} · ready in about ${estimateEtaMinutes(prepMinutes: cart.lines.map((l) => l.item.prepMinutes), restaurants: cart.restaurants, mode: cart.mode)} min',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                      TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Change')),
                    ]),
                  ),
                ),
                const SizedBox(height: 20),
                if (isDelivery) ...[
                  Text('Delivery address', style: title),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _street,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(labelText: 'Street, building, floor, apartment', prefixIcon: Icon(Icons.home_outlined)),
                    validator: (v) => (v == null || v.trim().length < 5) ? 'Please enter your full street address' : null,
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: _area,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Area', prefixIcon: Icon(Icons.map_outlined)),
                    items: [for (final a in areas) DropdownMenuItem(value: a, child: Text(a))],
                    onChanged: (v) => setState(() => _area = v),
                    validator: (v) => v == null
                        ? (areas.isEmpty ? 'These restaurants have no delivery area in common' : 'Please choose your area')
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _city,
                    decoration: const InputDecoration(labelText: 'City', prefixIcon: Icon(Icons.location_city_outlined)),
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Please enter your city' : null,
                  ),
                ] else ...[
                  Text(cart.mode == ServiceMode.takeaway ? 'Pick up from' : 'Dine in at', style: title),
                  const SizedBox(height: 10),
                  for (final r in cart.restaurants)
                    Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
                      child: Row(children: [
                        const Icon(Icons.storefront_rounded, color: AppColors.primary),
                        const SizedBox(width: 10),
                        Expanded(child: Text(r.name, style: const TextStyle(fontWeight: FontWeight.w600))),
                        Text(r.area, style: const TextStyle(color: AppColors.muted)),
                      ]),
                    ),
                ],
                const SizedBox(height: 12),
                TextFormField(
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'Mobile number', hintText: '01XXXXXXXXX', prefixIcon: Icon(Icons.phone_outlined)),
                  validator: (v) {
                    final digits = (v ?? '').replaceAll(RegExp(r'[^\d]'), '');
                    if (digits.length < 10 || digits.length > 13) return 'Please enter a valid mobile number';
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _notes,
                  maxLines: 2,
                  maxLength: 200,
                  decoration: const InputDecoration(labelText: 'Notes for the restaurant (optional)', prefixIcon: Icon(Icons.sticky_note_2_outlined)),
                ),
                CheckboxListTile(
                  value: _saveAddress,
                  onChanged: (v) => setState(() => _saveAddress = v ?? true),
                  title: const Text('Save these details to my profile'),
                  controlAffinity: ListTileControlAffinity.leading,
                  contentPadding: EdgeInsets.zero,
                ),
                const SizedBox(height: 8),
                Text('Payment', style: title),
                const SizedBox(height: 10),
                _PaymentOption(
                  value: 'cash',
                  group: _payment,
                  icon: Icons.payments_outlined,
                  title: 'Cash',
                  subtitle: isDelivery ? 'Pay the rider when your order arrives' : 'Pay at the restaurant',
                  onChanged: (v) => setState(() => _payment = v),
                ),
                const SizedBox(height: 8),
                _PaymentOption(
                  value: 'card',
                  group: _payment,
                  icon: Icons.credit_card_rounded,
                  title: 'Card on ${isDelivery ? 'delivery' : 'pickup'}',
                  subtitle: 'Pay by card with a POS machine — no card details stored in the app',
                  onChanged: (v) => setState(() => _payment = v),
                ),
                const SizedBox(height: 20),
                Text('Summary', style: title),
                const SizedBox(height: 10),
                PriceSummary(price: price, mode: cart.mode, voucherCode: cart.voucher?.code ?? ''),
              ]),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: MaxWidth(
            maxWidth: 760,
            child: ElevatedButton(
              onPressed: _placing || cart.isEmpty ? null : _placeOrder,
              child: _placing
                  ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
                  : Text('Place order · ${formatMoney(price.total)}'),
            ),
          ),
        ),
      ),
    );
  }
}

class _PaymentOption extends StatelessWidget {
  final String value;
  final String group;
  final IconData icon;
  final String title;
  final String subtitle;
  final ValueChanged<String> onChanged;
  const _PaymentOption({required this.value, required this.group, required this.icon, required this.title, required this.subtitle, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final selected = value == group;
    return Pressable(
      onTap: () => onChanged(value),
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary.withValues(alpha: 0.07) : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: selected ? AppColors.primary : Colors.grey.shade300, width: selected ? 1.6 : 1),
        ),
        child: Row(children: [
          Icon(icon, color: selected ? AppColors.primary : AppColors.muted),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
              Text(subtitle, style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
            ]),
          ),
          Icon(selected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded, color: selected ? AppColors.primary : AppColors.muted),
        ]),
      ),
    );
  }
}
