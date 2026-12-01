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

/// 09 업무 목록 (피그마 화면 09, 하단 탭: 업무)
///
/// - 위쪽 "할 일 N / 완료 N" 막대로 목록을 바꾼다.
/// - "내 업무만"을 켜면 내가 담당한 업무만 보인다.
/// - 왼쪽 동그라미를 누르면 바로 완료 처리된다 (Firestore에 저장되어 팀원에게 실시간 반영).
/// - 방금 완료한 업무는 할 일 목록에 잠깐 남아서 "되돌리기"를 할 수 있다.
/// - 오른쪽 아래 + 버튼 → 10 새 업무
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

  /// 이 화면에서 방금 완료한 업무 id (할 일 목록에 "되돌리기"로 남겨 둔다)
  final Set<String> _justDone = {};

  /// 완료 처리 중인 업무 id (중복 클릭 방지)
  final Set<String> _processing = {};

  /// 완료 ↔ 할 일 변경
  Future<void> _toggle(Task task) async {
    // 같은 업무를 연속으로 누르는 것 방지
    if (_processing.contains(task.id)) return;

    final wasJustDone = _justDone.contains(task.id);

    setState(() {
      _processing.add(task.id);

      // 할 일 탭에서 완료하면 "방금 완료"로 기억하고, 되돌리면 지운다.
      if (!task.isDone && _tab == 0) {
        _justDone.add(task.id);
      } else {
        _justDone.remove(task.id);
      }
    });

    try {
      await TeamStore.toggleDone(task.id);
    } catch (e) {
      debugPrint('업무 완료 처리 오류: $e');
      // Firestore 저장 실패 시 화면 상태 복구
      if (!mounted) return;

      setState(() {
        if (wasJustDone) {
          _justDone.add(task.id);
        } else {
          _justDone.remove(task.id);
        }
      });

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
      _justDone.clear(); // 탭을 바꾸면 "방금 완료" 줄은 완료 탭으로 옮겨진다.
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

        // 할 일 탭: 할 일 + 방금 완료한 것 (마감 순)
        // 완료 탭: 최근에 완료한 것부터
        final shown = _tab == 0
            ? sortByDue([
                ...todo,
                ...done.where((t) => _justDone.contains(t.id)),
              ])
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
                  child: Text('업무', style: AppTextStyles.title22),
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
    // 방금 완료한 업무: "완료 처리됨" + 되돌리기
    if (_justDone.contains(task.id) && task.isDone) {
      return TaskRow(
        title: task.title,
        subtitle: '완료 처리됨 · 팀원에게 바로 반영돼요',
        dueLabel: '되돌리기',
        done: true,
        onToggle: _processing.contains(task.id) ? null : () => _toggle(task),
        onTap: _processing.contains(task.id) ? null : () => _toggle(task),
      );
    }

    final latest = TeamStore.latestSubmission(task.id);
    final file = latest == null ? '과제물 없음' : '과제물 v${latest.version}';

    return TaskRow(
      title: task.title,
      subtitle: '담당 ${_shortName(task.assigneeId)} · $file',
      dueLabel: taskDueLabel(task, today),
      done: task.isDone,
      onToggle: _processing.contains(task.id) ? null : () => _toggle(task),
      onTap: () => context.push(Routes.taskDetail(task.id)),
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
