import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/models.dart';
import '../../data/providers.dart';
import '../theme/app_theme.dart';
import 'widgets.dart';

/// Max size for a post or comment attachment (matches the bucket limit).
const kMaxAttachmentBytes = 10 * 1024 * 1024;

/// A photo or file the user picked but has not uploaded yet.
class PickedAttachment {
  const PickedAttachment({required this.bytes, required this.name, required this.type});
  final Uint8List bytes;
  final String name;
  final String type; // 'image' | 'file'

  String get contentType => attachmentContentType(name);
  String get sizeLabel {
    final kb = bytes.length / 1024;
    return kb < 1024 ? '${kb.toStringAsFixed(0)} KB' : '${(kb / 1024).toStringAsFixed(1)} MB';
  }

  /// Uploads to the post-media bucket and returns what to save on the row.
  Future<Attachment> upload(WidgetRef ref) =>
      ref.read(postsRepositoryProvider).uploadMedia(bytes, name, type: type, contentType: contentType);
}

String attachmentContentType(String name) {
  final ext = name.split('.').last.toLowerCase();
  const types = {
    'jpg': 'image/jpeg',
    'jpeg': 'image/jpeg',
    'png': 'image/png',
    'gif': 'image/gif',
    'webp': 'image/webp',
    'pdf': 'application/pdf',
    'doc': 'application/msword',
    'docx': 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
    'ppt': 'application/vnd.ms-powerpoint',
    'pptx': 'application/vnd.openxmlformats-officedocument.presentationml.presentation',
    'xls': 'application/vnd.ms-excel',
    'xlsx': 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    'txt': 'text/plain',
    'zip': 'application/zip',
  };
  return types[ext] ?? 'application/octet-stream';
}

/// Shows "Photo / Camera / File" and returns the picked item, or null.
Future<PickedAttachment?> pickAttachment(BuildContext context) async {
  final choice = await showModalBottomSheet<String>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
          child: Align(alignment: Alignment.centerLeft, child: Text('Add attachment', style: ctx.tt.titleLarge)),
        ),
        ListTile(
          leading: const IconTile(LucideIcons.image, size: 40),
          title: const Text('Photo from gallery'),
          onTap: () => Navigator.pop(ctx, 'gallery'),
        ),
        ListTile(
          leading: const IconTile(LucideIcons.camera, size: 40),
          title: const Text('Take a photo'),
          onTap: () => Navigator.pop(ctx, 'camera'),
        ),
        ListTile(
          leading: const IconTile(LucideIcons.paperclip, size: 40),
          title: const Text('File'),
          subtitle: const Text('PDF, slides, documents, notes · up to 10 MB'),
          onTap: () => Navigator.pop(ctx, 'file'),
        ),
        const SizedBox(height: 12),
      ]),
    ),
  );
  if (choice == null) return null;

  try {
    PickedAttachment picked;
    if (choice == 'file') {
      final res = await FilePicker.platform.pickFiles(withData: true);
      final f = res?.files.single;
      if (f == null || f.bytes == null) return null;
      final isImage = attachmentContentType(f.name).startsWith('image/');
      picked = PickedAttachment(bytes: f.bytes!, name: f.name, type: isImage ? 'image' : 'file');
    } else {
      final x = await ImagePicker().pickImage(
        source: choice == 'camera' ? ImageSource.camera : ImageSource.gallery,
        maxWidth: 1600,
        imageQuality: 85,
      );
      if (x == null) return null;
      picked = PickedAttachment(bytes: await x.readAsBytes(), name: x.name, type: 'image');
    }
    if (picked.bytes.length > kMaxAttachmentBytes) {
      if (context.mounted) showError(context, 'Files must be under 10 MB');
      return null;
    }
    return picked;
  } catch (e) {
    if (context.mounted) showError(context, e);
    return null;
  }
}

/// Round paperclip button for composers.
class AttachButton extends StatelessWidget {
  const AttachButton({super.key, required this.onPressed, this.active = false});
  final VoidCallback? onPressed;
  final bool active;

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: 'Add photo or file',
        onPressed: onPressed,
        style: IconButton.styleFrom(
          backgroundColor: active ? context.cs.primary : context.cs.primaryContainer,
          foregroundColor: active ? context.cs.onPrimary : context.cs.primary,
          fixedSize: const Size(46, 46),
        ),
        icon: const Icon(LucideIcons.paperclip, size: 20),
      );
}

/// "Add photo or file" row for the post sheets.
class AttachmentField extends StatelessWidget {
  const AttachmentField({super.key, required this.value, required this.onChanged, this.enabled = true});
  final PickedAttachment? value;
  final ValueChanged<PickedAttachment?> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    if (value != null) {
      return PendingAttachment(value: value!, onRemove: enabled ? () => onChanged(null) : null);
    }
    return OutlinedButton.icon(
      onPressed: !enabled
          ? null
          : () async {
              final p = await pickAttachment(context);
              if (p != null) onChanged(p);
            },
      icon: const Icon(LucideIcons.paperclip, size: 18),
      label: const Text('Add photo or file'),
    );
  }
}

/// Preview of a picked (not yet posted) attachment with a remove button.
class PendingAttachment extends StatelessWidget {
  const PendingAttachment({super.key, required this.value, this.onRemove});
  final PickedAttachment value;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: context.cs.primaryContainer.withValues(alpha: context.isDark ? 0.4 : 0.6),
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        border: Border.all(color: context.cs.primary.withValues(alpha: 0.15)),
      ),
      child: Row(children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: value.type == 'image'
              ? Image.memory(value.bytes, width: 48, height: 48, fit: BoxFit.cover)
              : Container(
                  width: 48,
                  height: 48,
                  color: context.cs.surface,
                  child: Icon(LucideIcons.fileText, color: context.cs.primary),
                ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(value.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tt.titleSmall),
            Text('${value.type == 'image' ? 'Photo' : 'File'} · ${value.sizeLabel}', style: context.tt.bodySmall),
          ]),
        ),
        if (onRemove != null)
          IconButton(tooltip: 'Remove', onPressed: onRemove, icon: const Icon(LucideIcons.x, size: 18)),
      ]),
    );
  }
}

final _mediaUrlProvider = FutureProvider.autoDispose.family<String, String>(
  (ref, path) => ref.watch(postsRepositoryProvider).mediaUrl(path),
);

/// Shows a posted attachment: a photo preview (tap to zoom) or a file row (tap to open).
class AttachmentView extends ConsumerWidget {
  const AttachmentView(this.attachment, {super.key, this.compact = false});
  final Attachment attachment;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final url = ref.watch(_mediaUrlProvider(attachment.path));
    final radius = BorderRadius.circular(AppTheme.radiusMd);

    if (attachment.isImage) {
      final h = compact ? 150.0 : 220.0;
      return ClipRRect(
        borderRadius: radius,
        child: url.when(
          loading: () => Container(height: h, color: context.cs.primaryContainer.withValues(alpha: 0.5)),
          error: (_, __) => _fileRow(context, null, icon: LucideIcons.imageOff),
          data: (u) => GestureDetector(
            onTap: () => showDialog(
              context: context,
              builder: (_) => Dialog(
                clipBehavior: Clip.antiAlias,
                child: InteractiveViewer(child: Image.network(u)),
              ),
            ),
            child: Image.network(
              u,
              height: h,
              width: double.infinity,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => _fileRow(context, u, icon: LucideIcons.imageOff),
            ),
          ),
        ),
      );
    }
    return _fileRow(context, url.valueOrNull);
  }

  Widget _fileRow(BuildContext context, String? url, {IconData icon = LucideIcons.fileText}) {
    final ext = attachment.name.contains('.') ? attachment.name.split('.').last.toUpperCase() : 'FILE';
    return Material(
      color: context.cs.primaryContainer.withValues(alpha: context.isDark ? 0.35 : 0.55),
      borderRadius: BorderRadius.circular(AppTheme.radiusMd),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        onTap: url == null ? null : () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: context.cs.surface, borderRadius: BorderRadius.circular(10)),
              child: Icon(icon, color: context.cs.primary, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(attachment.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tt.titleSmall),
                Text('$ext · Tap to open', style: context.tt.bodySmall),
              ]),
            ),
            Icon(LucideIcons.download, size: 18, color: context.cs.primary),
          ]),
        ),
      ),
    );
  }
}
