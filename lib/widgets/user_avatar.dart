import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../app/theme.dart';
import '../models/app_user.dart';
import '../services/auth_service.dart';
import '../services/profile_photo_service.dart';
import 'common.dart';

/// The customer's picture, or a default avatar with their initials.
class UserAvatar extends StatelessWidget {
  final AppUser? user;
  final double size;
  final bool onBrand; // drawn on the orange gradient (white ring)

  const UserAvatar({super.key, required this.user, this.size = 48, this.onBrand = false});

  @override
  Widget build(BuildContext context) {
    final u = user;
    final Widget inner;
    if (u != null && u.hasPhoto) {
      inner = SmartImage(u.photoUrl, width: size, height: size, fit: BoxFit.cover, fallbackIcon: Icons.person_rounded);
    } else {
      final initials = u == null ? '' : u.initials;
      inner = Container(
        color: onBrand ? Colors.white : AppColors.primary.withValues(alpha: 0.12),
        alignment: Alignment.center,
        child: initials.isEmpty || initials == '?'
            ? Icon(Icons.person_rounded, size: size * 0.55, color: AppColors.primary)
            : Text(initials,
                style: TextStyle(color: AppColors.primary, fontSize: size * 0.36, fontWeight: FontWeight.w700)),
      );
    }
    return Semantics(
      label: 'Profile picture',
      image: true,
      child: Container(
        width: size,
        height: size,
        padding: EdgeInsets.all(onBrand ? 3 : 0),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: onBrand ? Colors.white.withValues(alpha: 0.6) : null,
        ),
        child: ClipOval(child: SizedBox.expand(child: inner)),
      ),
    );
  }
}

/// Avatar with a camera badge: opens the take / choose / remove sheet.
class EditableAvatar extends StatefulWidget {
  final double size;
  final bool onBrand;

  const EditableAvatar({super.key, this.size = 96, this.onBrand = false});

  @override
  State<EditableAvatar> createState() => _EditableAvatarState();
}

class _EditableAvatarState extends State<EditableAvatar> {
  bool _busy = false;

  Future<void> _open() async {
    final user = AuthService.instance.user;
    if (user == null || _busy) return;
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Text('Profile picture', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          ),
          ListTile(
            leading: const Icon(Icons.photo_camera_rounded, color: AppColors.primary),
            title: const Text('Take a photo'),
            subtitle: kIsWeb ? const Text('Uses your camera if your browser allows it') : null,
            onTap: () => Navigator.pop(ctx, 'camera'),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_rounded, color: AppColors.primary),
            title: const Text('Choose from gallery'),
            onTap: () => Navigator.pop(ctx, 'gallery'),
          ),
          if (user.hasPhoto)
            ListTile(
              leading: const Icon(Icons.delete_outline_rounded, color: AppColors.danger),
              title: const Text('Remove picture', style: TextStyle(color: AppColors.danger)),
              onTap: () => Navigator.pop(ctx, 'remove'),
            ),
          const SizedBox(height: 8),
        ]),
      ),
    );
    if (action == null || !mounted) return;

    final svc = ProfilePhotoService.instance;
    try {
      if (action == 'remove') {
        final ok = await confirmDialog(context,
            title: 'Remove picture?', message: 'Your default avatar will be shown instead.', confirm: 'Remove', destructive: true);
        if (!ok) return;
        setState(() => _busy = true);
        await svc.remove();
        if (mounted) showAppSnack(context, 'Profile picture removed');
      } else {
        final file = await svc.pick(action == 'camera' ? ImageSource.camera : ImageSource.gallery);
        if (file == null) return;
        setState(() => _busy = true);
        await svc.upload(file);
        if (mounted) showAppSnack(context, 'Profile picture updated');
      }
    } catch (e) {
      if (mounted) {
        final msg = e is Exception && e.toString().startsWith('Exception: ')
            ? e.toString().substring(11)
            : authErrorMessage(e);
        showAppSnack(context, 'Could not update picture: $msg', error: true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    return ListenableBuilder(
      listenable: AuthService.instance,
      builder: (context, _) => Tooltip(
        message: 'Change profile picture',
        child: Pressable(
          onTap: _open,
          borderRadius: BorderRadius.circular(s),
          child: Stack(clipBehavior: Clip.none, children: [
            UserAvatar(user: AuthService.instance.user, size: s, onBrand: widget.onBrand),
            if (_busy)
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.black.withValues(alpha: 0.35)),
                  alignment: Alignment.center,
                  child: const SizedBox(
                      width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white)),
                ),
              ),
            Positioned(
              right: -2,
              bottom: -2,
              child: Container(
                width: s * 0.34,
                height: s * 0.34,
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                ),
                child: Icon(Icons.photo_camera_rounded, size: s * 0.18, color: Colors.white),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
