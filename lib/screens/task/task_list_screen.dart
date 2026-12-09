import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../data/team_store.dart';
import '../../logic/task_logic.dart';
import '../../models/models.dart';
import '../../router/routes.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';
import '../../widgets/widgets.dart';
import '../../utils/error_message.dart';

/// 09 업무 목록 (피그마 09)
/// - 할 일 / 완료 탭, "내 업무만"
/// - 완료 체크는 담당자 본인만 (남의 업무 동그라미는 흐리게)
class TaskListScreen extends StatefulWidget {
  const TaskListScreen({super.key});

  @override
  State<TaskListScreen> createState() => _TaskListScreenState();
}

class _TaskListScreenState extends State<TaskListScreen> {
  /// 0 = 할 일, 1 = 완료
  int _tab = 0;

  /// 내 업무만 보기
  bool _onlyMine = false;

  /// 완료 처리 중인 업무 id (중복 클릭 방지)
  final Set<String> _processing = {};

  /// 완료 ↔ 할 일 변경
  Future<void> _toggle(Task task) async {
    // 같은 업무를 연속으로 누르는 것 방지
    if (_processing.contains(task.id)) return;

    // 완료 체크는 담당자 본인만 (마감 준수율이 본인 기록이 되도록)
    if (task.assigneeId != TeamStore.myUid) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              task.assigneeId.isEmpty
                  ? '담당자가 없는 업무예요. 업무 수정에서 담당자를 먼저 정해 주세요'
                  : '담당자(${TeamStore.memberName(task.assigneeId)})만 완료할 수 있어요',
            ),
          ),
        );
      return;
    }

    final wasDone = task.isDone;
    setState(() => _processing.add(task.id));

    try {
      await TeamStore.toggleDone(task.id);
      if (!mounted) return;
      // 완료하면 할 일에서 빠지고 완료 탭으로 옮겨진다 → 어디로 갔는지 알려 준다
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              wasDone
                  ? '[${task.title}] 할 일로 되돌렸어요'
                  : '[${task.title}] 완료했어요 · 완료 탭으로 옮겼어요',
            ),
          ),
        );
    } catch (e) {
      debugPrint('업무 완료 처리 오류: $e');
      if (!mounted) return;

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(friendlyError('업무 상태 변경에 실패했어요.', e))),
        );
    } finally {
      if (mounted) {
        setState(() {
          _processing.remove(task.id);
        });
      }
    }
  }

  void _changeTab(int index) {
    setState(() {
      _tab = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        TeamStore.tasks,
        TeamStore.members,
        TeamStore.submissions,
      ]),
      builder: (context, _) {
        final today = TeamStore.today;

        final all = TeamStore.tasks.value
            .where((t) => !_onlyMine || t.assigneeId == TeamStore.myUid)
            .toList();

        final todo = all.where((t) => !t.isDone).toList();
        final done = all.where((t) => t.isDone).toList();

        // 할 일은 마감 순, 완료는 최근 완료 순
        final shown = _tab == 0
            ? sortByDue(todo)
            : ([...done]..sort(
                (a, b) => (b.completedAt ?? b.dueAt).compareTo(
                  a.completedAt ?? a.dueAt,
                ),
              ));

        return Scaffold(
          body: SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.screenH,
                    16,
                    AppSpacing.screenH,
                    0,
                  ),
                  // 뒤로가기(→ 08) + 제목
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: () => context.go(Routes.home),
                        icon: const Icon(Icons.chevron_left_rounded, size: 28), // 다른 화면 뒤로가기와 같은 모양
                        tooltip: '팀 홈으로',
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                      ),
                      const SizedBox(width: 4),
                      Text('업무', style: AppTextStyles.title22),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.screenH,
                  ),
                  child: AppSegmentedControl(
                    // 할 일 개수에는 "방금 완료"를 넣지 않는다.
                    options: ['할 일 ${todo.length}', '완료 ${done.length}'],
                    selectedIndex: _tab,
                    onChanged: _changeTab,
                  ),
                ),

                // 내 업무만 스위치
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.screenH,
                    12,
                    AppSpacing.screenH,
                    12,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text(
                        '내 업무만',
                        style: AppTextStyles.caption13Medium.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(width: 8),
                      AppToggle(
                        value: _onlyMine,
                        onChanged: (v) {
                          setState(() => _onlyMine = v);
                        },
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: shown.isEmpty
                      ? _Empty(tab: _tab)
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(
                            AppSpacing.screenH,
                            0,
                            AppSpacing.screenH,
                            96,
                          ),
                          itemCount: shown.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: AppSpacing.gap),
                          itemBuilder: (context, i) {
                            return _buildRow(context, shown[i], today);
                          },
                        ),
                ),
              ],
            ),
          ),

          // + 새 업무
          floatingActionButton: FloatingActionButton(
            onPressed: () => context.push(Routes.taskNew),
            tooltip: '새 업무',
            backgroundColor: AppColors.primary,
            foregroundColor: AppColors.textOnPrimary,
            elevation: 2,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.card),
            ),
            child: const Icon(Icons.add_rounded, size: 30),
          ),
        );
      },
    );
  }

  Widget _buildRow(BuildContext context, Task task, DateTime today) {
    final latest = TeamStore.latestSubmission(task.id);
    final file = latest == null ? '과제물 없음' : '과제물 v${latest.version}';

    return TaskRow(
      title: task.title,
      subtitle: '담당 ${_shortName(task.assigneeId)} · $file',
      dueLabel: taskDueLabel(task, today),
      done: task.isDone,
      onToggle: _processing.contains(task.id) ? null : () => _toggle(task),
      onTap: () => context.push(Routes.taskDetail(task.id)),
      // 담당자가 아니면 동그라미를 흐리게 (눌러도 안내만 뜬다)
      canToggle: task.assigneeId == TeamStore.myUid,
    );
  }

  /// '팀원 B' → 'B' (업무 줄에서는 짧게)
  String _shortName(String uid) {
    final name = TeamStore.memberName(uid);
    return name.startsWith('팀원 ') ? name.substring(3) : name;
  }
}

/// 목록이 비었을 때
class _Empty extends StatelessWidget {
  const _Empty({required this.tab});

  final int tab;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 80),
        child: Text(
          tab == 0 ? '남은 업무가 없어요\n+ 버튼으로 새 업무를 만들어 보세요' : '아직 완료한 업무가 없어요',
          textAlign: TextAlign.center,
          style: AppTextStyles.body14.copyWith(color: AppColors.textTertiary),
        ),
      ),
    );
  }
}
