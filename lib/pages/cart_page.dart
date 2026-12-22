import 'package:flutter/material.dart';

import '../app/config.dart';
import '../app/theme.dart';
import '../logic/pricing.dart';
import '../models/restaurant.dart';
import '../services/auth_service.dart';
import '../services/cart_store.dart';
import '../services/catalog_store.dart';
import '../widgets/common.dart';
import 'checkout_page.dart';

class CartPage extends StatefulWidget {
  const CartPage({super.key});

  @override
  State<CartPage> createState() => _CartPageState();
}

class _CartPageState extends State<CartPage> {
  final _code = TextEditingController();
  bool _checkingCode = false;
  String? _codeError;

  @override
  void initState() {
    super.initState();
    _code.text = CartStore.instance.voucher?.code ?? '';
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _applyCode() async {
    final cart = CartStore.instance;
    final code = _code.text.trim();
    if (code.isEmpty) return;
    setState(() {
      _checkingCode = true;
      _codeError = null;
    });
    try {
      final v = await VoucherService.instance.find(code);
      if (v == null) {
        setState(() => _codeError = 'This code is not valid.');
        cart.applyVoucher(null);
        return;
      }
      final why = v.whyNotApplicable(cart.price.subtotal);
      if (why != null && !v.isUsable) {
        setState(() => _codeError = why);
        cart.applyVoucher(null);
        return;
      }
      cart.applyVoucher(v);
      if (mounted) showAppSnack(context, 'Voucher ${v.code} applied: ${v.headline}');
    } catch (e) {
      setState(() => _codeError = 'Could not check this code. ${authErrorMessage(e)}');
    } finally {
      if (mounted) setState(() => _checkingCode = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = CartStore.instance;
    return ListenableBuilder(
      listenable: Listenable.merge([cart, CatalogStore.instance]),
      builder: (context, _) {
        final price = cart.price;
        return Scaffold(
          appBar: AppBar(
            title: Text('Your cart${cart.count > 0 ? ' (${cart.count})' : ''}'),
            actions: [
              if (!cart.isEmpty)
                TextButton(
                  onPressed: () async {
                    if (await confirmDialog(context, title: 'Clear cart?', message: 'Remove all items from your cart?', confirm: 'Clear', destructive: true)) {
                      cart.clear();
                      _code.clear();
                    }
                  },
                  child: const Text('Clear'),
                ),
            ],
          ),
          body: cart.isEmpty
              ? EmptyState(
                  icon: Icons.shopping_bag_outlined,
                  title: 'Your cart is empty',
                  message: 'Browse restaurants and add something delicious.',
                  action: ElevatedButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Browse food')),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                  children: [
                    MaxWidth(
                      maxWidth: 760,
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        for (final (i, l) in cart.lines.indexed)
                          FadeInUp(
                            key: ValueKey(l.item.id),
                            delay: FadeInUp.stagger(i),
                            child: Dismissible(
                              key: ValueKey('d-${l.item.id}'),
                              direction: DismissDirection.endToStart,
                              background: Container(
                                alignment: Alignment.centerRight,
                                padding: const EdgeInsets.only(right: 24),
                                margin: const EdgeInsets.only(bottom: 10),
                                decoration: BoxDecoration(color: AppColors.danger, borderRadius: BorderRadius.circular(16)),
                                child: const Icon(Icons.delete_outline, color: Colors.white),
                              ),
                              onDismissed: (_) {
                                final removed = l;
                                cart.remove(l.item.id);
                                showAppSnack(context, '${removed.item.name} removed',
                                    action: SnackBarAction(
                                      label: 'UNDO',
                                      textColor: AppColors.accent,
                                      onPressed: () => cart.add(removed.item, quantity: removed.quantity, note: removed.note),
                                    ));
                              },
                              child: _CartLineTile(line: l),
                            ),
                          ),
                        const SizedBox(height: 14),
                        Text('How would you like it?', style: Theme.of(context).textTheme.titleMedium!.copyWith(fontWeight: FontWeight.w700)),
                        const SizedBox(height: 10),
                        _ModeSelector(cart: cart),
                        const SizedBox(height: 20),
                        Text('Voucher', style: Theme.of(context).textTheme.titleMedium!.copyWith(fontWeight: FontWeight.w700)),
                        const SizedBox(height: 10),
                        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Expanded(
                            child: TextField(
                              controller: _code,
                              textCapitalization: TextCapitalization.characters,
                              onSubmitted: (_) => _applyCode(),
                              decoration: InputDecoration(
                                hintText: 'Enter code, e.g. WELCOME20',
                                prefixIcon: const Icon(Icons.local_offer_outlined),
                                errorText: _codeError ?? price.voucherError,
                                suffixIcon: cart.voucher == null
                                    ? null
                                    : IconButton(
                                        tooltip: 'Remove voucher',
                                        icon: const Icon(Icons.close_rounded),
                                        onPressed: () {
                                          cart.applyVoucher(null);
                                          setState(() {
                                            _code.clear();
                                            _codeError = null;
                                          });
                                        },
                                      ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          SizedBox(
                            height: 54,
                            child: OutlinedButton(
                              onPressed: _checkingCode ? null : _applyCode,
                              child: _checkingCode
                                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                                  : const Text('Apply'),
                            ),
                          ),
                        ]),
                        const SizedBox(height: 20),
                        PriceSummary(price: price, mode: cart.mode),
                      ]),
                    ),
                  ],
                ),
          bottomNavigationBar: cart.isEmpty
              ? null
              : SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                    child: MaxWidth(
                      maxWidth: 760,
                      child: ElevatedButton(
                        onPressed: cart.availableModes.isEmpty
                            ? null
                            : () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CheckoutPage())),
                        child: Text('Checkout · ${formatMoney(price.total)}'),
                      ),
                    ),
                  ),
                ),
        );
      },
    );
  }
}

class _CartLineTile extends StatelessWidget {
  final CartLine line;
  const _CartLineTile({required this.line});

  @override
  Widget build(BuildContext context) {
    final r = CatalogStore.instance.restaurantById(line.item.restaurantId);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
      child: Row(children: [
        SmartImage(line.item.imgUrl, width: 64, height: 64, borderRadius: BorderRadius.circular(12)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(line.item.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
            if (r != null) Text(r.name, style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
            const SizedBox(height: 4),
            Text('${formatMoney(line.item.price)} × ${line.quantity} = ${formatMoney(line.lineTotal)}',
                style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700, fontSize: 13)),
          ]),
        ),
        QuantityStepper(
          compact: true,
          min: 0,
          max: CartStore.maxQuantity,
          value: line.quantity,
          onChanged: (v) => CartStore.instance.setQuantity(line.item.id, v),
        ),
      ]),
    );
  }
}

class _ModeSelector extends StatelessWidget {
  final CartStore cart;
  const _ModeSelector({required this.cart});

  @override
  Widget build(BuildContext context) {
    final modes = cart.availableModes;
    if (modes.isEmpty) {
      return const Text(
        'The restaurants in your cart do not share a common service option. Please order from them separately.',
        style: TextStyle(color: AppColors.danger),
      );
    }
    return SegmentedButton<String>(
      showSelectedIcon: false,
      segments: [
        for (final m in modes)
          ButtonSegment(
            value: m,
            // FittedBox keeps long labels ("Takeaway") on one line on narrow phones.
            label: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(ServiceMode.label(m), maxLines: 1, softWrap: false),
            ),
            icon: Icon(m == ServiceMode.delivery
                ? Icons.delivery_dining_rounded
                : m == ServiceMode.takeaway
                    ? Icons.shopping_bag_outlined
                    : Icons.table_restaurant_outlined),
          ),
      ],
      selected: {cart.mode},
      onSelectionChanged: (s) => cart.setMode(s.first),
    );
  }
}

/// Order totals breakdown (used in cart, checkout and order details).
class PriceSummary extends StatelessWidget {
  final PriceBreakdown price;
  final String mode;
  final String voucherCode;
  const PriceSummary({super.key, required this.price, required this.mode, this.voucherCode = ''});

  @override
  Widget build(BuildContext context) {
    Widget row(String label, String value, {bool bold = false, Color? color}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(children: [
            Expanded(child: Text(label, style: TextStyle(color: bold ? AppColors.ink : AppColors.muted, fontWeight: bold ? FontWeight.w700 : FontWeight.w500, fontSize: bold ? 17 : 14.5))),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: Text(value, key: ValueKey(value), style: TextStyle(fontWeight: bold ? FontWeight.w700 : FontWeight.w600, fontSize: bold ? 18 : 14.5, color: color)),
            ),
          ]),
        );
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
      child: Column(children: [
        row('Subtotal', formatMoney(price.subtotal)),
        if (mode == ServiceMode.delivery) row('Delivery fee', price.deliveryFee == 0 ? 'Free' : formatMoney(price.deliveryFee)),
        row('Service fee', formatMoney(price.serviceFee)),
        if (price.discount > 0)
          row('Discount${voucherCode.isNotEmpty ? ' ($voucherCode)' : ''}', '− ${formatMoney(price.discount)}', color: AppColors.success),
        const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Divider()),
        row('Total', formatMoney(price.total), bold: true, color: AppColors.primary),
      ]),
    );
  }
}
