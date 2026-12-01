import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../data/team_store.dart';
import '../../logic/task_logic.dart';
import '../../models/models.dart';
import '../../router/routes.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/error_message.dart';
import '../../widgets/widgets.dart';
import 'board_widgets.dart';

/// 27-2 글 상세 (피그마 화면 27-2, 하단 탭 없음)
///
/// - 말머리 · (이슈: 상태) / 제목 / 글쓴이 · 시각 / 내용
/// - 이슈만: 연결된 업무(누르면 11 업무 상세), "다른 담당자 추천"(→ 10 업무 수정),
///   상태 드롭다운(미해결 · 해결 중 · 해결 완료 — 아무 상태로나 바꿀 수 있음, 팀원 누구나)
/// - 댓글 목록 + 아래 댓글 입력칸. 내 댓글은 "삭제"
/// - 내 글이면 위 ··· → 글 삭제
class PostDetailScreen extends StatefulWidget {
  const PostDetailScreen({super.key, required this.postId});

  final String postId;

  @override
  State<PostDetailScreen> createState() => _PostDetailScreenState();
}

class _PostDetailScreenState extends State<PostDetailScreen> {
  /// 이 글의 댓글 실시간 (화면이 열려 있는 동안만 구독)
  late final Stream<List<PostComment>> _comments = TeamStore.watchPostComments(widget.postId);

  final _comment = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  void _snack(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  /// 이슈 상태 바꾸기 (드롭다운에서 고른 상태로 — 해결 중 → 미해결처럼 거꾸로도 됨)
  Future<void> _setStatus(Post post, IssueStatus status) async {
    if (status == post.status) return;
    try {
      await TeamStore.setPostStatus(post.id, status);
    } catch (e) {
      debugPrint('이슈 상태 저장 오류: $e');
      if (mounted) _snack(friendlyError('상태를 바꾸지 못했어요.', e));
    }
  }

  /// "다른 담당자 추천" → 연결된 업무의 10 업무 수정 화면 (거기서 "AI 추천 받기")
  void _recommend(Task task) {
    context.push(Routes.taskEdit(task.id));
    _snack('"AI 추천 받기"를 누르면 다른 담당자를 추천받을 수 있어요');
  }

  Future<void> _deletePost() async {
    final ok = await _confirm('글을 삭제할까요?', '달린 댓글도 함께 지워져요. 지운 글은 되돌릴 수 없어요.');
    if (ok != true || !mounted) return;
    try {
      await TeamStore.deletePost(widget.postId);
      if (mounted) context.pop();
    } catch (e) {
      debugPrint('게시글 삭제 오류: $e');
      if (mounted) _snack(friendlyError('글을 삭제하지 못했어요.', e));
    }
  }

  Future<void> _sendComment() async {
    final text = _comment.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await TeamStore.addPostComment(widget.postId, text);
      _comment.clear();
      if (mounted) FocusScope.of(context).unfocus();
    } catch (e) {
      debugPrint('게시글 댓글 저장 오류: $e');
      if (mounted) _snack(friendlyError('댓글을 저장하지 못했어요.', e));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _deleteComment(PostComment c) async {
    final ok = await _confirm('댓글을 삭제할까요?', '삭제한 댓글은 되돌릴 수 없어요.');
    if (ok != true || !mounted) return;
    try {
      await TeamStore.deletePostComment(widget.postId, c.id);
    } catch (e) {
      debugPrint('게시글 댓글 삭제 오류: $e');
      if (mounted) _snack(friendlyError('댓글을 삭제하지 못했어요.', e));
    }
  }

  /// 삭제 확인 창 (12-5·12-7과 같은 모양)
  Future<bool?> _confirm(String title, String body) {
    return showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.white,
        title: Text(title, style: AppTextStyles.title18),
        content: Text(body, style: AppTextStyles.body14.copyWith(color: AppColors.textSecondary)),
        actions: [
          AppButton(
            label: '취소',
            style: AppButtonStyle.outline,
            size: AppButtonSize.small,
            onPressed: () => Navigator.of(dialogContext).pop(false),
          ),
          AppButton(
            label: '삭제',
            style: AppButtonStyle.danger,
            size: AppButtonSize.small,
            onPressed: () => Navigator.of(dialogContext).pop(true),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([TeamStore.posts, TeamStore.tasks, TeamStore.members]),
      builder: (context, _) {
        final post = TeamStore.postById(widget.postId);
        if (post == null) {
          // 지워졌거나 (다른 팀원이 지운 경우 포함) 찾을 수 없는 글
          return const Scaffold(
            appBar: AppTopBar(title: '게시글'),
            body: Padding(
              padding: EdgeInsets.all(AppSpacing.screenH),
              child: AppNotice('지워졌거나 찾을 수 없는 글이에요'),
            ),
          );
        }
        final mine = post.authorId == TeamStore.myUid;

        return Scaffold(
          appBar: AppTopBar(title: '게시글', onMore: mine ? _deletePost : null),
          body: SafeArea(
            top: false,
            child: Column(
              children: [
                Expanded(
                  child: StreamBuilder<List<PostComment>>(
                    stream: _comments,
                    builder: (context, snap) {
                      final comments = snap.data ?? const <PostComment>[];
                      return ListView(
                        padding: const EdgeInsets.fromLTRB(AppSpacing.screenH, 8, AppSpacing.screenH, 24),
                        children: [
                          _PostCard(
                            post: post,
                            onStatus: (s) => _setStatus(post, s),
                            onRecommend: _recommend,
                          ),
                          const SizedBox(height: AppSpacing.section),
                          Row(
                            children: [
                              Text('댓글', style: AppTextStyles.heading16),
                              const SizedBox(width: 8),
                              AppBadge('${comments.length}'),
                            ],
                          ),
                          const SizedBox(height: 12),
                          if (comments.isEmpty)
                            const AppNotice('아직 댓글이 없어요')
                          else
                            for (final c in comments) ...[
                              _CommentCard(comment: c, onDelete: () => _deleteComment(c)),
                              const SizedBox(height: 10),
                            ],
                        ],
                      );
                    },
                  ),
                ),
                _CommentInput(controller: _comment, sending: _sending, onSend: _sendComment),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// 글 카드: 배지 / 제목 / 글쓴이·시각 / 내용 / (이슈) 연결된 업무 · 버튼 2개
class _PostCard extends StatelessWidget {
  const _PostCard({required this.post, required this.onStatus, required this.onRecommend});

  final Post post;
  /// 드롭다운에서 상태를 골랐을 때
  final ValueChanged<IssueStatus> onStatus;
  final void Function(Task task) onRecommend;

  @override
  Widget build(BuildContext context) {
    final taskId = post.taskId;
    final task = taskId == null ? null : TeamStore.taskById(taskId);

    return AppCard(
      shadow: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              postCategoryBadge(post.category),
              if (post.isIssue) issueStatusBadge(post.status),
            ],
          ),
          const SizedBox(height: 10),
          Text(post.title, style: AppTextStyles.title18),
          const SizedBox(height: 4),
          Text(
            '${postAuthorName(post.authorId)} · ${postTimeLabel(post.createdAt)}',
            style: AppTextStyles.caption12.copyWith(color: AppColors.textTertiary),
          ),
          if (post.body.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(post.body, style: AppTextStyles.body14),
          ],
          // 연결된 업무 (이슈)
          if (post.isIssue && taskId != null) ...[
            const SizedBox(height: 14),
            Material(
              color: AppColors.tint,
              borderRadius: BorderRadius.circular(AppRadius.input),
              child: InkWell(
                borderRadius: BorderRadius.circular(AppRadius.input),
                onTap: task == null ? null : () => context.push(Routes.taskDetail(task.id)),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  child: Row(
                    children: [
                      Text(
                        '연결된 업무',
                        style: AppTextStyles.caption12.copyWith(color: AppColors.textTertiary),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          task == null
                              ? '지워진 업무예요'
                              : '[${task.title}] · ${taskDueLabel(task, TeamStore.today)}',
                          style: AppTextStyles.body14Medium,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (task != null)
                        const Icon(Icons.chevron_right_rounded, color: AppColors.textTertiary, size: 20),
                    ],
                  ),
                ),
              ),
            ),
          ],
          if (post.isIssue) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                // 업무가 남아 있고 아직 안 끝났을 때만 재추천 가능
                if (task != null && !task.isDone) ...[
                  Expanded(
                    child: AppButton(
                      label: '다른 담당자 추천',
                      icon: Icons.person_search_outlined,
                      style: AppButtonStyle.outline,
                      size: AppButtonSize.small,
                      expand: true,
                      onPressed: () => onRecommend(task),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                // 상태 드롭다운: 옆 버튼과 같은 모양, 누르면 세 가지 중 골라 바꾼다
                Expanded(
                  child: _StatusDropdown(status: post.status, onChanged: onStatus),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// 이슈 상태 드롭다운 — "다른 담당자 추천" 버튼(AppButton 테두리·작은 크기)과 같은 모양.
/// 누르면 미해결 · 해결 중 · 해결 완료 목록이 펼쳐지고, 지금 상태에는 체크가 보인다.
class _StatusDropdown extends StatelessWidget {
  const _StatusDropdown({required this.status, required this.onChanged});

  final IssueStatus status;
  final ValueChanged<IssueStatus> onChanged;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadius.small);
    final textStyle = AppTextStyles.caption13Medium.copyWith(color: AppColors.primary);
    return PopupMenuButton<IssueStatus>(
      tooltip: '이슈 상태 바꾸기',
      onSelected: onChanged,
      color: AppColors.white,
      position: PopupMenuPosition.under,
      shape: RoundedRectangleBorder(borderRadius: radius),
      itemBuilder: (context) => [
        for (final s in IssueStatus.values)
          PopupMenuItem(
            value: s,
            child: Row(
              children: [
                SizedBox(
                  width: 22,
                  child: s == status
                      ? const Icon(Icons.check_rounded, size: 18, color: AppColors.primary)
                      : null,
                ),
                Text(issueStatusLabel(s), style: AppTextStyles.body14),
              ],
            ),
          ),
      ],
      // 버튼 모양: AppButton(outline, small)과 같은 높이 38 · 테두리 · 글자
      // 상태 글자는 가운데, 채워진 역삼각형(▼)은 버튼 오른쪽 끝 (피그마 27-2와 같음)
      child: Container(
        height: 38,
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: radius,
          border: Border.all(color: AppColors.primary, width: 1.2),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: Text(issueStatusLabel(status), style: textStyle, overflow: TextOverflow.ellipsis),
            ),
            const Positioned(
              right: 6,
              child: Icon(Icons.arrow_drop_down_rounded, size: 22, color: AppColors.primary),
            ),
          ],
        ),
      ),
    );
  }
}

/// 댓글 한 개: 이름 · 시각 (내 댓글이면 "삭제") / 내용
class _CommentCard extends StatelessWidget {
  const _CommentCard({required this.comment, required this.onDelete});

  final PostComment comment;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final mine = comment.authorId == TeamStore.myUid;
    return AppCard(
      shadow: false,
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(postAuthorName(comment.authorId), style: AppTextStyles.body14Medium),
              const SizedBox(width: 6),
              Text(
                postTimeLabel(comment.createdAt),
                style: AppTextStyles.caption12.copyWith(color: AppColors.textTertiary),
              ),
              const Spacer(),
              if (mine)
                InkWell(
                  onTap: onDelete,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 4),
                    child: Text('삭제', style: AppTextStyles.caption12.copyWith(color: AppColors.alert)),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(comment.text, style: AppTextStyles.body14),
        ],
      ),
    );
  }
}

/// 아래 고정 댓글 입력칸: 내 아바타 / 입력칸 / 보내기
class _CommentInput extends StatelessWidget {
  const _CommentInput({required this.controller, required this.sending, required this.onSend});

  final TextEditingController controller;
  final bool sending;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.white,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      child: Row(
        children: [
          const AppAvatar('나', size: AppAvatarSize.medium),
          const SizedBox(width: 8),
          Expanded(
            child: Container(
              height: 46,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              alignment: Alignment.centerLeft,
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(23),
                border: Border.all(color: AppColors.border),
              ),
              child: TextField(
                controller: controller,
                style: AppTextStyles.body14,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => onSend(),
                decoration: const InputDecoration(
                  hintText: '댓글 남기기',
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  filled: false,
                  isDense: true,
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Material(
            color: sending ? AppColors.borderStrong : AppColors.primary,
            shape: const CircleBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: sending ? null : onSend,
              child: const SizedBox(
                width: 44,
                height: 44,
                child: Icon(Icons.arrow_upward_rounded, color: AppColors.textOnPrimary),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
