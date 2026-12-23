import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../theme/app_theme.dart';
import 'widgets.dart';

/// Max size for a community or club photo (matches the space-photos bucket).
const kMaxSpacePhotoBytes = 5 * 1024 * 1024;

/// A photo picked for a community or club, not uploaded yet.
class PickedPhoto {
  const PickedPhoto(this.bytes, this.extension);
  final Uint8List bytes;
  final String extension;
}

/// What the user chose in the photo sheet.
class PhotoChoice {
  const PhotoChoice.picked(PickedPhoto this.photo) : remove = false;
  const PhotoChoice.remove()
      : photo = null,
        remove = true;
  final PickedPhoto? photo;
  final bool remove;
}

/// Gallery / camera (and optional "Remove photo") sheet for space photos.
Future<PhotoChoice?> pickSpacePhoto(BuildContext context, {bool allowRemove = false}) async {
  final choice = await showModalBottomSheet<String>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
          child: Align(alignment: Alignment.centerLeft, child: Text('Photo', style: ctx.tt.titleLarge)),
        ),
        ListTile(
          leading: const IconTile(LucideIcons.image, size: 40),
          title: const Text('Choose from gallery'),
          subtitle: const Text('JPG or PNG · up to 5 MB'),
          onTap: () => Navigator.pop(ctx, 'gallery'),
        ),
        ListTile(
          leading: const IconTile(LucideIcons.camera, size: 40),
          title: const Text('Take a photo'),
          onTap: () => Navigator.pop(ctx, 'camera'),
        ),
        if (allowRemove)
          ListTile(
            leading: const IconTile(LucideIcons.trash2, size: 40),
            title: const Text('Remove photo'),
            onTap: () => Navigator.pop(ctx, 'remove'),
          ),
        const SizedBox(height: 12),
      ]),
    ),
  );
  if (choice == null) return null;
  if (choice == 'remove') return const PhotoChoice.remove();

  try {
    final file = await ImagePicker().pickImage(
      source: choice == 'camera' ? ImageSource.camera : ImageSource.gallery,
      maxWidth: 1200,
      maxHeight: 1200,
      imageQuality: 85,
    );
    if (file == null) return null;
    final bytes = await file.readAsBytes();
    if (bytes.length > kMaxSpacePhotoBytes) {
      if (context.mounted) showError(context, 'Photo must be under 5 MB');
      return null;
    }
    final ext = file.name.contains('.') ? file.name.split('.').last : 'jpg';
    return PhotoChoice.picked(PickedPhoto(bytes, ext));
  } catch (e) {
    if (context.mounted) showError(context, 'Could not open the photo. Please try again.');
    return null;
  }
}

/// Community or club photo; falls back to the icon tile when there is none.
class SpacePhoto extends StatelessWidget {
  const SpacePhoto({super.key, this.url, this.bytes, required this.icon, this.size = 44});
  final String? url;
  final Uint8List? bytes;
  final IconData icon;
  final double size;

  @override
  Widget build(BuildContext context) {
    final fallback = IconTile(icon, size: size);
    Widget? image;
    if (bytes != null) {
      image = Image.memory(bytes!, width: size, height: size, fit: BoxFit.cover);
    } else if (url != null && url!.isNotEmpty) {
      image = Image.network(
        url!,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => fallback,
        loadingBuilder: (_, child, progress) => progress == null ? child : fallback,
      );
    }
    if (image == null) return fallback;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.3),
        border: Border.all(color: context.cs.primary.withValues(alpha: 0.08)),
      ),
      clipBehavior: Clip.antiAlias,
      child: image,
    );
  }
}

/// Photo picker row used in the "Create community" and "Create club" forms.
class SpacePhotoField extends StatelessWidget {
  const SpacePhotoField({super.key, required this.value, required this.onChanged, required this.icon});
  final PickedPhoto? value;
  final ValueChanged<PickedPhoto?> onChanged;
  final IconData icon;

  Future<void> _pick(BuildContext context) async {
    final choice = await pickSpacePhoto(context, allowRemove: value != null);
    if (choice == null) return;
    onChanged(choice.remove ? null : choice.photo);
  }

  @override
  Widget build(BuildContext context) => InkWell(
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        onTap: () => _pick(context),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(children: [
            SpacePhoto(bytes: value?.bytes, icon: icon, size: 64),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(value == null ? 'Add a photo' : 'Photo added', style: context.tt.titleSmall),
                const SizedBox(height: 2),
                Text(value == null ? 'Optional · a logo or cover helps people find it' : 'Tap to change or remove',
                    style: context.tt.bodySmall),
              ]),
            ),
            Icon(value == null ? LucideIcons.plus : LucideIcons.pencil, size: 20, color: context.cs.primary),
          ]),
        ),
      );
}

/// Header photo with a camera badge for the people who run the space.
class EditableSpacePhoto extends StatefulWidget {
  const EditableSpacePhoto({
    super.key,
    required this.url,
    required this.icon,
    required this.canEdit,
    required this.onUpload,
    required this.onRemove,
    this.size = 64,
  });
  final String? url;
  final IconData icon;
  final bool canEdit;
  final Future<void> Function(PickedPhoto photo) onUpload;
  final Future<void> Function() onRemove;
  final double size;

  @override
  State<EditableSpacePhoto> createState() => _EditableSpacePhotoState();
}

class _EditableSpacePhotoState extends State<EditableSpacePhoto> {
  bool _busy = false;

  Future<void> _change() async {
    final hasPhoto = widget.url != null && widget.url!.isNotEmpty;
    final choice = await pickSpacePhoto(context, allowRemove: hasPhoto);
    if (choice == null || !mounted) return;
    setState(() => _busy = true);
    try {
      if (choice.remove) {
        await widget.onRemove();
        if (mounted) showSuccess(context, 'Photo removed');
      } else {
        await widget.onUpload(choice.photo!);
        if (mounted) showSuccess(context, 'Photo updated');
      }
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final photo = SpacePhoto(url: widget.url, icon: widget.icon, size: widget.size);
    if (!widget.canEdit) return photo;
    return GestureDetector(
      onTap: _busy ? null : _change,
      child: Stack(clipBehavior: Clip.none, children: [
        photo,
        if (_busy)
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(widget.size * 0.3),
              ),
              alignment: Alignment.center,
              child: const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white)),
            ),
          ),
        Positioned(
          right: -4,
          bottom: -4,
          child: Tooltip(
            message: 'Change photo',
            child: Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                color: context.cs.primary,
                shape: BoxShape.circle,
                border: Border.all(color: context.cs.surface, width: 2),
              ),
              child: const Icon(LucideIcons.camera, size: 13, color: Colors.white),
            ),
          ),
        ),
      ]),
    );
  }
}
