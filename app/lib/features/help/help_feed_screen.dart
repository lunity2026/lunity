import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/attachments.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import 'post_card.dart';

class HelpFeedScreen extends ConsumerStatefulWidget {
  const HelpFeedScreen({super.key});

  @override
  ConsumerState<HelpFeedScreen> createState() => _HelpFeedScreenState();
}

class _HelpFeedScreenState extends ConsumerState<HelpFeedScreen> {
  static const _topics = [null, 'academic', 'campus_life'];
  int _topic = 0;
  int _view = 0; // 0 all, 1 unanswered, 2 resolved, 3 most helpful
  String _query = '';

  List<HelpPost> _filter(List<HelpPost> posts) {
    var list = posts;
    if (_query.isNotEmpty) {
      final q = _query.toLowerCase();
      list = list.where((p) => p.title.toLowerCase().contains(q) || p.body.toLowerCase().contains(q)).toList();
    }
    switch (_view) {
      case 1:
        return list.where((p) => !p.isResolved && p.replyCount == 0).toList();
      case 2:
        return list.where((p) => p.isResolved).toList();
      case 3:
        return [...list]..sort((a, b) => b.helpfulCount.compareTo(a.helpfulCount));
      default:
        return list;
    }
  }

  Future<void> _compose() async {
    final created = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const ComposePostSheet(),
    );
    if (created == true) {
      ref.invalidate(helpFeedProvider);
      ref.invalidate(recentPostsProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    final topic = _topics[_topic];
    final feed = ref.watch(helpFeedProvider(topic));

    const topicLabels = ['All topics', 'Academic', 'Campus life'];
    return Scaffold(
      appBar: BrandAppBar(
        large: true,
        title: const Text('Help feed'),
        actions: [
          RoundIconButton(icon: LucideIcons.plus, tooltip: 'Ask the campus', filled: true, onTap: _compose),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(helpFeedProvider(topic).future),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppTheme.pagePadding, 4, AppTheme.pagePadding, 32),
          children: [
            SearchField(hint: 'Search questions & resources', onChanged: (v) => setState(() => _query = v.trim())),
            const SizedBox(height: 14),
            ChipBar(
              labels: const ['All', 'Unanswered', 'Resolved', 'Most helpful'],
              selected: _view,
              onSelected: (i) => setState(() => _view = i),
            ),
            const SizedBox(height: 6),
            Row(children: [
              PopupMenuButton<int>(
                tooltip: 'Choose a topic',
                initialValue: _topic,
                onSelected: (i) => setState(() => _topic = i),
                itemBuilder: (_) => [
                  for (var i = 0; i < topicLabels.length; i++) PopupMenuItem(value: i, child: Text(topicLabels[i])),
                ],
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(LucideIcons.slidersHorizontal, size: 15, color: context.muted),
                    const SizedBox(width: 6),
                    Text('Topic: ${topicLabels[_topic]}', style: context.tt.bodySmall),
                    Icon(LucideIcons.chevronDown, size: 15, color: context.muted),
                  ]),
                ),
              ),
              const Spacer(),
              Text(_view == 3 ? 'Sort: Most helpful' : 'Sort: Newest', style: context.tt.bodySmall),
            ]),
            const SizedBox(height: 8),
            AsyncSection<List<HelpPost>>(
              value: feed,
              skeletons: 3,
              onRetry: () => ref.invalidate(helpFeedProvider),
              builder: (all) {
                final posts = _filter(all);
                if (posts.isEmpty) {
                  return MessageBlock('No questions here yet. Be the first to ask.',
                      icon: LucideIcons.messageCircle,
                      action: FilledButton(onPressed: _compose, child: const Text('Ask the campus')));
                }
                return Column(children: [
                  CardList(children: [for (final p in posts) PostCard(key: ValueKey(p.id), post: p)]),
                  const MessageBlock("You're up to date with your campus feed."),
                ]);
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// Bottom sheet to ask a question; also used inside communities and clubs.
class ComposePostSheet extends ConsumerStatefulWidget {
  const ComposePostSheet({super.key, this.spaceType = 'campus', this.spaceId, this.heading = 'Ask the campus'});
  final String spaceType;
  final String? spaceId;
  final String heading;

  @override
  ConsumerState<ComposePostSheet> createState() => _ComposePostSheetState();
}

class _ComposePostSheetState extends ConsumerState<ComposePostSheet> {
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _body = TextEditingController();
  String _topic = 'academic';
  bool _loading = false;
  PickedAttachment? _file;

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
      await ref.read(postsRepositoryProvider).create(
            title: _title.text,
            body: _body.text,
            topic: _topic,
            spaceType: widget.spaceType,
            spaceId: widget.spaceId,
            attachment: attachment,
          );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.viewInsetsOf(context).bottom + 20),
      child: SingleChildScrollView(
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(widget.heading, style: context.tt.titleLarge),
              // Help topics only apply to campus Help questions.
              if (widget.spaceType == 'campus') ...[
                const SizedBox(height: 16),
                Wrap(spacing: 8, children: [
                  TagChip('Academic help', selected: _topic == 'academic', onTap: () => setState(() => _topic = 'academic')),
                  TagChip('Campus life',
                      selected: _topic == 'campus_life', onTap: () => setState(() => _topic = 'campus_life')),
                ]),
              ],
              const SizedBox(height: 16),
              AppTextField(
                label: 'Title',
                controller: _title,
                maxLength: 140,
                textInputAction: TextInputAction.next,
                validator: (v) => (v == null || v.trim().length < 8) ? 'Add a short, clear title (8+ characters)' : null,
              ),
              const SizedBox(height: 16),
              AppTextField(
                label: 'Details',
                controller: _body,
                maxLines: 4,
                hint: 'Add context so people can help. Never share private records.',
                validator: (v) =>
                    (_file == null && (v == null || v.trim().isEmpty)) ? 'Add a few details or attach a file' : null,
              ),
              const SizedBox(height: 12),
              AttachmentField(value: _file, enabled: !_loading, onChanged: (f) => setState(() => _file = f)),
              const SizedBox(height: 20),
              PrimaryButton(label: 'Post', icon: LucideIcons.send, loading: _loading, onPressed: _submit),
            ],
          ),
        ),
      ),
    );
  }
}
