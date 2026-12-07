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
import '../../utils/error_message.dart';

/// 10 새 업무 · 수정 (피그마 화면 10)
///
/// - taskId가 없으면 "새 업무", 있으면 그 업무를 불러와 "업무 수정"
/// - 담당자 카드 3장 (팀원별 남은 업무 수 표시)
/// - "AI 추천 받기":
///   1) Gemini가 필요한 역할과 난이도를 판단 (난이도는 팀의 다른 업무와 비교해서 제안)
///   2) 담당자는 계산(logic/task_logic.dart recommendAssignee)이 고른다
///      선호 역할이 맞는 사람 중에서 맡았을 때 업무가 가장 고르게 나뉘는 사람 → 상위 3명을 보여줌
///   3) Gemini가 실패하면 업무 글의 단어로 역할을 찾는다
/// - 난이도는 AI가 제안하고 사람이 확정한다 (쉬움 · 보통 · 어려움)
/// - 저장하면 Firestore teams/{teamId}/tasks에 저장되고 팀원 화면에 실시간 반영
/// - 마감일, 리마인드 (D-3 · D-1 · 당일 중 선택 — 완료 전까지만)
///   지연 알림(마감 1~3일 지남)은 고르지 않아도 항상 간다 (Cloud Function)
class TaskFormScreen extends StatefulWidget {
  const TaskFormScreen({super.key, this.taskId, this.initialTitle});

  /// 수정할 업무 id (새 업무면 null)
  final String? taskId;

  /// 새 업무 화면에 미리 넣어 둘 업무명 (23 AI 도우미 "이 업무 만들기")
  final String? initialTitle;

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

  /// 마지막 추천에 쓴 역할 (난이도를 바꾸면 Gemini 없이 다시 계산할 때 쓴다)
  List<String>? _lastRoles;

  final _gemini = GeminiService();

  /// 업무명 입력 오류 문구
  String? _titleError;

  /// 과제 유형 (필수): assignmentTypes 중 하나 또는 assignmentTypeOther("기타")
  String? _typeChoice;

  /// "기타"를 골랐을 때 직접 쓴 과제 유형
  final _typeOther = TextEditingController();

  /// 과제 유형 오류 문구 (안 고르고 저장했을 때)
  String? _typeError;

  /// "기타" 직접 입력칸 오류 문구
  String? _typeOtherError;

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
        // 담당자가 나가서 비어 있는 업무(미배정)는 아무도 안 고른 상태로 시작 → 저장 전에 다시 고르게
        _assigneeId = task.assigneeId.isEmpty ? null : task.assigneeId;
        _dueAt = task.dueAt;
        _dueText.text = formatYmd(task.dueAt);
        _reminders = task.reminders.toSet();
        _difficulty = task.difficulty;
        _difficultyTouched = task.difficulty != null;
        _requiredRoles = task.requiredRoles;
        // 과제 유형: 목록에 있으면 그대로, 없으면 "기타" + 직접 입력 (예전 업무는 비어 있어서 다시 골라야 저장된다)
        final type = task.assignmentType;
        if (assignmentTypes.contains(type)) {
          _typeChoice = type;
        } else if (type.isNotEmpty) {
          _typeChoice = assignmentTypeOther;
          _typeOther.text = type;
        }
      }
    } else if (widget.initialTitle != null) {
      _title.text = widget.initialTitle!;
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _typeOther.dispose();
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

    setState(() {
      _analyzing = false;
      _aiNote = note;
      _lastRoles = roles;
      _recalculate();
    });
  }

  /// 추천 다시 계산 (Gemini 없이). 난이도를 바꾸면 이 업무의 무게가 달라져서 순서가 바뀔 수 있다.
  /// setState 안에서 부른다.
  void _recalculate() {
    final result = recommendAssignee(
      title: _title.text.trim(),
      description: _description.text,
      dueAt: _dueAt,
      members: TeamStore.members.value,
      // 수정 중인 업무는 빼고 센다 (자기 자신 때문에 업무량이 늘지 않게)
      tasks: TeamStore.tasks.value.where((t) => t.id != _original?.id).toList(),
      events: TeamStore.events.value,
      requiredRoles: _lastRoles,
      difficulty: _difficulty ?? 2,
    );
    if (result == null) return;
    _requiredRoles = _lastRoles ?? result.neededRoles;
    _recommendation = result;
    _assigneeId = result.uid; // 추천한 사람을 미리 골라 둔다. 다른 사람을 눌러 바꿀 수 있다.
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

    final typeOther = _typeOther.text.trim();

    setState(() {
      _titleError = title.isEmpty ? '업무명을 입력해 주세요' : null;
      _typeError = _typeChoice == null ? '과제 유형을 골라야 저장할 수 있어요' : null;
      // "기타"는 직접 쓴 이름이 AI 평가에 그대로 들어가서, 비었거나 너무 길면 막는다
      _typeOtherError = _typeChoice != assignmentTypeOther
          ? null
          : typeOther.isEmpty
          ? '과제 유형을 적어 주세요'
          : typeOther.length > 30
          ? '과제 유형은 30자 이내로 적어 주세요'
          : null;
    });

    if (_titleError != null || _typeError != null || _typeOtherError != null) return;

    // 저장할 과제 유형: "기타"면 직접 쓴 이름
    final assignmentType = _typeChoice == assignmentTypeOther ? typeOther : _typeChoice!;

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
          assignmentType: assignmentType,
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
          // 난이도 선택을 취소했으면 저장된 난이도도 지운다
          clearDifficulty: _difficulty == null,
          requiredRoles: _requiredRoles,
          assignmentType: assignmentType,
        );

        await TeamStore.updateTask(updatedTask);
      }

      if (!mounted) return;

      _snack(original == null ? '업무를 만들었어요' : '업무를 수정했어요');
      context.pop();
    } catch (e) {
      debugPrint('업무 저장 오류: $e');
      if (!mounted) return;

      _snack(friendlyError('저장에 실패했어요.', e));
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

            // ── 과제 유형 (필수, 게시판 "어떤 업무?"와 같은 선택 칸) ──
            Text.rich(
              const TextSpan(
                children: [
                  TextSpan(text: '과제 유형 '),
                  TextSpan(text: '*', style: TextStyle(color: AppColors.alert)),
                ],
              ),
              style: label,
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              initialValue: _typeChoice,
              isExpanded: true,
              hint: const Text('과제 유형을 골라 주세요'),
              decoration: InputDecoration(errorText: _typeError),
              items: [
                for (final t in assignmentTypes)
                  DropdownMenuItem<String>(value: t, child: Text(t)),
                const DropdownMenuItem<String>(
                  value: assignmentTypeOther,
                  child: Text('기타 (직접 입력)'),
                ),
              ],
              onChanged: (v) => setState(() {
                _typeChoice = v;
                _typeError = null;
                _typeOtherError = null;
              }),
            ),
            if (_typeChoice == assignmentTypeOther) ...[
              const SizedBox(height: 8),
              AppInput(
                hint: '예: 포트폴리오, 코드 리뷰 보고서',
                controller: _typeOther,
                errorText: _typeOtherError,
                onChanged: (_) {
                  if (_typeOtherError != null) {
                    setState(() => _typeOtherError = null);
                  }
                },
              ),
            ],
            const SizedBox(height: 20),
            AppInput(
              label: '설명 · 요구사항 (교수님 강조사항 포함)',
              hint: '요구사항과 교수님 강조사항을 적어 주세요\n예: 10쪽 이내, 시각화 3개 이상',
              controller: _description,
              maxLines: 3,
              // AI 평가가 받는 최대 글자 수와 같게 (넘으면 평가가 거부되므로 입력할 때 막음)
              maxLength: GeminiService.maxDescriptionLength,
            ),
            const SizedBox(height: 8),
            const _EvaluationNote(),
            const SizedBox(height: 20),

            // ── 난이도 (AI 제안 → 사람이 확정) ──
            Row(
              children: [
                Text('난이도', style: label),
                const SizedBox(width: 6),
                Text(
                  '· 비워 두면 AI가 제안해요',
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
                      if (_difficulty == d) {
                        // 고른 칩을 다시 누르면 선택 취소 → "안 정함" (AI 제안을 다시 받을 수 있음)
                        _difficulty = null;
                        _difficultyTouched = false;
                      } else {
                        _difficulty = d;
                        _difficultyTouched = true;
                      }
                      // 이미 추천을 받았으면 바뀐 난이도로 다시 계산
                      if (_recommendation != null) _recalculate();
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
/// 설명 칸 아래 안내: 과제 유형과 설명이 AI 평가 기준으로 쓰인다 (피그마 10 · 설명 칸 밖으로 뺀 안내)
class _EvaluationNote extends StatelessWidget {
  const _EvaluationNote();

  @override
  Widget build(BuildContext context) {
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
                Text(
                  'AI 평가 때 과제 유형과 이 내용을 평가 기준으로 써요',
                  style: AppTextStyles.caption13Medium,
                ),
                const SizedBox(height: 2),
                Text(
                  '교수님 강조사항도 꼭 적어 주세요',
                  style: AppTextStyles.caption12.copyWith(color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RecommendationBox extends StatelessWidget {
  const _RecommendationBox({required this.recommendation});

  final AssigneeRecommendation recommendation;

  @override
  Widget build(BuildContext context) {
    final name = TeamStore.memberName(recommendation.uid);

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
                Text(
                  assigneeHeadline(name, recommendation),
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
                const SizedBox(height: 4),
                Text(
                  '업무량은 지금까지 맡은 업무(완료 포함)의 난이도 합이에요 (쉬움 1 · 보통 2 · 어려움 3)',
                  style: AppTextStyles.caption12.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                // 상위 3명: 맡으면 업무가 얼마나 고르게 나뉘는지
                for (var i = 0; i < recommendation.candidates.length && i < 3; i++)
                  _CandidateRow(
                    rank: i + 1,
                    candidate: recommendation.candidates[i],
                    best: recommendation.minGap,
                  ),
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

/// 후보 한 줄
/// 1. 박해림 · 가장 고르게 나뉘어요
///    맡으면 업무량 0 → 2
///    ⚠ 마감일에 개인 일정이 있어요
/// (업무량은 "이 사람이 맡았다고 치면"의 값이라, 난이도를 바꾸면 화살표 뒤 숫자만 바뀐다)
class _CandidateRow extends StatelessWidget {
  const _CandidateRow({
    required this.rank,
    required this.candidate,
    required this.best,
  });

  final int rank;
  final AssigneeCandidate candidate;

  /// 1순위 후보의 차이 (비교 문구용)
  final int best;

  @override
  Widget build(BuildContext context) {
    final c = candidate;
    final evenness = c.gap == best
        ? '가장 고르게 나뉘어요'
        : c.gap - best <= 2
        ? '비교적 고르게 나뉘어요'
        : '업무가 한쪽으로 몰려요';
    final uneven = c.gap - best > 2;
    // ⚠ 기호만 빨간색
    const warnMark = TextSpan(
      text: '⚠ ',
      style: TextStyle(color: AppColors.alert),
    );
    final after = c.loadsAfter[c.uid] ?? c.loadBefore;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text.rich(
            TextSpan(
              children: [
                TextSpan(text: '$rank. ${TeamStore.memberName(c.uid)} · '),
                if (uneven) warnMark,
                TextSpan(text: evenness),
              ],
            ),
            style: AppTextStyles.caption13Medium,
          ),
          Text(
            '맡으면 업무량 ${c.loadBefore} → $after',
            style: AppTextStyles.caption12.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          if (c.matchedRoles.isNotEmpty)
            Text(
              '선호 역할 일치: ${c.matchedRoles.join(', ')}',
              style: AppTextStyles.caption12.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          // "업무가 한쪽으로 몰려요"는 첫 줄 문구로 이미 보여준다
          for (final w in c.warnings.where((w) => w != '업무가 한쪽으로 몰려요'))
            Text.rich(
              TextSpan(children: [warnMark, TextSpan(text: w)]),
              style: AppTextStyles.caption12.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
        ],
      ),
    );
  }
}
