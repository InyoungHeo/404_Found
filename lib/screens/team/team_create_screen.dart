import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../models/models.dart';
import '../../router/routes.dart';
import '../../services/team_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/date_utils.dart';
import '../../utils/validators.dart';
import '../../widgets/widgets.dart';
import '../../utils/error_message.dart';

/// 04 팀 만들기 (피그마 화면 04)
///
/// 팀 이름·과목명·최종 마감일을 넣고 "팀 만들기"를 누르면
/// 초대 코드 카드가 나타나고, 버튼이 "다음"(→ 06-1 이 팀에서 맡을 역할)으로 바뀐다.
/// 팀은 Firestore teams/{teamId}에 저장된다 (TeamService.createTeam, 초대 코드 중복 확인 포함).
class TeamCreateScreen extends StatefulWidget {
  const TeamCreateScreen({super.key});

  @override
  State<TeamCreateScreen> createState() => _TeamCreateScreenState();
}

class _TeamCreateScreenState extends State<TeamCreateScreen> {
  final _name = TextEditingController();
  final _course = TextEditingController();
  final _dueText = TextEditingController(); // 날짜를 글자로 보여 주는 칸
  DateTime? _due;
  String? _nameError;

  /// 만든 팀 (만들기 전에는 null)
  Team? _created;

  /// 저장 중이면 true (버튼을 두 번 누르지 못하게)
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _course.dispose();
    _dueText.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _due ?? now.add(const Duration(days: 30)),
      firstDate: now,
      lastDate: DateTime(now.year + 2),
    );
    if (picked == null) return;
    setState(() {
      _due = picked;
      _dueText.text = formatYmd(picked);
    });
  }

  Future<void> _create() async {
    setState(() => _nameError = validateRequired(_name.text, '팀 이름'));
    if (_nameError != null || _saving) return;

    FocusScope.of(context).unfocus(); // 키보드 내리기
    setState(() => _saving = true);
    try {
      final team = await TeamService.createTeam(
        name: _name.text.trim(),
        course: _course.text.trim().isEmpty ? null : _course.text.trim(),
        finalDueAt: _due,
      );
      if (!mounted) return;
      setState(() => _created = team);
    } catch (e) {
      debugPrint('팀 만들기 오류: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(friendlyError('팀을 만들지 못했어요.', e))),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _copyCode() async {
    final code = _created?.inviteCode;
    if (code == null) return;
    await Clipboard.setData(ClipboardData(text: code));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('초대 코드 $code 를 복사했어요')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final created = _created;
    return Scaffold(
      appBar: const AppTopBar(title: '팀 만들기'),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
              children: [
                AppInput(
                  label: '팀 이름',
                  hint: '예: 404_FOUND',
                  controller: _name,
                  errorText: _nameError,
                  readOnly: created != null,
                ),
                const SizedBox(height: 18),
                AppInput(
                  label: '과목명',
                  hint: '예: 데이터사이언스 캡스톤',
                  controller: _course,
                  readOnly: created != null,
                ),
                const SizedBox(height: 18),
                AppInput(
                  label: '최종 마감일',
                  hint: '연도-월-일',
                  controller: _dueText,
                  readOnly: true,
                  onTap: created == null ? _pickDate : null,
                  suffixIcon: const Icon(Icons.calendar_today_outlined, size: 20),
                ),
                const SizedBox(height: 18),
                const AppNotice('만든 사람이 팀장이 돼요. 팀장은 AI 제안 승인 권한을 가져요. 업무는 팀원 누구나 만들고 지울 수 있고, 완료 체크는 담당자 본인만 할 수 있어요.'),
                if (created != null) ...[
                  const SizedBox(height: 18),
                  _InviteCodeCard(code: created.inviteCode, onCopy: _copyCode),
                ],
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
              child: created == null
                  ? AppButton(
                      label: _saving ? '만드는 중...' : '팀 만들기',
                      onPressed: _saving ? null : _create,
                      expand: true,
                    )
                  // 다음: 06-1 이 팀에서 맡을 역할 확인 (06-1에서 이 팀을 "지금 보는 팀"으로 정한다)
                  : AppButton(
                      label: '다음',
                      onPressed: () => context.push(Routes.teamRoles(created.id)),
                      expand: true,
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 남색 카드: 팀이 만들어졌어요! + 초대 코드 + 코드 복사 버튼
class _InviteCodeCard extends StatelessWidget {
  const _InviteCodeCard({required this.code, required this.onCopy});

  final String code;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          Text(
            '팀이 만들어졌어요!',
            style: AppTextStyles.heading16.copyWith(color: AppColors.textOnPrimary),
          ),
          const SizedBox(height: 2),
          Text(
            '팀원에게 초대 코드를 보내 주세요',
            style: AppTextStyles.caption13Medium.copyWith(color: AppColors.textOnPrimarySub),
          ),
          const SizedBox(height: AppSpacing.gap),
          Text(
            code,
            style: AppTextStyles.display28.copyWith(
              color: AppColors.textOnPrimary,
              letterSpacing: 2,
            ),
          ),
          const SizedBox(height: AppSpacing.gap),
          Material(
            color: AppColors.white,
            borderRadius: BorderRadius.circular(AppRadius.small),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onCopy,
              child: SizedBox(
                height: 38,
                width: double.infinity,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.copy_rounded, size: 16, color: AppColors.primary),
                    const SizedBox(width: 6),
                    Text('코드 복사', style: AppTextStyles.caption13Medium),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
