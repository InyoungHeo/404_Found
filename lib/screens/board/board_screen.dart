import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../data/team_store.dart';
import '../../models/models.dart';
import '../../router/routes.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/widgets.dart';
import 'board_widgets.dart';
import 'post_form_sheet.dart';

/// 27 팀 게시판 (피그마 화면 27, 홈 탭 안 — 하단 탭이 보인다)
///
/// 08 팀 홈 "팀 게시판 · 전체 보기"로 들어온다.
/// - 말머리 필터: 전체 · 이슈 · 공지
/// - 글 목록 (최신 글이 위) → 누르면 27-2 글 상세
/// - 아래 "글쓰기" → 27-1 글쓰기 바텀시트
/// 글은 Firestore teams/{teamId}/posts에서 실시간으로 받는다 (TeamStore.posts).
class BoardScreen extends StatefulWidget {
  const BoardScreen({super.key});

  @override
  State<BoardScreen> createState() => _BoardScreenState();
}

class _BoardScreenState extends State<BoardScreen> {
  /// 고른 말머리 (null이면 전체)
  PostCategory? _filter;

  Future<void> _write() async {
    final posted = await showPostFormSheet(context, initial: _filter);
    if (posted == true && mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('글을 올렸어요')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([TeamStore.posts, TeamStore.tasks, TeamStore.members]),
      builder: (context, _) {
        final all = TeamStore.posts.value;
        final filter = _filter;
        final shown = filter == null ? all : all.where((p) => p.category == filter).toList();

        return Scaffold(
          appBar: const AppTopBar(title: '팀 게시판'),
          body: SafeArea(
            top: false,
            child: Column(
              children: [
                // 말머리 필터
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(AppSpacing.screenH, 4, AppSpacing.screenH, 12),
                  child: Row(
                    children: [
                      AppChip(
                        label: '전체',
                        selected: filter == null,
                        onTap: () => setState(() => _filter = null),
                      ),
                      for (final c in PostCategory.values) ...[
                        const SizedBox(width: 8),
                        AppChip(
                          label: postCategoryLabel(c),
                          selected: filter == c,
                          onTap: () => setState(() => _filter = c),
                        ),
                      ],
                    ],
                  ),
                ),
                // 글 목록
                Expanded(
                  child: shown.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
                          child: Align(
                            alignment: Alignment.topCenter,
                            child: AppNotice(
                              filter == null
                                  ? '아직 글이 없어요. 이슈나 공지를 올려 보세요.'
                                  : '${postCategoryLabel(filter)} 글이 없어요.',
                            ),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(AppSpacing.screenH, 0, AppSpacing.screenH, 12),
                          itemCount: shown.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 10),
                          itemBuilder: (context, i) => PostRow(
                            post: shown[i],
                            onTap: () => context.push(Routes.postDetail(shown[i].id)),
                          ),
                        ),
                ),
                // 글쓰기
                Padding(
                  padding: const EdgeInsets.fromLTRB(AppSpacing.screenH, 8, AppSpacing.screenH, 12),
                  child: AppButton(label: '글쓰기', expand: true, onPressed: _write),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
