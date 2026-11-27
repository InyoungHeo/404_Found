import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../data/team_store.dart';
import '../../logic/task_logic.dart';
import '../../models/models.dart';
import '../../services/gemini_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/date_utils.dart';
import '../../widgets/widgets.dart';

/// 10 새 업무 · 수정 (피그마 화면 10)
///
/// - taskId가 없으면 "새 업무", 있으면 그 업무를 불러와 "업무 수정"
/// - 담당자 카드 3장 (팀원별 남은 업무 수 표시)
/// - "AI 추천 받기":
///   1) Gemini가 필요한 역할과 난이도를 판단 (난이도는 팀의 다른 업무와 비교해서 제안)
///   2) 담당자는 계산식(logic/task_logic.dart recommendAssignee)이 고른다
///      역할 적합도 50 + 현재 업무 부담 30 + 누적 분배 균형 20, 상위 3명을 점수표로 보여줌
///   3) Gemini가 실패하면 업무 글의 단어로 역할을 찾는다
/// - 난이도는 AI가 제안하고 사람이 확정한다 (쉬움 · 보통 · 어려움)
/// - 저장하면 Firestore teams/{teamId}/tasks에 저장되고 팀원 화면에 실시간 반영
/// - 마감일, 리마인드 (D-3 · D-1 · 당일 중 선택 — 완료 전까지만)
///   지연 알림(마감 1~3일 지남)은 고르지 않아도 항상 간다 (Cloud Function)
class TaskFormScreen extends StatefulWidget {
  const TaskFormScreen({super.key, this.taskId});

  /// 수정할 업무 id (새 업무면 null)
  final String? taskId;

  @override
  State<TaskFormScreen> createState() => _TaskFormScreenState();
}

class _TaskFormScreenState extends State<TaskFormScreen> {
  final _title = TextEditingController();
  final _description = TextEditingController();

  /// 마감일 입력칸에 보여 줄 글자 (예: 2026-10-26)
  final _dueText = TextEditingController();

  /// 수정 중인 원래 업무 (새 업무면 null)
  Task? _original;

  String? _assigneeId;
  DateTime? _dueAt;

  Set<ReminderTiming> _reminders = {
    ReminderTiming.d3,
    ReminderTiming.d1,
    ReminderTiming.dDay,
  };

  /// AI 추천 결과 (버튼을 누르기 전에는 null)
  AssigneeRecommendation? _recommendation;

  /// 난이도 1 쉬움 · 2 보통 · 3 어려움 (안 정했으면 null)
  int? _difficulty;

  /// 사람이 난이도를 직접 눌렀는지 (눌렀으면 AI 제안으로 덮어쓰지 않는다)
  bool _difficultyTouched = false;

  /// AI가 판단한 필요 역할
  List<String> _requiredRoles = const [];

  /// 난이도 아래에 보여줄 AI 제안 문구
  String? _aiNote;

  /// AI 분석 중
  bool _analyzing = false;

  final _gemini = GeminiService();

  /// 업무명 입력 오류 문구
  String? _titleError;

  /// 저장 중 여부
  bool _isSaving = false;

  bool get _isEdit => _original != null;

  @override
  void initState() {
    super.initState();

    // 수정이면 원래 값으로 채운다.
    final id = widget.taskId;
    if (id != null) {
      final task = TeamStore.taskById(id);

      if (task != null) {
        _original = task;
        _title.text = task.title;
        _description.text = task.description;
        _assigneeId = task.assigneeId;
        _dueAt = task.dueAt;
        _dueText.text = formatYmd(task.dueAt);
        _reminders = task.reminders.toSet();
        _difficulty = task.difficulty;
        _difficultyTouched = task.difficulty != null;
        _requiredRoles = task.requiredRoles;
      }
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _dueText.dispose();
    super.dispose();
  }

  /// AI 추천 받기
  /// Gemini: 필요한 역할 + 난이도(팀 업무와 비교) → 계산식: 담당자 상위 3명
  Future<void> _recommend() async {
    if (_analyzing) return;
    final title = _title.text.trim();
    if (title.isEmpty) {
      setState(() => _titleError = '업무명을 먼저 입력해 주세요');
      return;
    }
    setState(() => _analyzing = true);

    final members = TeamStore.members.value;
    // 수정 중인 업무는 빼고 센다 (자기 자신 때문에 업무 수가 늘지 않게)
    final others =
        TeamStore.tasks.value.where((t) => t.id != _original?.id).toList();
    final roleOptions = {for (final m in members) ...m.preferredRoles}.toList();
    final references = [
      for (final t in others)
        if (t.difficulty != null) (title: t.title, difficulty: t.difficulty!),
    ];

    List<String>? roles;
    String note;
    try {
      final a = await _gemini.analyzeTask(
        title: title,
        description: _description.text,
        roleOptions: roleOptions,
        referenceTasks: references,
      );
      roles = a.roles;
      note = _analysisNote(a);
      if (!_difficultyTouched) _difficulty = a.difficulty;
    } catch (e) {
      debugPrint('업무 분석 오류, 단어로 역할을 찾음: $e');
      final reason = e is GeminiEvaluationException ? e.message : '$e';
      note = 'AI가 판단하지 못해서 업무 글의 단어로 역할을 찾았어요. ($reason)';
    }
    if (!mounted) return;

    final result = recommendAssignee(
      title: title,
      description: _description.text,
      dueAt: _dueAt,
      members: members,
      tasks: others,
      events: TeamStore.events.value,
      requiredRoles: roles,
    );

    setState(() {
      _analyzing = false;
      _aiNote = note;
      _requiredRoles = roles ?? result?.neededRoles ?? const [];
      if (result != null) {
        _recommendation = result;
        _assigneeId = result.uid; // 추천한 사람을 미리 골라 둔다. 다른 사람을 눌러 바꿀 수 있다.
      }
    });
  }

  /// 예: AI 제안: 보통 · "중간발표 PPT"보다 어렵고 "로그인 구현"보다 쉬워요
  String _analysisNote(TaskAnalysis a) {
    final h = a.harderThan;
    final e = a.easierThan;
    final compare = h.isNotEmpty && e.isNotEmpty
        ? '"$h"보다 어렵고 "$e"보다 쉬워요'
        : h.isNotEmpty
        ? '"$h"보다 어려워요'
        : e.isNotEmpty
        ? '"$e"보다 쉬워요'
        : a.reason;
    final head = _difficultyTouched
        ? 'AI 제안은 ${_difficultyLabel(a.difficulty)}이에요'
        : 'AI 제안: ${_difficultyLabel(a.difficulty)}';
    final tail = compare == a.reason || a.reason.isEmpty ? '' : '\n${a.reason}';
    return '$head · $compare$tail';
  }

  static String _difficultyLabel(int d) => switch (d) {
    1 => '쉬움',
    3 => '어려움',
    _ => '보통',
  };

  /// 마감일 고르기 (시간은 23:59로 둔다)
  Future<void> _pickDate() async {
    final today = TeamStore.today;

    final picked = await showDatePicker(
      context: context,
      initialDate: _dueAt ?? today,
      firstDate: DateTime(today.year - 1),
      lastDate: DateTime(today.year + 2),
      helpText: '마감일 선택',
      cancelText: '취소',
      confirmText: '확인',
    );

    if (picked == null || !mounted) return;

    setState(() {
      _dueAt = DateTime(picked.year, picked.month, picked.day, 23, 59);
      _dueText.text = formatYmd(_dueAt!);
    });
  }

  void _toggleReminder(ReminderTiming timing) {
    setState(() {
      if (!_reminders.remove(timing)) {
        _reminders.add(timing);
      }
    });
  }

  /// 업무 저장 (Firestore)
  Future<void> _save() async {
    if (_isSaving) return;

    final title = _title.text.trim();

    setState(() {
      _titleError = title.isEmpty ? '업무명을 입력해 주세요' : null;
    });

    if (_titleError != null) return;

    if (_assigneeId == null) {
      _snack('담당자를 골라 주세요');
      return;
    }

    if (_dueAt == null) {
      _snack('마감일을 골라 주세요');
      return;
    }

    // 리마인드는 D-3 → D-1 → 당일 순서로 저장 (지연은 항상 보내서 고르지 않음)
    final reminders = ReminderTiming.values.where(_reminders.contains).toList();

    setState(() {
      _isSaving = true;
    });

    try {
      final original = _original;

      if (original == null) {
        // 새 업무 등록
        final task = Task(
          id: TeamStore.newTaskId(),
          title: title,
          description: _description.text.trim(),
          assigneeId: _assigneeId!,
          dueAt: _dueAt!,
          reminders: reminders,
          difficulty: _difficulty,
          requiredRoles: _requiredRoles,
          createdBy: TeamStore.myUid,
          // 만든 시각: 실제 지금 시각 (Firestore 저장 때는 서버 시각으로 다시 적힌다)
          createdAt: DateTime.now(),
        );

        await TeamStore.addTask(task);
      } else {
        // 기존 업무 수정
        final updatedTask = original.copyWith(
          title: title,
          description: _description.text.trim(),
          assigneeId: _assigneeId,
          dueAt: _dueAt,
          reminders: reminders,
          difficulty: _difficulty,
          requiredRoles: _requiredRoles,
        );

        await TeamStore.updateTask(updatedTask);
      }

      if (!mounted) return;

      _snack(original == null ? '업무를 만들었어요' : '업무를 수정했어요');
      context.pop();
    } catch (e) {
      debugPrint('업무 저장 오류: $e');
      if (!mounted) return;

      _snack('저장에 실패했어요. 다시 시도해 주세요.');
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  void _snack(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    final members = TeamStore.members.value;
    final tasks = TeamStore.tasks.value;
    final label = AppTextStyles.body14Medium;

    return Scaffold(
      appBar: AppTopBar.cancel(
        title: _isEdit ? '업무 수정' : '새 업무',
        onCancel: () => context.pop(),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenH,
            12,
            AppSpacing.screenH,
            32,
          ),
          children: [
            AppInput(
              label: '업무명',
              hint: '예: 데이터 시각화 초안',
              controller: _title,
              errorText: _titleError,
              onChanged: (_) {
                if (_titleError != null) {
                  setState(() => _titleError = null);
                }
              },
            ),
            const SizedBox(height: 20),
            AppInput(
              label: '설명 · 요구사항',
              hint: '과제 형식과 요구사항을 적어 주세요\n예: 데이터 분석 보고서, 10쪽 이내, 시각화 3개 이상\nAI 평가 기준이 돼요 · 교수님 강조사항도 꼭 적어 주세요',
              controller: _description,
              maxLines: 3,
            ),
            const SizedBox(height: 20),

            // ── 난이도 (AI 제안 → 사람이 확정) ──
            Row(
              children: [
                Text('난이도', style: label),
                const SizedBox(width: 6),
                Text(
                  '· 팀의 다른 업무와 비교해서 정해요',
                  style: AppTextStyles.caption12.copyWith(
                    color: AppColors.textTertiary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              children: [
                for (final d in const [1, 2, 3])
                  AppChip(
                    label: _difficultyLabel(d),
                    selected: _difficulty == d,
                    onTap: () => setState(() {
                      _difficulty = d;
                      _difficultyTouched = true;
                    }),
                  ),
              ],
            ),
            if (_aiNote != null) ...[
              const SizedBox(height: 8),
              Text(
                _aiNote!,
                style: AppTextStyles.caption12.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ],
            const SizedBox(height: 20),

            // ── 담당자 ──
            Row(
              children: [
                Expanded(child: Text('담당자', style: label)),
                AppButton(
                  label: _analyzing ? '분석 중...' : 'AI 추천 받기',
                  icon: Icons.auto_awesome_outlined,
                  style: AppButtonStyle.outline,
                  size: AppButtonSize.small,
                  onPressed: _analyzing ? null : _recommend,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                for (var i = 0; i < members.length; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(
                    child: _MemberCard(
                      member: members[i],
                      remaining: remainingCount(
                        tasks.where((t) => t.id != _original?.id).toList(),
                        members[i].uid,
                      ),
                      selected: _assigneeId == members[i].uid,
                      recommended: _recommendation?.uid == members[i].uid,
                      onTap: () {
                        setState(() {
                          _assigneeId = members[i].uid;
                        });
                      },
                    ),
                  ),
                ],
              ],
            ),
            if (_recommendation != null) ...[
              const SizedBox(height: 12),
              _RecommendationBox(recommendation: _recommendation!),
            ],
            const SizedBox(height: 20),

            // ── 마감일 ──
            AppInput(
              label: '마감일',
              hint: '연도-월-일',
              readOnly: true,
              onTap: _pickDate,
              controller: _dueText,
              suffixIcon: const Icon(
                Icons.calendar_today_outlined,
                size: 20,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 20),

            // ── 리마인드 ──
            Row(
              children: [
                Text('리마인드', style: label),
                const SizedBox(width: 6),
                Text(
                  '· 완료 전까지만',
                  style: AppTextStyles.caption12.copyWith(
                    color: AppColors.textTertiary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                // 지연은 칩으로 고르지 않는다 (항상 보내는 알림)
                for (final timing in ReminderTiming.values)
                  if (timing != ReminderTiming.overdue)
                    AppChip(
                      label: _reminderLabel(timing),
                      selected: _reminders.contains(timing),
                      onTap: () => _toggleReminder(timing),
                    ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '마감이 지나도 완료하지 않으면 3일 동안 매일 지연 알림이 자동으로 가요',
              style: AppTextStyles.caption12.copyWith(
                color: AppColors.textTertiary,
              ),
            ),
            const SizedBox(height: 32),
            AppButton(
              label: _isSaving ? '저장 중...' : '저장',
              onPressed: _save,
              expand: true,
            ),
          ],
        ),
      ),
    );
  }

  String _reminderLabel(ReminderTiming timing) => switch (timing) {
    ReminderTiming.d3 => 'D-3',
    ReminderTiming.d1 => 'D-1',
    ReminderTiming.dDay => '당일',
    ReminderTiming.overdue => '지연',
  };
}

/// 담당자 카드 한 장: 아바타 / 이름 / 업무 N개 / (추천)
class _MemberCard extends StatelessWidget {
  const _MemberCard({
    required this.member,
    required this.remaining,
    required this.selected,
    required this.recommended,
    required this.onTap,
  });

  final TeamMember member;

  /// 남은 업무 수
  final int remaining;
  final bool selected;
  final bool recommended;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // 아바타 글자: '팀원 B' → 'B', '나' → '나'
    final initial = member.name.startsWith('팀원 ')
        ? member.name.substring(3)
        : member.initial;

    return Semantics(
      button: true,
      selected: selected,
      label: '${member.name} 담당자로 선택',
      child: Material(
        color: selected ? AppColors.tint : AppColors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.button),
          side: BorderSide(
            color: selected ? AppColors.primary : AppColors.border,
            width: selected ? 1.5 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: 112,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AppAvatar(initial, size: AppAvatarSize.medium),
                const SizedBox(height: 6),
                Text(
                  member.name,
                  style: AppTextStyles.body14Medium,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  '업무 $remaining개',
                  style: AppTextStyles.caption12.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                if (recommended) ...[
                  const SizedBox(height: 4),
                  const AppBadge('추천', tone: AppBadgeTone.navy),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// AI 추천 이유 박스
class _RecommendationBox extends StatelessWidget {
  const _RecommendationBox({required this.recommendation});

  final AssigneeRecommendation recommendation;

  @override
  Widget build(BuildContext context) {
    final name = TeamStore.memberName(recommendation.uid);
    final reasons = recommendation.reasons;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.tint,
        borderRadius: BorderRadius.circular(AppRadius.input),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const AiMark(),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 예: 팀원 B를 추천해요. 선호 역할 "데이터 시각화" · 남은 업무 부담이 가장 적음
                Text(
                  '$name${_objectParticle(name)} 추천해요.'
                  '${reasons.isEmpty ? '' : ' ${reasons.join(' · ')}'}',
                  style: AppTextStyles.caption13Medium,
                ),
                if (recommendation.neededRoles.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    '필요한 역할: ${recommendation.neededRoles.join(', ')}',
                    style: AppTextStyles.caption12.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                // 상위 3명 점수표 (역할 50 · 부담 30 · 분배 20)
                for (var i = 0; i < recommendation.candidates.length && i < 3; i++)
                  _CandidateRow(rank: i + 1, candidate: recommendation.candidates[i]),
                const SizedBox(height: 4),
                Text(
                  '추천은 참고용, 직접 고른 사람이 최종 담당자예요',
                  style: AppTextStyles.caption12.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 후보 한 줄: 1. 팀원 B 86점 / 역할 50 · 부담 22 · 분배 14 / ⚠ 경고
class _CandidateRow extends StatelessWidget {
  const _CandidateRow({required this.rank, required this.candidate});

  final int rank;
  final AssigneeCandidate candidate;

  @override
  Widget build(BuildContext context) {
    final c = candidate;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$rank. ${TeamStore.memberName(c.uid)} ${c.total}점',
            style: AppTextStyles.caption13Medium,
          ),
          Text(
            '역할 ${c.roleScore}/$recommendRoleWeight · '
            '부담 ${c.loadScore}/$recommendLoadWeight · '
            '분배 ${c.balanceScore}/$recommendBalanceWeight',
            style: AppTextStyles.caption12.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          for (final w in c.warnings)
            Text(
              '⚠ $w',
              style: AppTextStyles.caption12.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
        ],
      ),
    );
  }
}

/// 이름 뒤에 붙일 "을/를".
/// 마지막 글자가 받침 있는 한글이면 '을'(예: 상재 → 상재를, 지은 → 지은을), 그 밖에는 '를'.
String _objectParticle(String name) {
  if (name.isEmpty) return '를';

  final code = name.codeUnitAt(name.length - 1);
  const first = 0xAC00; // 한글 '가' ~ '힣'
  const last = 0xD7A3;

  if (code < first || code > last) return '를';

  return (code - first) % 28 == 0 ? '를' : '을';
}
