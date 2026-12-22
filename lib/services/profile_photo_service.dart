import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';

import 'auth_service.dart';

/// Uploads, replaces and removes the signed-in customer's profile picture.
///
/// Pictures go to Firebase Storage at `avatars/{uid}/profile.jpg`. If Storage
/// is not enabled for the project yet, a small compressed copy is kept inline
/// on the user's profile instead, so the feature still works.
class ProfilePhotoService {
  ProfilePhotoService._();
  static final ProfilePhotoService instance = ProfilePhotoService._();

  /// Largest inline fallback picture we store on the profile document.
  static const int _maxInlineBytes = 280 * 1024;

  final ImagePicker _picker = ImagePicker();

  /// Lets the user take or choose a picture. Returns null if they cancelled.
  Future<XFile?> pick(ImageSource source) => _picker.pickImage(
        source: source,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 80,
        preferredCameraDevice: CameraDevice.front,
      );

  /// Uploads [file] and saves it as the profile picture.
  Future<void> upload(XFile file) async {
    final uid = AuthService.instance.firebaseUser?.uid;
    if (uid == null) throw StateError('Not signed in');
    final bytes = await file.readAsBytes();
    final contentType = _contentType(file, bytes);

    String url;
    try {
      final ref = FirebaseStorage.instance.ref('avatars/$uid/profile.jpg');
      await ref
          .putData(bytes, SettableMetadata(contentType: contentType, cacheControl: 'public,max-age=3600'))
          .timeout(const Duration(seconds: 40));
      // A version query makes every device show the new picture right away.
      url = '${await ref.getDownloadURL()}&v=${DateTime.now().millisecondsSinceEpoch}';
    } catch (e) {
      debugPrint('Storage upload failed, using inline picture: $e');
      if (bytes.length > _maxInlineBytes) {
        throw Exception('This picture is too large. Please choose a smaller one.');
      }
      url = 'data:$contentType;base64,${base64Encode(bytes)}';
    }
    await _save(uid, url);
  }

  /// Removes the profile picture; the default avatar is shown again.
  Future<void> remove() async {
    final user = AuthService.instance.user;
    if (user == null) return;
    if (user.photoUrl.startsWith('http')) {
      try {
        await FirebaseStorage.instance.ref('avatars/${user.uid}/profile.jpg').delete();
      } catch (e) {
        debugPrint('Could not delete stored picture: $e');
      }
    }
    await _save(user.uid, '');
  }

  Future<void> _save(String uid, String url) =>
      FirebaseFirestore.instance.collection('users').doc(uid).update({'photoUrl': url});

  static String _contentType(XFile file, Uint8List bytes) {
    final mime = file.mimeType;
    if (mime != null && mime.startsWith('image/')) return mime;
    if (bytes.length > 4 && bytes[0] == 0x89 && bytes[1] == 0x50) return 'image/png';
    if (bytes.length > 12 && bytes[8] == 0x57 && bytes[9] == 0x45) return 'image/webp';
    return 'image/jpeg';
  }
}
