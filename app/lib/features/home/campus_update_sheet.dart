import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/attachments.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models.dart';
import '../../data/providers.dart';

/// Teachers and admins can post campus updates; students and staff only read them.
/// (The database enforces the same rule.)
bool canPostCampusUpdate(Profile? p) => p != null && (p.role == 'teacher' || p.role == 'admin');

/// Opens the "Post campus update" form. Returns true when something was published.
Future<bool> showCampusUpdateSheet(BuildContext context, WidgetRef ref) async {
  final ok = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (_) => const CampusUpdateSheet(),
  );
  if (ok == true) {
    ref.invalidate(campusUpdatesProvider);
    if (context.mounted) showSuccess(context, 'Campus update published');
    return true;
  }
  return false;
}

class CampusUpdateSheet extends ConsumerStatefulWidget {
  const CampusUpdateSheet({super.key});

  @override
  ConsumerState<CampusUpdateSheet> createState() => _CampusUpdateSheetState();
}

class _CampusUpdateSheetState extends ConsumerState<CampusUpdateSheet> {
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _body = TextEditingController();
  String _category = 'Campus';
  bool _loading = false;
  PickedAttachment? _file;

  static const _categories = ['Campus', 'Academic', 'Exams', 'Events', 'Library', 'Student Support', 'IT Services'];

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      final attachment = _file == null ? null : await _file!.upload(ref);
      await ref
          .read(campusRepositoryProvider)
          .publish(title: _title.text, body: _body.text, category: _category, attachment: attachment);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.viewInsetsOf(context).bottom + 20),
        child: SingleChildScrollView(
          child: Form(
            key: _form,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              const StatusChip('Teachers & admins'),
              const SizedBox(height: 8),
              Text('Post a campus update', style: context.tt.titleLarge),
              const SizedBox(height: 4),
              Text('Everyone at Leading University sees it on their Home page.', style: context.tt.bodySmall),
              const SizedBox(height: 16),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final c in _categories)
                  TagChip(c, selected: _category == c, onTap: () => setState(() => _category = c)),
              ]),
              const SizedBox(height: 16),
              AppTextField(
                label: 'Title',
                controller: _title,
                maxLength: 90,
                validator: (v) => (v ?? '').trim().length < 4 ? 'Add a title' : null,
              ),
              const SizedBox(height: 12),
              AppTextField(label: 'Details', controller: _body, maxLines: 4),
              const SizedBox(height: 12),
              AttachmentField(value: _file, enabled: !_loading, onChanged: (f) => setState(() => _file = f)),
              const SizedBox(height: AppTheme.pagePadding - 4),
              PrimaryButton(label: 'Publish to campus', icon: LucideIcons.megaphone, loading: _loading, onPressed: _submit),
            ]),
          ),
        ),
      );
}
