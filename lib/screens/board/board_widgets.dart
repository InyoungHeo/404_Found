import 'package:flutter/material.dart';

import '../../data/team_store.dart';
import '../../models/models.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/date_utils.dart';
import '../../widgets/widgets.dart';

/// 팀 게시판(08 최근 글, 27 목록, 27-2 상세)에서 같이 쓰는 글자·배지·글 한 줄.

/// 말머리 이름 (이슈 · 공지)
String postCategoryLabel(PostCategory c) => switch (c) {
  PostCategory.issue => '이슈',
  PostCategory.notice => '공지',
};

/// 이슈 상태 이름
String issueStatusLabel(IssueStatus s) => switch (s) {
  IssueStatus.open => '미해결',
  IssueStatus.inProgress => '해결 중',
  IssueStatus.resolved => '해결 완료',
};

/// 말머리 배지 (이슈 빨강 · 공지 남색)
AppBadge postCategoryBadge(PostCategory c) => AppBadge(
  postCategoryLabel(c),
  tone: switch (c) {
    PostCategory.issue => AppBadgeTone.alert,
    PostCategory.notice => AppBadgeTone.navy,
  },
);

/// 이슈 상태 배지 (미해결 빨강 · 해결 중 테두리 · 해결 완료 연한 남색)
AppBadge issueStatusBadge(IssueStatus s) => AppBadge(
  issueStatusLabel(s),
  tone: switch (s) {
    IssueStatus.open => AppBadgeTone.alert,
    IssueStatus.inProgress => AppBadgeTone.line,
    IssueStatus.resolved => AppBadgeTone.soft,
  },
);

/// 글쓴이 이름 (내 글이면 "나")
String postAuthorName(String uid) =>
    uid == TeamStore.myUid ? '나' : TeamStore.memberName(uid);

/// "10/20 21:30" (방금 써서 서버 시각이 아직 없으면 "방금")
String postTimeLabel(DateTime? at) =>
    at == null ? '방금' : '${at.month}/${at.day} ${formatTime(at)}';

/// 게시판 글 한 줄 (08 팀 홈 최근 글, 27 목록)
/// [말머리] 제목 / 글쓴이 · ([업무]) · (공지: 날짜 / 그 밖: 댓글 수)  … 이슈는 오른쪽에 상태 배지
class PostRow extends StatelessWidget {
  const PostRow({super.key, required this.post, required this.onTap});

  final Post post;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final taskId = post.taskId;
    final task = taskId == null ? null : TeamStore.taskById(taskId);
    final sub = [
      postAuthorName(post.authorId),
      // 이슈에 연결된 업무
      if (task != null) '[${task.title}]',
      // 공지·댓글 없는 글은 날짜, 댓글 있는 글은 댓글 수
      if (post.category == PostCategory.notice || post.commentCount == 0)
        postTimeLabel(post.createdAt)
      else
        '댓글 ${post.commentCount}',
    ].join(' · ');

    return AppCard(
      shadow: false,
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          postCategoryBadge(post.category),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  post.title,
                  style: AppTextStyles.body14Medium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  sub,
                  style: AppTextStyles.caption12.copyWith(color: AppColors.textTertiary),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (post.isIssue)
            issueStatusBadge(post.status)
          else
            const Icon(Icons.chevron_right_rounded, color: AppColors.textTertiary, size: 20),
        ],
      ),
    );
  }
}
