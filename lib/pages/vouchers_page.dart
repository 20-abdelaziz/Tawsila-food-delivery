import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../app/config.dart';
import '../app/theme.dart';
import '../models/voucher.dart';
import '../services/auth_service.dart';
import '../services/cart_store.dart';
import '../services/catalog_store.dart';
import '../widgets/common.dart';

class VouchersPage extends StatelessWidget {
  const VouchersPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Vouchers')),
      body: StreamBuilder<List<Voucher>>(
        stream: VoucherService.instance.watchUsable(),
        builder: (context, snap) {
          if (snap.hasError) {
            return EmptyState(icon: Icons.error_outline, title: 'Could not load vouchers', message: authErrorMessage(snap.error!));
          }
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final list = snap.data!;
          if (list.isEmpty) {
            return const EmptyState(icon: Icons.local_offer_outlined, title: 'No vouchers right now', message: 'Check back soon for new offers.');
          }
          return ListView.separated(
            padding: const EdgeInsets.all(20),
            itemCount: list.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, i) {
              final v = list[i];
              return MaxWidth(
                maxWidth: 700,
                child: FadeInUp(
                  delay: FadeInUp.stagger(i),
                  child: Container(
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
                    child: IntrinsicHeight(
                      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Container(
                          width: 92,
                          decoration: const BoxDecoration(
                            gradient: AppColors.brandGradient,
                            borderRadius: BorderRadius.horizontal(left: Radius.circular(18)),
                          ),
                          alignment: Alignment.center,
                          child: Text('${v.percent.toStringAsFixed(0)}%\nOFF',
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 20, height: 1.1)),
                        ),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(v.code, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17, letterSpacing: 1)),
                              const SizedBox(height: 2),
                              Text(v.description.isEmpty ? v.headline : v.description, style: const TextStyle(color: AppColors.muted)),
                              const SizedBox(height: 6),
                              Text(
                                [
                                  if (v.minOrder > 0) 'Min. order ${formatMoney(v.minOrder)}',
                                  if (v.maxDiscount > 0) 'Max ${formatMoney(v.maxDiscount)} off',
                                  if (v.expiresAt != null) 'Expires ${DateFormat('d MMM yyyy').format(v.expiresAt!)}',
                                ].join(' · '),
                                style: const TextStyle(fontSize: 12, color: AppColors.muted),
                              ),
                            ]),
                          ),
                        ),
                        Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                          IconButton(
                            tooltip: 'Copy code',
                            icon: const Icon(Icons.copy_rounded),
                            onPressed: () {
                              Clipboard.setData(ClipboardData(text: v.code));
                              showAppSnack(context, '${v.code} copied');
                            },
                          ),
                          IconButton(
                            tooltip: 'Apply to cart',
                            icon: const Icon(Icons.add_shopping_cart_rounded, color: AppColors.primary),
                            onPressed: () {
                              CartStore.instance.applyVoucher(v);
                              showAppSnack(context, '${v.code} will be applied to your cart');
                            },
                          ),
                        ]),
                      ]),
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
