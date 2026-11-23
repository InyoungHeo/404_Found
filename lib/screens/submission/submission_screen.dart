import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../data/team_store.dart';
import '../../logic/evaluation_logic.dart';
import '../../models/models.dart';
import '../../router/routes.dart';
import '../../services/gemini_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/date_utils.dart';
import '../../widgets/widgets.dart';

/// 12 과제물 (피그마 화면 12, 12-1, 12-2)
///
/// 한 화면이 상태에 따라 세 가지 모양이 된다.
/// - 12   올리기 전: 마감 줄 + 점선 업로드 카드 + "올리고 나면" 안내
/// - 12-1 처음 올린 직후: "보고서.pdf를 올렸어요" + 게시물 + "AI 평가 받기" + 빈 피드백
/// - 12-2 평가·피드백 있음: 버전 고르기(v2 · 최신 / v1) + 새 버전 올리기 + 게시물 + 피드백 댓글
/// 12-1, 12-2에는 아래에 댓글 입력칸이 붙어 있다.
class SubmissionScreen extends StatefulWidget {
  const SubmissionScreen({super.key, required this.taskId});

  final String taskId;

  @override
  State<SubmissionScreen> createState() => _SubmissionScreenState();
}

class _SubmissionScreenState extends State<SubmissionScreen> {
  /// 지금 보고 있는 버전 (null이면 최신)
  int? _selectedVersion;

  /// 이 화면에서 방금 처음 올렸는지 (12-1 모양)
  bool _justUploadedFirst = false;

  final _comment = TextEditingController();
  final _commentFocus = FocusNode();
  bool _isChangeRequest = false;

  /// 답글을 달 댓글 (null이면 새 댓글)
  FeedbackComment? _replyTo;

  String get _taskId => widget.taskId;

  @override
  void dispose() {
    _comment.dispose();
    _commentFocus.dispose();
    super.dispose();
  }

  /// 과제물 올리기 / 새 버전 올리기: 휴대폰에서 PDF를 고른다
  Future<void> _upload() async {
    final FilePickerResult? picked;
    try {
      picked = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['pdf'],
        withData: true, // 파일 내용을 바로 받는다 (AI 평가에 보냄)
      );
    } catch (_) {
      _snack('파일을 열지 못했어요. 다시 시도해 주세요.');
      return;
    }
    if (picked == null || picked.files.isEmpty) return; // 고르지 않고 닫음

    final file = picked.files.single;
    final bytes = file.bytes;
    if (bytes == null) {
      _snack('파일을 읽지 못했어요. 다시 골라 주세요.');
      return;
    }
    if (!file.name.toLowerCase().endsWith('.pdf')) {
      _snack('PDF 파일만 올릴 수 있어요.');
      return;
    }
    if (bytes.length > GeminiService.maxPdfBytes) {
      final mb = (bytes.length / 1024 / 1024).toStringAsFixed(1);
      _snack('PDF가 너무 커요 ($mb MB). 14MB 이하로 올려 주세요.');
      return;
    }
    if (!mounted) return;

    final first = TeamStore.submissionsOf(_taskId).isEmpty;
    final added = TeamStore.addSubmission(_taskId, fileName: file.name, bytes: bytes);
    setState(() {
      _justUploadedFirst = first;
      _selectedVersion = null; // 최신(방금 올린 것)으로
    });
    if (!first) _snack('${added.fileName}${_objectParticle(added.fileName)} v${added.version}으로 올렸어요');
  }

  void _sendComment(int version) {
    final text = _comment.text.trim();
    if (text.isEmpty) return;
    TeamStore.addComment(
      _taskId,
      text: text,
      isChangeRequest: _isChangeRequest,
      submissionVersion: version,
      parentId: _replyTo?.id,
    );
    _comment.clear();
    setState(() {
      _isChangeRequest = false;
      _replyTo = null;
    });
    FocusScope.of(context).unfocus();
  }

  void _startReply(FeedbackComment comment) {
    setState(() => _replyTo = comment);
    _commentFocus.requestFocus();
  }

  void _snack(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        TeamStore.tasks,
        TeamStore.submissions,
        TeamStore.evaluations,
        TeamStore.comments,
      ]),
      builder: (context, _) {
        final task = TeamStore.taskById(_taskId);
        final versions = TeamStore.submissionsOf(_taskId);

        // 고른 버전이 없거나 사라졌으면 최신 버전
        final selected = versions.isEmpty
            ? null
            : versions.firstWhere(
                (s) => s.version == _selectedVersion,
                orElse: () => versions.last,
              );

        return Scaffold(
          appBar: AppTopBar(title: '과제물', subtitle: task?.title),
          body: SafeArea(
            top: false,
            child: selected == null
                ? _BeforeUpload(task: task, onUpload: _upload)
                : Column(
                    children: [
                      Expanded(child: _buildUploaded(versions, selected)),
                      _CommentBar(
                        controller: _comment,
                        focusNode: _commentFocus,
                        isChangeRequest: _isChangeRequest,
                        replyTo: _replyTo,
                        onChangeRequest: (v) => setState(() => _isChangeRequest = v),
                        onCancelReply: () => setState(() => _replyTo = null),
                        onSend: () => _sendComment(selected.version),
                      ),
                    ],
                  ),
          ),
        );
      },
    );
  }

  /// 12-1 / 12-2: 올린 과제물이 있을 때
  Widget _buildUploaded(List<Submission> versions, Submission selected) {
    final latest = versions.last;
    final evaluation = TeamStore.evaluationFor(_taskId, selected.version);
    final comments = TeamStore.commentsOf(_taskId);
    final topLevel = comments.where((c) => c.parentId == null).toList();
    // 12-1 모양: 방금 처음 올렸고 아직 평가·피드백이 없을 때
    final firstUploadView = _justUploadedFirst && versions.length == 1 && evaluation == null;

    return ListView(
      padding: const EdgeInsets.fromLTRB(AppSpacing.screenH, 8, AppSpacing.screenH, 24),
      children: [
        if (firstUploadView)
          _UploadedBanner(fileName: selected.fileName)
        else
          _VersionBar(
            versions: versions,
            selected: selected.version,
            onSelect: (v) => setState(() => _selectedVersion = v),
            onUpload: _upload,
          ),
        const SizedBox(height: 12),
        _PostCard(
          taskId: _taskId,
          submission: selected,
          isLatest: selected.version == latest.version,
          justUploaded: firstUploadView,
          evaluation: evaluation,
          commentCount: feedbackCount(comments),
          unresolved: unresolvedCount(comments),
          onTapComments: () => _commentFocus.requestFocus(),
          onOpenFile: () => _snack('PDF 보기는 Firebase 연결 후에 열려요'),
        ),
        const SizedBox(height: AppSpacing.section),
        Row(
          children: [
            Text('피드백', style: AppTextStyles.heading16),
            const SizedBox(width: 8),
            AppBadge('${topLevel.length}'),
            const Spacer(),
            if (topLevel.isNotEmpty)
              Text('최신순', style: AppTextStyles.caption12.copyWith(color: AppColors.textTertiary)),
          ],
        ),
        const SizedBox(height: 12),
        if (topLevel.isEmpty)
          const _EmptyFeedback()
        else
          AppCard(
            shadow: false,
            child: Column(
              children: [
                for (var i = 0; i < topLevel.length; i++) ...[
                  if (i > 0)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 14),
                      child: Divider(height: 1, color: AppColors.border),
                    ),
                  _CommentItem(
                    comment: topLevel[i],
                    // 답글: 오래된 것부터
                    replies: comments.where((c) => c.parentId == topLevel[i].id).toList().reversed.toList(),
                    latestVersion: latest.version,
                    uploaderId: selected.uploadedBy,
                    onReply: () => _startReply(topLevel[i]),
                    onToggleResolved: () => TeamStore.toggleResolved(_taskId, topLevel[i].id),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

// ───────────────────── 12 올리기 전 ─────────────────────

class _BeforeUpload extends StatelessWidget {
  const _BeforeUpload({required this.task, required this.onUpload});

  final Task? task;
  final VoidCallback onUpload;

  @override
  Widget build(BuildContext context) {
    final task = this.task;
    return ListView(
      padding: const EdgeInsets.fromLTRB(AppSpacing.screenH, 8, AppSpacing.screenH, 24),
      children: [
        if (task != null) ...[
          AppCard(
            shadow: false,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Text('마감', style: AppTextStyles.body14.copyWith(color: AppColors.textSecondary)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(formatMonthDayWeekdayTime(task.dueAt), style: AppTextStyles.body14Medium),
                ),
                AppBadge(dDayLabel(task.dueAt, today: TeamStore.today)),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
        // 점선 업로드 카드
        CustomPaint(
          painter: _DashedBorderPainter(),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 36, 20, 36),
            child: Column(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: AppColors.tint,
                    borderRadius: BorderRadius.circular(AppRadius.button),
                  ),
                  child: const Icon(Icons.file_upload_outlined, color: AppColors.secondary, size: 28),
                ),
                const SizedBox(height: 16),
                Text('아직 올린 과제물이 없어요', style: AppTextStyles.heading16),
                const SizedBox(height: 6),
                Text('PDF 최대 20MB', style: AppTextStyles.caption12.copyWith(color: AppColors.textTertiary)),
                const SizedBox(height: 20),
                AppButton(
                  label: '과제물 올리기',
                  icon: Icons.file_upload_outlined,
                  expand: true,
                  onPressed: onUpload,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.tint,
            borderRadius: BorderRadius.circular(AppRadius.card),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('올리고 나면', style: AppTextStyles.body14Medium),
              const SizedBox(height: 8),
              for (final line in const [
                '팀원들이 댓글로 피드백을 남길 수 있어요',
                '버튼 하나로 AI 평가를 받을 수 있어요',
                '다시 올리면 새 버전(v2, v3…)으로 쌓여요',
              ])
                _CheckLine(line),
            ],
          ),
        ),
      ],
    );
  }
}

/// 체크 표시 + 한 줄 안내 (12 "올리고 나면", 14 "평가 원칙")
class _CheckLine extends StatelessWidget {
  const _CheckLine(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 2),
            child: Icon(Icons.check_rounded, size: 16, color: AppColors.secondary),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: AppTextStyles.caption13Medium.copyWith(color: AppColors.textSecondary)),
          ),
        ],
      ),
    );
  }
}

/// 점선 테두리 (업로드 카드)
class _DashedBorderPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.borderStrong
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    final rect = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(AppRadius.card));
    final path = Path()..addRRect(rect);
    // 테두리를 따라가며 5px 그리고 4px 쉰다.
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        canvas.drawPath(metric.extractPath(distance, distance + 5), paint);
        distance += 9;
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// ───────────────────── 12-1 · 12-2 ─────────────────────

/// 12-1 맨 위: "보고서.pdf를 올렸어요"
class _UploadedBanner extends StatelessWidget {
  const _UploadedBanner({required this.fileName});

  final String fileName;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      shadow: false,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Container(
            width: 24,
            height: 24,
            decoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
            child: const Icon(Icons.check_rounded, size: 15, color: AppColors.textOnPrimary),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text('$fileName${_objectParticle(fileName)} 올렸어요', style: AppTextStyles.body14Medium),
          ),
        ],
      ),
    );
  }
}

/// 12-2 맨 위: 버전 칩들 + "새 버전 올리기"
class _VersionBar extends StatelessWidget {
  const _VersionBar({
    required this.versions,
    required this.selected,
    required this.onSelect,
    required this.onUpload,
  });

  final List<Submission> versions;
  final int selected;
  final ValueChanged<int> onSelect;
  final VoidCallback onUpload;

  @override
  Widget build(BuildContext context) {
    final latest = versions.last.version;
    return Row(
      children: [
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                // 최신 버전이 맨 앞
                for (final s in versions.reversed) ...[
                  AppChip(
                    label: s.version == latest ? 'v${s.version} · 최신' : 'v${s.version}',
                    selected: s.version == selected,
                    onTap: () => onSelect(s.version),
                  ),
                  const SizedBox(width: 6),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        AppButton(
          label: '새 버전 올리기',
          icon: Icons.file_upload_outlined,
          style: AppButtonStyle.outline,
          size: AppButtonSize.small,
          onPressed: onUpload,
        ),
      ],
    );
  }
}

/// 과제물 게시물 카드: 올린 사람 / 미리보기 / 파일 줄 / AI 평가
class _PostCard extends StatelessWidget {
  const _PostCard({
    required this.taskId,
    required this.submission,
    required this.isLatest,
    required this.justUploaded,
    required this.evaluation,
    required this.commentCount,
    required this.unresolved,
    required this.onTapComments,
    required this.onOpenFile,
  });

  final String taskId;
  final Submission submission;
  final bool isLatest;
  final bool justUploaded;
  final AiEvaluation? evaluation;
  final int commentCount;
  final int unresolved;
  final VoidCallback onTapComments;
  final VoidCallback onOpenFile;

  @override
  Widget build(BuildContext context) {
    final name = TeamStore.memberName(submission.uploadedBy);
    final uploadedAt = submission.uploadedAt;
    final when = justUploaded || uploadedAt == null
        ? '방금 올림'
        : '${uploadedAt.month}/${uploadedAt.day} ${formatTime(uploadedAt)} · v${submission.version} 올림';
    final pages = submission.pageCount == null ? '' : ' · ${submission.pageCount}쪽';
    final evaluation = this.evaluation;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 올린 사람
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Row(
              children: [
                AppAvatar(_initial(name), size: AppAvatarSize.medium),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name, style: AppTextStyles.body14Medium),
                      Text(when, style: AppTextStyles.caption12.copyWith(color: AppColors.textTertiary)),
                    ],
                  ),
                ),
                if (isLatest && !justUploaded) const AppBadge('최신', tone: AppBadgeTone.navy),
              ],
            ),
          ),
          // 미리보기 (실제 PDF 미리보기는 Firebase Storage 연결 후)
          InkWell(onTap: onOpenFile, child: const _PdfPreview()),
          // 파일 줄
          InkWell(
            onTap: onOpenFile,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Row(
                children: [
                  const Icon(Icons.description_outlined, color: AppColors.secondary, size: 22),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(submission.fileName, style: AppTextStyles.body14Medium),
                        Text(
                          'PDF · ${submission.sizeLabel}$pages · 누르면 전체 화면',
                          style: AppTextStyles.caption12.copyWith(color: AppColors.textTertiary),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (evaluation != null)
            // 12-2: AI 평가 점수 + 피드백 수
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
              child: Row(
                children: [
                  _ScorePill(
                    score: evaluation.totalScore,
                    onTap: () => context.push(
                      Routes.evaluationResult(taskId, version: submission.version),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _CommentPill(count: commentCount, unresolved: unresolved, onTap: onTapComments),
                ],
              ),
            )
          else
            // 12-1: 아직 AI 평가 전
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.tint,
                      borderRadius: BorderRadius.circular(AppRadius.input),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const AiMark(),
                            const SizedBox(width: 8),
                            Text('아직 AI 평가 전이에요', style: AppTextStyles.body14Medium),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '평가 기준에 맞춰 점수와 고칠 점을 알려드려요.',
                          style: AppTextStyles.caption12.copyWith(color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  AppButton(
                    label: 'AI 평가 받기',
                    icon: Icons.auto_awesome_outlined,
                    expand: true,
                    // 과제 유형을 고르면 바로 평가가 시작된다 (14 AI 평가 중)
                    onPressed: () => _startAiEvaluation(context, taskId, submission.version),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '평가는 1분 정도 걸려요. 끝날 때까지 앱을 닫지 말아 주세요.',
                    textAlign: TextAlign.center,
                    style: AppTextStyles.caption12.copyWith(color: AppColors.textTertiary),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// "AI 평가 받기": 과제 유형을 고르고 → 14 AI 평가 중으로
/// 한 번 고른 유형은 기억해서 다음에 미리 선택돼 있다.
Future<void> _startAiEvaluation(BuildContext context, String taskId, int version) async {
  final chosen = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _TaskTypeSheet(selected: TeamStore.taskTypes[taskId]),
  );
  if (chosen == null || !context.mounted) return;
  TeamStore.taskTypes[taskId] = chosen;
  context.push(Routes.evaluate(taskId, version: version));
}

/// 과제 유형 고르기 (AI 평가 받기 누를 때 아래에서 올라오는 창)
class _TaskTypeSheet extends StatelessWidget {
  const _TaskTypeSheet({this.selected});

  /// 지난번에 고른 유형 (없으면 null)
  final String? selected;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.screenH, 0, AppSpacing.screenH, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('과제 유형을 골라 주세요', style: AppTextStyles.heading16),
            const SizedBox(height: 4),
            Text(
              '유형에 맞는 기준으로 평가해요',
              style: AppTextStyles.caption12.copyWith(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 8),
            for (final type in GeminiService.taskTypes)
              ListTile(
                contentPadding: EdgeInsets.zero,
                visualDensity: VisualDensity.compact,
                title: Text(type, style: AppTextStyles.body14Medium),
                trailing: type == selected
                    ? const Icon(Icons.check_rounded, color: AppColors.secondary)
                    : null,
                onTap: () => Navigator.of(context).pop(type),
              ),
          ],
        ),
      ),
    );
  }
}

/// 회색 바탕 위 흰 종이 모양 (PDF 미리보기 자리)
class _PdfPreview extends StatelessWidget {
  const _PdfPreview();

  @override
  Widget build(BuildContext context) {
    Widget line(double widthFactor) => FractionallySizedBox(
          widthFactor: widthFactor,
          alignment: Alignment.centerLeft,
          child: Container(
            height: 5,
            margin: const EdgeInsets.only(top: 9),
            decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(3)),
          ),
        );
    return Container(
      height: 236,
      color: AppColors.tint,
      alignment: Alignment.center,
      child: Container(
        width: 150,
        height: 196,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('보고서', style: AppTextStyles.caption12Strong),
            const SizedBox(height: 4),
            line(1),
            line(1),
            line(.7),
            const SizedBox(height: 14),
            line(1),
            line(1),
            line(.55),
            const SizedBox(height: 14),
            line(1),
            line(.85),
          ],
        ),
      ),
    );
  }
}

/// 남색 알약: "✦ AI 평가 78점 ›" (→ 15 결과)
class _ScorePill extends StatelessWidget {
  const _ScorePill({required this.score, required this.onTap});

  final int score;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.primary,
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 7, 8, 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.auto_awesome, size: 14, color: AppColors.textOnPrimary),
              const SizedBox(width: 4),
              Text('AI 평가 $score점',
                  style: AppTextStyles.caption12Strong.copyWith(color: AppColors.textOnPrimary)),
              const Icon(Icons.chevron_right_rounded, size: 16, color: AppColors.textOnPrimary),
            ],
          ),
        ),
      ),
    );
  }
}

/// 연한 알약: 피드백 수 · 미해결 수 (누르면 댓글 입력칸으로)
class _CommentPill extends StatelessWidget {
  const _CommentPill({required this.count, required this.unresolved, required this.onTap});

  final int count;
  final int unresolved;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final label = count == 0 ? '' : (unresolved > 0 ? '피드백 $count · 미해결 $unresolved' : '피드백 $count');
    return Material(
      color: AppColors.tint,
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.chat_bubble_outline_rounded, size: 14, color: AppColors.textSecondary),
              if (label.isNotEmpty) ...[
                const SizedBox(width: 4),
                Text(label, style: AppTextStyles.caption12.copyWith(color: AppColors.textSecondary)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// 피드백이 없을 때
class _EmptyFeedback extends StatelessWidget {
  const _EmptyFeedback();

  @override
  Widget build(BuildContext context) {
    return AppCard(
      shadow: false,
      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
      child: Column(
        children: [
          Text('아직 피드백이 없어요', style: AppTextStyles.body14Medium),
          const SizedBox(height: 4),
          Text(
            '팀원이 댓글로 피드백을 남기면 여기에 쌓여요.',
            textAlign: TextAlign.center,
            style: AppTextStyles.caption12.copyWith(color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}

/// 피드백 댓글 하나 (+ 답글)
class _CommentItem extends StatelessWidget {
  const _CommentItem({
    required this.comment,
    required this.replies,
    required this.latestVersion,
    required this.uploaderId,
    required this.onReply,
    required this.onToggleResolved,
  });

  final FeedbackComment comment;
  final List<FeedbackComment> replies;
  final int latestVersion;

  /// 과제물 올린 사람 (답글에 "작성자" 배지)
  final String uploaderId;
  final VoidCallback onReply;
  final VoidCallback onToggleResolved;

  @override
  Widget build(BuildContext context) {
    final resolved = comment.isChangeRequest && comment.resolved;
    final oldVersion = comment.submissionVersion != null && comment.submissionVersion != latestVersion;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppAvatar(_initial(TeamStore.memberName(comment.authorId))),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _CommentHeader(
                    comment: comment,
                    badges: [
                      if (oldVersion) AppBadge('v${comment.submissionVersion}', tone: AppBadgeTone.line),
                      comment.isChangeRequest
                          ? AppBadge('수정 요청', tone: resolved ? AppBadgeTone.line : AppBadgeTone.alert)
                          : const AppBadge('의견', tone: AppBadgeTone.line),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    comment.text,
                    style: AppTextStyles.body14.copyWith(
                      color: resolved ? AppColors.textTertiary : AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      InkWell(
                        onTap: onReply,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Text('답글 달기',
                              style: AppTextStyles.caption12.copyWith(color: AppColors.textSecondary)),
                        ),
                      ),
                      const Spacer(),
                      if (comment.isChangeRequest)
                        AppButton(
                          label: resolved ? '해결됨' : '해결로 표시',
                          icon: Icons.check_rounded,
                          style: resolved ? AppButtonStyle.tonal : AppButtonStyle.outline,
                          size: AppButtonSize.small,
                          onPressed: onToggleResolved,
                        ),
                    ],
                  ),
                  // 답글
                  for (final reply in replies)
                    Container(
                      margin: const EdgeInsets.only(top: 8),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.tint,
                        borderRadius: BorderRadius.circular(AppRadius.input),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          AppAvatar(_initial(TeamStore.memberName(reply.authorId))),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _CommentHeader(
                                  comment: reply,
                                  badges: [
                                    if (reply.authorId == uploaderId)
                                      const AppBadge('작성자', tone: AppBadgeTone.line),
                                  ],
                                  badgesAfterName: true,
                                ),
                                const SizedBox(height: 2),
                                Text(reply.text, style: AppTextStyles.body14Medium),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// 댓글 윗줄: 이름 · 시각 · 배지들
class _CommentHeader extends StatelessWidget {
  const _CommentHeader({required this.comment, required this.badges, this.badgesAfterName = false});

  final FeedbackComment comment;
  final List<Widget> badges;

  /// true: 이름 바로 뒤에 배지 (답글의 "작성자"), false: 오른쪽 끝에 배지
  final bool badgesAfterName;

  @override
  Widget build(BuildContext context) {
    final at = comment.createdAt;
    final time = at == null ? '' : '${at.month}/${at.day} ${formatTime(at)}';
    final name = Text(TeamStore.memberName(comment.authorId), style: AppTextStyles.body14Medium);
    final timeText = Text(time, style: AppTextStyles.caption12.copyWith(color: AppColors.textTertiary));
    final badgeRow = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < badges.length; i++) ...[
          if (i > 0) const SizedBox(width: 4),
          badges[i],
        ],
      ],
    );
    return Row(
      children: [
        name,
        const SizedBox(width: 6),
        if (badgesAfterName && badges.isNotEmpty) ...[badgeRow, const SizedBox(width: 6)],
        Flexible(child: timeText),
        if (!badgesAfterName) ...[const Spacer(), badgeRow],
      ],
    );
  }
}

/// 아래 고정 댓글 입력칸: 내 아바타 / 입력칸(+ 수정 요청 체크) / 보내기
class _CommentBar extends StatelessWidget {
  const _CommentBar({
    required this.controller,
    required this.focusNode,
    required this.isChangeRequest,
    required this.replyTo,
    required this.onChangeRequest,
    required this.onCancelReply,
    required this.onSend,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool isChangeRequest;
  final FeedbackComment? replyTo;
  final ValueChanged<bool> onChangeRequest;
  final VoidCallback onCancelReply;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    final replyTo = this.replyTo;
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.white,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (replyTo != null)
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${TeamStore.memberName(replyTo.authorId)}에게 답글 남기는 중',
                    style: AppTextStyles.caption12.copyWith(color: AppColors.textSecondary),
                  ),
                ),
                IconButton(
                  onPressed: onCancelReply,
                  tooltip: '답글 취소',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.close_rounded, size: 18, color: AppColors.textTertiary),
                ),
              ],
            ),
          Row(
            children: [
              const AppAvatar('나', size: AppAvatarSize.medium),
              const SizedBox(width: 8),
              Expanded(
                child: Container(
                  height: 46,
                  padding: const EdgeInsets.only(left: 14, right: 6),
                  decoration: BoxDecoration(
                    color: AppColors.background,
                    borderRadius: BorderRadius.circular(23),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: controller,
                          focusNode: focusNode,
                          style: AppTextStyles.body14,
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) => onSend(),
                          decoration: InputDecoration(
                            hintText: replyTo == null ? '댓글로 피드백 남기기' : '답글 남기기',
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            filled: false,
                            isDense: true,
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                      ),
                      // 답글에는 수정 요청 체크가 없다
                      if (replyTo == null)
                        InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () => onChangeRequest(!isChangeRequest),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                            decoration: BoxDecoration(
                              color: AppColors.white,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: AppColors.borderStrong),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                AppCheckbox(value: isChangeRequest, onChanged: onChangeRequest, size: 14),
                                const SizedBox(width: 4),
                                Text('수정 요청', style: AppTextStyles.micro11),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Material(
                color: AppColors.primary,
                shape: const CircleBorder(),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: onSend,
                  child: const SizedBox(
                    width: 44,
                    height: 44,
                    child: Icon(Icons.arrow_upward_rounded, color: AppColors.textOnPrimary),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 아바타 글자: '팀원 B' → 'B', '나' → '나'
String _initial(String name) {
  if (name.isEmpty) return '?';
  return name.startsWith('팀원 ') ? name.substring(3) : name.substring(0, 1);
}

/// 파일 이름 뒤 "을/를" (예: 보고서.pdf를). 영어·숫자로 끝나면 읽는 소리로 판단하기 어려워 '를'.
String _objectParticle(String text) {
  if (text.isEmpty) return '를';
  final code = text.codeUnitAt(text.length - 1);
  if (code < 0xAC00 || code > 0xD7A3) return '를';
  return (code - 0xAC00) % 28 == 0 ? '를' : '을';
}
