import 'package:flutter/material.dart';

import '../../data/team_store.dart';
import '../../models/models.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/error_message.dart';
import '../../widgets/widgets.dart';
import 'board_widgets.dart';

/// 27-1 글쓰기 바텀시트를 연다. 글을 올리면 true.
/// [initial]: 처음 골라 둘 말머리 (27에서 필터를 골라 둔 상태면 그 말머리, 아니면 이슈)
Future<bool?> showPostFormSheet(BuildContext context, {PostCategory? initial}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true, // 키보드가 올라와도 가려지지 않게
    backgroundColor: AppColors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.sheet)),
    ),
    builder: (_) => _PostForm(initial: initial ?? PostCategory.issue),
  );
}

/// 27-1 글쓰기 (피그마 화면 27-1)
///
/// 말머리(이슈·공지) → 제목 → (이슈면) 어떤 업무? → 내용 → 올리기
/// 이슈는 해결 상태가 남고, 27-2에서 연결된 업무의 담당자를 다시 추천받을 수 있다.
class _PostForm extends StatefulWidget {
  const _PostForm({required this.initial});

  final PostCategory initial;

  @override
  State<_PostForm> createState() => _PostFormState();
}

class _PostFormState extends State<_PostForm> {
  late PostCategory _category = widget.initial;
  final _title = TextEditingController();
  final _body = TextEditingController();

  /// 연결할 업무 id (이슈만, null = 선택 안 함)
  String? _taskId;

  String? _titleError;
  bool _saving = false;

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final title = _title.text.trim();
    if (title.isEmpty) {
      setState(() => _titleError = '제목을 적어 주세요');
      return;
    }
    setState(() {
      _titleError = null;
      _saving = true;
    });
    try {
      await TeamStore.addPost(
        category: _category,
        title: title,
        body: _body.text.trim(),
        taskId: _category == PostCategory.issue ? _taskId : null,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      debugPrint('게시글 저장 오류: $e');
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(friendlyError('글을 올리지 못했어요.', e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final label = AppTextStyles.body14Medium;
    final isIssue = _category == PostCategory.issue;
    // 연결할 수 있는 업무: 아직 안 끝난 업무 (마감이 가까운 순서)
    final tasks = TeamStore.tasks.value.where((t) => !t.isDone).toList();

    return Padding(
      // 키보드 높이만큼 위로 올린다
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.screenH, 20, AppSpacing.screenH, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('글쓰기', style: AppTextStyles.title18),
              const SizedBox(height: 16),

              // ── 말머리 ──
              Text('말머리', style: label),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final c in PostCategory.values)
                    AppChip(
                      label: postCategoryLabel(c),
                      selected: _category == c,
                      onTap: () => setState(() => _category = c),
                    ),
                ],
              ),
              if (isIssue) ...[
                const SizedBox(height: 8),
                Text(
                  '이슈는 해결 상태가 남고, 담당자 재추천을 받을 수 있어요',
                  style: AppTextStyles.caption12.copyWith(color: AppColors.alert),
                ),
              ],
              const SizedBox(height: 16),

              // ── 제목 ──
              AppInput(
                label: '제목',
                hint: isIssue ? '예: 마감 못 맞출 것 같아요' : '한 줄로 적어 주세요',
                controller: _title,
                errorText: _titleError,
              ),

              // ── 이슈: 어떤 업무? ──
              if (isIssue) ...[
                const SizedBox(height: 16),
                Text('어떤 업무?', style: label),
                const SizedBox(height: 8),
                DropdownButtonFormField<String?>(
                  initialValue: _taskId,
                  isExpanded: true,
                  items: [
                    const DropdownMenuItem<String?>(value: null, child: Text('선택 안 함')),
                    for (final t in tasks)
                      DropdownMenuItem<String?>(
                        value: t.id,
                        child: Text('[${t.title}]', overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: (v) => setState(() => _taskId = v),
                ),
              ],
              const SizedBox(height: 16),

              // ── 내용 ──
              AppInput(
                label: '내용',
                hint: isIssue ? '어떤 점이 어려운지 적어 주세요' : '내용을 적어 주세요',
                controller: _body,
                maxLines: 4,
              ),
              const SizedBox(height: 20),
              AppButton(
                label: _saving ? '올리는 중...' : '올리기',
                expand: true,
                onPressed: _saving ? null : _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
