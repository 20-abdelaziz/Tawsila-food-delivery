import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../app/theme.dart';
import '../../models/voucher.dart';
import '../../services/auth_service.dart';
import '../../services/catalog_store.dart';
import '../../widgets/common.dart';

class ManageVouchersPage extends StatelessWidget {
  const ManageVouchersPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Vouchers')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showDialog(context: context, builder: (_) => const _VoucherDialog()),
        icon: const Icon(Icons.add),
        label: const Text('New voucher'),
      ),
      body: StreamBuilder<List<Voucher>>(
        stream: VoucherService.instance.watchAll(),
        builder: (context, snap) {
          if (snap.hasError) return EmptyState(icon: Icons.error_outline, title: 'Could not load vouchers', message: authErrorMessage(snap.error!));
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final list = snap.data!;
          if (list.isEmpty) return const EmptyState(icon: Icons.local_offer_outlined, title: 'No vouchers yet');
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
            children: [
              for (final v in list)
                MaxWidth(
                  maxWidth: 800,
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
                    child: ListTile(
                      leading: Icon(Icons.local_offer_rounded, color: v.isUsable ? AppColors.primary : AppColors.muted),
                      title: Text(v.code, style: const TextStyle(fontWeight: FontWeight.w700, letterSpacing: 1)),
                      subtitle: Text('${v.headline}'
                          '${v.minOrder > 0 ? ' · min ${v.minOrder.toStringAsFixed(0)}' : ''}'
                          '${v.expiresAt != null ? ' · until ${DateFormat('d MMM yyyy').format(v.expiresAt!)}' : ''}'
                          '${v.isExpired ? ' · EXPIRED' : ''}'),
                      onTap: () => showDialog(context: context, builder: (_) => _VoucherDialog(existing: v)),
                      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                        Switch(
                          value: v.active,
                          onChanged: (a) => VoucherService.instance.save(Voucher(
                            code: v.code,
                            percent: v.percent,
                            description: v.description,
                            maxDiscount: v.maxDiscount,
                            minOrder: v.minOrder,
                            active: a,
                            expiresAt: v.expiresAt,
                          )),
                        ),
                        IconButton(
                          tooltip: 'Delete',
                          icon: const Icon(Icons.delete_outline, color: AppColors.danger),
                          onPressed: () async {
                            if (await confirmDialog(context, title: 'Delete ${v.code}?', message: 'Customers will no longer be able to use this code.', confirm: 'Delete', destructive: true)) {
                              try {
                                await VoucherService.instance.delete(v.code);
                              } catch (e) {
                                if (context.mounted) showAppSnack(context, authErrorMessage(e), error: true);
                              }
                            }
                          },
                        ),
                      ]),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _VoucherDialog extends StatefulWidget {
  final Voucher? existing;
  const _VoucherDialog({this.existing});

  @override
  State<_VoucherDialog> createState() => _VoucherDialogState();
}

class _VoucherDialogState extends State<_VoucherDialog> {
  final _key = GlobalKey<FormState>();
  late final TextEditingController _code, _percent, _max, _min, _desc;
  DateTime? _expires;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final v = widget.existing;
    _code = TextEditingController(text: v?.code ?? '');
    _percent = TextEditingController(text: v == null ? '' : v.percent.toStringAsFixed(0));
    _max = TextEditingController(text: v == null || v.maxDiscount == 0 ? '' : v.maxDiscount.toStringAsFixed(0));
    _min = TextEditingController(text: v == null || v.minOrder == 0 ? '' : v.minOrder.toStringAsFixed(0));
    _desc = TextEditingController(text: v?.description ?? '');
    _expires = v?.expiresAt;
  }

  @override
  void dispose() {
    for (final c in [_code, _percent, _max, _min, _desc]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_key.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await VoucherService.instance.save(Voucher(
        code: _code.text.trim().toUpperCase(),
        percent: double.parse(_percent.text.trim()),
        maxDiscount: double.tryParse(_max.text.trim()) ?? 0,
        minOrder: double.tryParse(_min.text.trim()) ?? 0,
        description: _desc.text.trim(),
        active: widget.existing?.active ?? true,
        expiresAt: _expires,
      ));
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) showAppSnack(context, authErrorMessage(e), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.existing == null ? 'New voucher' : 'Edit ${widget.existing!.code}'),
      content: SizedBox(
        width: 420,
        child: Form(
          key: _key,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextFormField(
                controller: _code,
                enabled: widget.existing == null,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(labelText: 'Code'),
                validator: (v) => RegExp(r'^[A-Za-z0-9]{3,20}$').hasMatch(v?.trim() ?? '') ? null : '3–20 letters/numbers',
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _percent,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Discount %'),
                validator: (v) {
                  final d = double.tryParse(v?.trim() ?? '');
                  return d == null || d <= 0 || d > 100 ? 'Between 1 and 100' : null;
                },
              ),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: TextFormField(controller: _max, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Max discount (EGP)', hintText: 'none'))),
                const SizedBox(width: 10),
                Expanded(child: TextFormField(controller: _min, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Min order (EGP)', hintText: '0'))),
              ]),
              const SizedBox(height: 10),
              TextFormField(controller: _desc, decoration: const InputDecoration(labelText: 'Description shown to customers')),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: Text(_expires == null ? 'No expiry date' : 'Expires ${DateFormat('d MMM yyyy').format(_expires!)}')),
                TextButton(
                  onPressed: () async {
                    final d = await showDatePicker(
                      context: context,
                      firstDate: DateTime.now(),
                      lastDate: DateTime.now().add(const Duration(days: 730)),
                      initialDate: _expires ?? DateTime.now().add(const Duration(days: 30)),
                    );
                    if (d != null) setState(() => _expires = DateTime(d.year, d.month, d.day, 23, 59));
                  },
                  child: const Text('Set date'),
                ),
                if (_expires != null) IconButton(tooltip: 'Clear', onPressed: () => setState(() => _expires = null), icon: const Icon(Icons.close)),
              ]),
            ]),
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: _saving ? null : _save, child: const Text('Save')),
      ],
    );
  }
}
