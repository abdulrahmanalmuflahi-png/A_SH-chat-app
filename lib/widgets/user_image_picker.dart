// No dart:io import — uses XFile + Uint8List for cross-platform image display.
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../l10n/translations.dart';

class UserImagePicker extends StatefulWidget {
  const UserImagePicker({super.key, required this.onPickImage});

  /// Delivers an [XFile] — works on Android, iOS, and Web.
  final void Function(XFile image) onPickImage;

  @override
  State<UserImagePicker> createState() => _UserImagePickerState();
}

class _UserImagePickerState extends State<UserImagePicker> {
  XFile?    _picked;
  Uint8List? _previewBytes; // decoded once; avoids repeated readAsBytes calls

  Future<void> _pick(ImageSource source) async {
    final result = await ImagePicker().pickImage(
      source:       source,
      imageQuality: 65,
      maxWidth:     400,
    );
    if (result == null) return;

    // readAsBytes() works on Android (file path), iOS (file path),
    // and Web (blob URL) — Image.memory(bytes) then displays on all platforms.
    final bytes = await result.readAsBytes();

    setState(() {
      _picked       = result;
      _previewBytes = bytes;
    });
    widget.onPickImage(result);
  }

  void _showSheet() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => SafeArea(
        child: Wrap(children: [
          ListTile(
            leading: const Icon(Icons.camera_alt_outlined),
            title:   Text(AppLanguage.t('camera')),
            onTap: () {
              Navigator.pop(context);
              _pick(ImageSource.camera);
            },
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title:   Text(AppLanguage.t('gallery')),
            onTap: () {
              Navigator.pop(context);
              _pick(ImageSource.gallery);
            },
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;

    return Column(
      children: [
        GestureDetector(
          onTap: _showSheet,
          child: CircleAvatar(
            radius:          44,
            backgroundColor: color.withAlpha(25),
            // Image.memory works on Android, iOS, and Web
            foregroundImage: _previewBytes != null
                ? MemoryImage(_previewBytes!)
                : null,
            child: _previewBytes == null
                ? Icon(Icons.person_outline, size: 40, color: color)
                : null,
          ),
        ),
        TextButton.icon(
          onPressed: _showSheet,
          icon:      const Icon(Icons.image_outlined),
          label:     Text(AppLanguage.t('add_image')),
        ),
      ],
    );
  }
}
