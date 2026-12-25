import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import 'directory_screen.dart' show kDepartments, departmentIndex;

class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key, this.setup = false});

  /// First-time "Complete your profile" step right after registration.
  final bool setup;

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _bio = TextEditingController();
  final _interest = TextEditingController();
  final _batch = TextEditingController();
  String? _dept; // setup only
  List<String> _interests = [];
  String? _avatarUrl;
  bool _loaded = false, _saving = false, _uploading = false;

  @override
  void dispose() {
    _name.dispose();
    _bio.dispose();
    _interest.dispose();
    _batch.dispose();
    super.dispose();
  }

  void _fill(Profile p) {
    if (_loaded) return;
    _loaded = true;
    _name.text = p.fullName;
    _bio.text = p.bio ?? '';
    _interests = [...p.interests];
    _avatarUrl = p.avatarUrl;
    _batch.text = p.batch ?? '';
    final i = departmentIndex(p.department);
    _dept = i == null ? null : kDepartments[i].$1;
  }

  /// Setup: save once, then go to Home.
  Future<void> _finish(Profile p) async {
    final okForm = _form.currentState!.validate();
    if (_dept == null) {
      showError(context, 'Choose your department');
      return;
    }
    if (!okForm) return;
    setState(() => _saving = true);
    try {
      await ref.read(profileRepositoryProvider).completeProfile(
            fullName: _name.text,
            department: _dept!,
            batch: _batch.text,
            bio: _bio.text,
            interests: _interests,
          );
      // Load the finished profile before leaving, so Home doesn't send us back here.
      await ref.refresh(currentProfileProvider.future);
      ref.invalidate(profileProvider(p.id));
      if (mounted) {
        showSuccess(context, 'Welcome to LUnity, ${_name.text.trim().split(' ').first}!');
        context.go('/home');
      }
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _pickPhoto() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(leading: const Icon(LucideIcons.image), title: const Text('Choose from gallery'), onTap: () => Navigator.pop(ctx, ImageSource.gallery)),
          ListTile(leading: const Icon(LucideIcons.camera), title: const Text('Take a photo'), onTap: () => Navigator.pop(ctx, ImageSource.camera)),
          const SizedBox(height: 8),
        ]),
      ),
    );
    if (source == null) return;
    // Only the image you select is uploaded (just-in-time permission).
    final file = await ImagePicker().pickImage(source: source, maxWidth: 800, imageQuality: 85);
    if (file == null) return;
    final bytes = await file.readAsBytes();
    if (bytes.length > 5 * 1024 * 1024) {
      if (mounted) showError(context, 'Photo must be under 5 MB');
      return;
    }
    setState(() => _uploading = true);
    try {
      final ext = file.name.contains('.') ? file.name.split('.').last : 'jpg';
      final url = await ref.read(profileRepositoryProvider).uploadAvatar(bytes, ext);
      setState(() => _avatarUrl = url);
      ref.invalidate(currentProfileProvider);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  void _addInterest() {
    final v = _interest.text.trim();
    if (v.isEmpty || _interests.contains(v) || _interests.length >= 8) return;
    setState(() => _interests.add(v));
    _interest.clear();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await ref.read(profileRepositoryProvider).update(fullName: _name.text, bio: _bio.text, interests: _interests);
      final uid = ref.read(currentUserIdProvider);
      ref.invalidate(currentProfileProvider);
      ref.invalidate(profileProvider(uid));
      if (mounted) {
        showSuccess(context, 'Profile saved');
        context.pop();
      }
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(currentProfileProvider);
    final setup = widget.setup;
    return PopScope(
      canPop: !setup,
      child: Scaffold(
      appBar: BrandAppBar(
        title: Text(setup ? 'Complete your profile' : 'Edit your profile'),
        subtitle: setup ? 'One last step before you start' : null,
        automaticallyImplyLeading: !setup,
      ),
      body: AsyncSection<Profile?>(
        value: me,
        builder: (p) {
          if (p == null) return const MessageBlock('Sign in again to edit your profile.');
          _fill(p);
          // Teacher/staff applicants are still "student" until approved; they have no batch.
          final pendingRole = setup ? ref.watch(myPendingRoleProvider).valueOrNull : null;
          final needsBatch = p.isStudent && pendingRole == null;
          return Form(
            key: _form,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(AppTheme.pagePadding, 16, AppTheme.pagePadding, 32),
              children: [
                Text(
                    setup
                        ? 'Welcome to LUnity! Add your department and a few details so classmates can find you.'
                        : 'Make yourself at home.',
                    style: context.tt.bodySmall),
                const SizedBox(height: 16),
                AppCard(child: Row(children: [
                  Stack(children: [
                    InitialsAvatar(name: p.fullName, imageUrl: _avatarUrl, size: 76, square: true),
                    if (_uploading)
                      const Positioned.fill(child: CircularProgressIndicator(strokeWidth: 3)),
                  ]),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Profile photo', style: context.tt.titleMedium),
                      Text('JPG or PNG · Up to 5 MB', style: context.tt.bodySmall),
                      const SizedBox(height: 6),
                      OutlinedButton(
                        onPressed: _uploading ? null : _pickPhoto,
                        style: OutlinedButton.styleFrom(minimumSize: const Size(0, 40)),
                        child: const Text('Change photo'),
                      ),
                    ]),
                  ),
                ])),
                const SizedBox(height: 20),
                AppTextField(
                  label: 'Full name',
                  controller: _name,
                  validator: (v) => (v ?? '').trim().length < 2 ? 'Enter your name' : null,
                ),
                const SizedBox(height: 16),
                ValueListenableBuilder<TextEditingValue>(
                  valueListenable: _bio,
                  builder: (_, v, __) => AppTextField(
                    label: 'Bio',
                    controller: _bio,
                    maxLines: 3,
                    maxLength: 160,
                    helper: '${v.text.length} / 160 characters',
                  ),
                ),
                const SizedBox(height: 16),
                if (setup) ...[
                  Text('Department *', style: context.tt.labelMedium),
                  const SizedBox(height: 8),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final d in kDepartments)
                      TagChip(d.$1, selected: _dept == d.$1, onTap: () => setState(() => _dept = d.$1)),
                  ]),
                  if (pendingRole != null) ...[
                    const SizedBox(height: 14),
                    Text('Your $pendingRole access is waiting for admin approval. Batch year is optional for you.',
                        style: context.tt.bodySmall),
                  ],
                  const SizedBox(height: 16),
                  AppTextField(
                    label: needsBatch ? 'Batch year *' : 'Batch year (optional)',
                    controller: _batch,
                    hint: 'e.g. 2024',
                    keyboardType: TextInputType.number,
                    maxLength: 4,
                    validator: (v) {
                      final t = (v ?? '').trim();
                      if (t.isEmpty) return needsBatch ? 'Enter your batch year' : null;
                      return RegExp(r'^[0-9]{4}$').hasMatch(t) ? null : 'Use 4 digits, e.g. 2024';
                    },
                  ),
                ] else
                  Row(children: [
                    Expanded(child: AppTextField(label: 'Department', controller: TextEditingController(text: p.department ?? '–'), enabled: false)),
                    const SizedBox(width: 12),
                    Expanded(child: AppTextField(label: 'Batch', controller: TextEditingController(text: p.batch ?? '–'), enabled: false)),
                  ]),
                const SizedBox(height: 16),
                AppTextField(
                  label: 'University email',
                  controller: TextEditingController(text: p.email),
                  enabled: false,
                  helper: 'Verified · Contact campus IT to change this.',
                ),
                const SizedBox(height: 16),
                Text('Your interests', style: context.tt.labelMedium),
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final i in _interests)
                    InputChip(label: Text(i), onDeleted: () => setState(() => _interests.remove(i))),
                ]),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(
                    child: TextField(
                      controller: _interest,
                      decoration: const InputDecoration(hintText: 'Add interest (e.g. Photography)'),
                      onSubmitted: (_) => _addInterest(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filledTonal(onPressed: _addInterest, icon: const Icon(LucideIcons.plus)),
                ]),
                const SizedBox(height: 20),
                if (setup)
                  PrimaryButton(
                    label: 'Finish & go to Home',
                    icon: LucideIcons.arrowRight,
                    loading: _saving,
                    onPressed: () => _finish(p),
                  )
                else ...[
                  const ResourceTile(
                    icon: LucideIcons.shieldCheck,
                    title: 'Your university details are verified',
                    subtitle: 'Department and batch are linked to your student record.',
                  ),
                  const SizedBox(height: 20),
                  PrimaryButton(label: 'Save changes', loading: _saving, onPressed: _save),
                  const SizedBox(height: 8),
                  TextButton(onPressed: () => context.pop(), child: const Text('Cancel')),
                ],
              ],
            ),
          );
        },
      ),
    ),
    );
  }
}
