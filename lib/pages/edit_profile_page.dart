import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../services/auth_service.dart';
import '../services/catalog_store.dart';
import '../widgets/common.dart';
import '../widgets/user_avatar.dart';

class EditProfilePage extends StatefulWidget {
  const EditProfilePage({super.key});

  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _first, _last, _phone, _street, _city;
  String? _area;
  bool _newsletter = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final u = AuthService.instance.user!;
    _first = TextEditingController(text: u.firstName);
    _last = TextEditingController(text: u.lastName);
    _phone = TextEditingController(text: u.phone);
    _street = TextEditingController(text: u.street);
    _city = TextEditingController(text: u.city.isEmpty ? 'Cairo' : u.city);
    _area = u.area.isEmpty ? null : u.area;
    _newsletter = u.newsletter;
  }

  @override
  void dispose() {
    for (final c in [_first, _last, _phone, _street, _city]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final u = AuthService.instance.user!;
    setState(() => _saving = true);
    try {
      await AuthService.instance.updateProfile(u.copyWith(
        firstName: _first.text.trim(),
        lastName: _last.text.trim(),
        phone: _phone.text.trim(),
        street: _street.text.trim(),
        area: _area ?? '',
        city: _city.text.trim(),
        newsletter: _newsletter,
      ));
      if (!mounted) return;
      showAppSnack(context, 'Profile saved');
      Navigator.of(context).pop();
    } catch (e) {
      if (mounted) showAppSnack(context, 'Could not save: ${authErrorMessage(e)}', error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final areas = CatalogStore.instance.areas;
    if (_area != null && !areas.contains(_area)) areas.add(_area!);
    final email = AuthService.instance.user?.email ?? '';
    return Scaffold(
      appBar: AppBar(title: const Text('Personal details')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            MaxWidth(
              maxWidth: 640,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Center(child: EditableAvatar(size: 104)),
                const SizedBox(height: 8),
                const Text('Tap to add or change your picture (optional)',
                    textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted, fontSize: 13)),
                const SizedBox(height: 20),
                Row(children: [
                  Expanded(
                    child: TextFormField(
                      controller: _first,
                      decoration: const InputDecoration(labelText: 'First name'),
                      validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _last,
                      decoration: const InputDecoration(labelText: 'Last name'),
                      validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                    ),
                  ),
                ]),
                const SizedBox(height: 14),
                TextFormField(
                  initialValue: email,
                  enabled: false,
                  decoration: const InputDecoration(labelText: 'Email', prefixIcon: Icon(Icons.email_outlined)),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'Mobile number', prefixIcon: Icon(Icons.phone_outlined)),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return null;
                    final d = v.replaceAll(RegExp(r'[^\d]'), '');
                    return (d.length < 10 || d.length > 13) ? 'Please enter a valid mobile number' : null;
                  },
                ),
                const SizedBox(height: 24),
                const Text('Default delivery address', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _street,
                  decoration: const InputDecoration(labelText: 'Street, building, floor, apartment', prefixIcon: Icon(Icons.home_outlined)),
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  value: _area,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Area', prefixIcon: Icon(Icons.map_outlined)),
                  items: [for (final a in areas) DropdownMenuItem(value: a, child: Text(a))],
                  onChanged: (v) => setState(() => _area = v),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _city,
                  decoration: const InputDecoration(labelText: 'City', prefixIcon: Icon(Icons.location_city_outlined)),
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  value: _newsletter,
                  onChanged: (v) => setState(() => _newsletter = v),
                  title: const Text('Offers and updates'),
                  subtitle: const Text('Receive news about new restaurants and vouchers'),
                  contentPadding: EdgeInsets.zero,
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: _saving ? null : _save,
                  child: _saving
                      ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
                      : const Text('Save changes'),
                ),
              ]),
            ),
          ],
        ),
      ),
    );
  }
}
