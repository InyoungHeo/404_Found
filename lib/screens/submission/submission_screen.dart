import 'dart:typed_data';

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
import '../../utils/error_message.dart';

/// 12 과제물 (피그마 화면 12, 12-1, 12-2)
///
/// 한 화면이 상태에 따라 세 가지 모양이 된다.
/// - 12   올리기 전: 마감 줄 + 점선 업로드 카드 + "올리고 나면" 안내
/// - 12-1 처음 올린 직후: "보고서.pdf를 올렸어요" + 게시물 + "AI 평가 받기" + 빈 피드백
/// - 12-2 평가·피드백 있음: 버전 고르기(v2 · 최신 / v1) + 새 버전 올리기 + 게시물 + 피드백 댓글
/// 12-1, 12-2에는 아래에 댓글 입력칸이 붙어 있다.
/// 과제물 카드의 ··· 버튼 → 12-4 메뉴(PDF 내려받기 · 이 버전 삭제) → 12-5 삭제 확인
/// (삭제는 내가 올린 과제물만, 내려받기는 팀원 누구나)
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

  /// 과제물을 Storage에 올리는 중인지 (두 번 눌러 두 번 올라가지 않게)
  bool _uploading = false;

  /// PDF를 내려받는 중인지 (두 번 눌러 저장 창이 두 번 뜨지 않게)
  bool _downloading = false;

  String get _taskId => widget.taskId;

  @override
  void dispose() {
    _comment.dispose();
    _commentFocus.dispose();
    super.dispose();
  }

  /// 과제물 올리기 / 새 버전 올리기: 휴대폰에서 PDF를 고른다
  Future<void> _upload() async {
    if (_uploading) return; // 올리는 중에 또 누르면 무시
    // file_picker 12 이상: FilePicker.pickFile()로 한 개를 고르고, 내용은 readAsBytes()로 읽는다
    PlatformFile? file;
    Uint8List? bytes;
    try {
      file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: const ['pdf'],
      );
      // 큰 파일은 읽기 전에 크기부터 막는다 (50MB처럼 큰 파일은 읽다가 실패해서 크기 안내가 안 나왔음)
      // file_picker 12부터 size가 없어짐 → lengthSync()(고를 때 받은 크기), 없으면 length()(파일에서 확인)
      final size = file == null ? null : (file.lengthSync() ?? await file.length());
      if (size != null && size > GeminiService.maxPdfBytes) {
        final mb = (size / 1024 / 1024).toStringAsFixed(1);
        _snack('PDF가 너무 커요 ($mb MB). 14MB 이하로 올려 주세요.');
        return;
      }
      if (file != null) bytes = await file.readAsBytes(); // 파일 내용 (AI 평가에 보냄)
    } catch (_) {
      _snack('파일을 열지 못했어요. 다시 골라 주세요.');
      return;
    }
    if (file == null || bytes == null) return; // 고르지 않고 닫음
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

    // Firebase Storage에 올리는 동안 진행 막대 창을 띄운다 (닫을 수 없음)
    final first = TeamStore.submissionsOf(_taskId).isEmpty;
    final fileName = file.name;
    final progress = ValueNotifier<double>(0);
    _uploading = true;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PopScope(
        canPop: false,
        child: _UploadProgressDialog(fileName: fileName, progress: progress),
      ),
    );

    Submission? added;
    Object? uploadError; // 실패했을 때 원인 (안내 문구에 씀)
    try {
      added = await TeamStore.addSubmission(
        _taskId,
        fileName: fileName,
        bytes: bytes,
        onProgress: (p) => progress.value = p,
      );
    } catch (e) {
      debugPrint('과제물 올리기 오류: $e');
      uploadError = e;
    } finally {
      _uploading = false;
      if (mounted) Navigator.of(context, rootNavigator: true).pop(); // 진행 창 닫기
    }
    if (!mounted) return;

    if (added == null) {
      _snack(friendlyError('과제물을 올리지 못했어요.', uploadError ?? '알 수 없음'));
      return;
    }
    setState(() {
      _justUploadedFirst = first;
      _selectedVersion = null; // 최신(방금 올린 것)으로
    });
    if (!first) _snack('${added.fileName}${_objectParticle(added.fileName)} v${added.version}으로 올렸어요');
  }

  /// 댓글 보내기 → Firestore에 저장 (팀원 화면에도 바로 보인다)
  Future<void> _sendComment(int version) async {
    final text = _comment.text.trim();
    if (text.isEmpty) return;
    try {
      await TeamStore.addComment(
        _taskId,
        text: text,
        isChangeRequest: _isChangeRequest,
        submissionVersion: version,
        parentId: _replyTo?.id,
      );
    } catch (e) {
      debugPrint('댓글 저장 오류: $e');
      if (mounted) _snack(friendlyError('댓글을 저장하지 못했어요.', e));
      return; // 실패하면 쓴 글은 지우지 않고 남겨 둔다
    }
    if (!mounted) return;
    _comment.clear();
    setState(() {
      _isChangeRequest = false;
      _replyTo = null;
    });
    FocusScope.of(context).unfocus();
  }

  /// 12-4 과제물 메뉴 (카드의 ··· 버튼)
  /// - PDF 내려받기: 팀원 누구나
  /// - 이 버전 삭제: 내가 올린 과제물일 때만 보인다
  Future<void> _showSubmissionMenu(Submission submission) async {
    final mine = submission.uploadedBy == TeamStore.myUid;
    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.sheet)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.screenH, 20, AppSpacing.screenH, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '${submission.fileName} · v${submission.version}',
                style: AppTextStyles.caption13Medium.copyWith(color: AppColors.textTertiary),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 8),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.download_outlined, color: AppColors.primary),
                title: Text('PDF 내려받기', style: AppTextStyles.body15),
                onTap: () => Navigator.of(sheetContext).pop('download'),
              ),
              if (mine) ...[
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.delete_outline, color: AppColors.alert),
                  title: Text(
                    '이 버전 삭제',
                    style: AppTextStyles.body15.copyWith(color: AppColors.alert),
                  ),
                  onTap: () => Navigator.of(sheetContext).pop('delete'),
                ),
                const SizedBox(height: 4),
                Text(
                  '올린 사람만 지울 수 있어요. 피드백 댓글은 남아요.',
                  style: AppTextStyles.caption12.copyWith(color: AppColors.textTertiary),
                ),
              ],
            ],
          ),
        ),
      ),
    );
    if (!mounted) return;
    if (action == 'download') await _downloadPdf(submission);
    if (action == 'delete') await _confirmDelete(submission);
  }

  /// PDF 내려받기: 이 기기에 없으면 Storage에서 받아 → 안드로이드 "저장 위치 고르기" 창으로 저장
  Future<void> _downloadPdf(Submission submission) async {
    if (_downloading) return; // 내려받는 중에 또 누르면 무시
    _downloading = true;
    // Storage에서 받는 동안 1~2초 걸릴 수 있어서 안내를 먼저 띄운다
    _snack('PDF를 내려받는 중이에요…');
    try {
      final bytes = await TeamStore.loadSubmissionFile(submission);
      if (!mounted) return;
      // 다 받았으면 "내려받는 중" 안내를 닫는다 (저장 창 뒤에 남지 않게)
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      if (bytes == null) {
        _snack('저장된 파일을 찾지 못했어요.');
        return;
      }
      final saved = await FilePicker.saveFile(
        dialogTitle: '과제물 저장',
        fileName: submission.fileName,
        bytes: bytes,
      );
      if (saved != null && mounted) {
        _snack('${submission.fileName}${_objectParticle(submission.fileName)} 저장했어요');
      }
    } catch (e) {
      debugPrint('과제물 내려받기 오류: $e');
      if (mounted) _snack(friendlyError('PDF를 내려받지 못했어요.', e));
    } finally {
      _downloading = false;
    }
  }

  /// 12-5 삭제 확인 → 삭제 (그 버전의 AI 평가·PDF가 같이 지워지고 댓글은 남는다)
  Future<void> _confirmDelete(Submission submission) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.white,
        title: Text('v${submission.version} 과제물을 삭제할까요?', style: AppTextStyles.title18),
        content: Text(
          '${submission.fileName}와 이 버전의 AI 평가 결과가 함께 지워져요. '
          '피드백 댓글은 그대로 남아요. 지운 파일은 되돌릴 수 없어요.',
          style: AppTextStyles.body14.copyWith(color: AppColors.textSecondary),
        ),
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
    if (ok != true || !mounted) return;

    try {
      await TeamStore.deleteSubmission(_taskId, submission);
    } catch (e) {
      debugPrint('과제물 삭제 오류: $e');
      if (mounted) _snack(friendlyError('과제물을 삭제하지 못했어요.', e));
      return;
    }
    if (!mounted) return;
    setState(() {
      _selectedVersion = null; // 남은 것 중 최신 버전으로
      _justUploadedFirst = false;
    });
    _snack('v${submission.version} 과제물을 삭제했어요');
  }

  /// 12-7 댓글 삭제 확인 → 삭제 (내 댓글만 "삭제"가 보인다)
  Future<void> _confirmDeleteComment(FeedbackComment comment) async {
    final hasReplies = TeamStore.commentsOf(_taskId).any((c) => c.parentId == comment.id);
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.white,
        title: Text('댓글을 삭제할까요?', style: AppTextStyles.title18),
        content: Text(
          hasReplies
              ? '삭제한 댓글은 되돌릴 수 없어요. 이 댓글에 달린 답글은 "삭제된 댓글" 아래에 그대로 남아요.'
              : '삭제한 댓글은 되돌릴 수 없어요.',
          style: AppTextStyles.body14.copyWith(color: AppColors.textSecondary),
        ),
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
    if (ok != true || !mounted) return;

    try {
      await TeamStore.deleteComment(_taskId, comment.id);
    } catch (e) {
      debugPrint('댓글 삭제 오류: $e');
      if (mounted) _snack(friendlyError('댓글을 삭제하지 못했어요.', e));
      return;
    }
    if (!mounted) return;
    // 지운 댓글에 답글을 쓰던 중이었으면 답글 모드를 끈다
    if (_replyTo?.id == comment.id) setState(() => _replyTo = null);
    _snack('댓글을 삭제했어요');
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
    final threads = _commentThreads(comments, topLevel);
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
          onMore: () => _showSubmissionMenu(selected),
          // 미리보기·파일 줄을 눌러도 12-4 메뉴 (PDF 내려받기). 앱 안 PDF 보기는 나중에
          onOpenFile: () => _showSubmissionMenu(selected),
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
        if (threads.isEmpty)
          const _EmptyFeedback()
        else
          AppCard(
            shadow: false,
            child: Column(
              children: [
                for (var i = 0; i < threads.length; i++) ...[
                  if (i > 0)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 14),
                      child: Divider(height: 1, color: AppColors.border),
                    ),
                  _CommentItem(
                    comment: threads[i].comment,
                    deleted: threads[i].deleted,
                    replies: threads[i].replies,
                    latestVersion: latest.version,
                    uploaderId: selected.uploadedBy,
                    onReply: () => _startReply(threads[i].comment),
                    onToggleResolved: () => TeamStore.toggleResolved(_taskId, threads[i].comment.id).catchError((Object e) {
                      debugPrint('해결 표시 저장 오류: $e');
                      if (mounted) _snack(friendlyError('해결 표시를 저장하지 못했어요.', e));
                    }),
                    onDelete: _confirmDeleteComment,
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

/// 댓글 묶음 하나 = 원래 댓글 + 답글들 (12-2 피드백 목록의 한 칸)
/// deleted가 true면 원래 댓글은 지워졌고 답글만 남은 것 → "삭제된 댓글이에요"로 보인다.
class _CommentThread {
  const _CommentThread(this.comment, this.replies, {this.deleted = false, this.at});

  final FeedbackComment comment;
  final List<FeedbackComment> replies;
  final bool deleted;

  /// 목록 순서용 시각 (원래 댓글 시각, 지워졌으면 첫 답글 시각)
  final DateTime? at;
}

/// 피드백 목록 만들기 (최신순)
/// - 원래 댓글마다 답글을 붙인다 (답글은 오래된 것부터)
/// - 원래 댓글이 지워진 답글은 원래 댓글 id별로 모아 "삭제된 댓글" 묶음으로 만든다
List<_CommentThread> _commentThreads(
  List<FeedbackComment> comments,
  List<FeedbackComment> topLevel,
) {
  final justNow = DateTime.now();
  final topIds = {for (final c in topLevel) c.id};
  List<FeedbackComment> repliesOf(String id) =>
      comments.where((c) => c.parentId == id).toList().reversed.toList();

  final threads = <_CommentThread>[
    for (final c in topLevel) _CommentThread(c, repliesOf(c.id), at: c.createdAt ?? justNow),
  ];
  final orphanParents = <String>{
    for (final c in comments)
      if (c.parentId != null && !topIds.contains(c.parentId)) c.parentId!,
  };
  for (final parentId in orphanParents) {
    final replies = repliesOf(parentId);
    threads.add(_CommentThread(
      FeedbackComment(id: parentId, authorId: '', text: ''),
      replies,
      deleted: true,
      at: replies.first.createdAt ?? justNow,
    ));
  }
  threads.sort((a, b) => (b.at ?? justNow).compareTo(a.at ?? justNow));
  return threads;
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
                // 실제 제한(GeminiService.maxPdfBytes = 14MB)에서 바로 계산해서 문구와 제한이 어긋나지 않게
                Text('PDF 최대 ${GeminiService.maxPdfBytes ~/ (1024 * 1024)}MB',
                    style: AppTextStyles.caption12.copyWith(color: AppColors.textTertiary)),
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
    required this.onMore,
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

  /// ··· 버튼 → 12-4 메뉴 (내려받기 · 삭제)
  final VoidCallback onMore;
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
                const SizedBox(width: 4),
                // ··· 메뉴 (12-3)
                IconButton(
                  onPressed: onMore,
                  icon: const Icon(Icons.more_horiz, color: AppColors.textSecondary),
                  tooltip: '과제물 메뉴',
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
          ),
          // 미리보기 그림 (누르면 12-4 메뉴 → PDF 내려받기)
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
                          'PDF · ${submission.sizeLabel}$pages · 누르면 내려받기',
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
                    // 누르면 바로 평가가 시작된다 (14 AI 평가 중)
                    onPressed: () => _startAiEvaluation(context, taskId, submission.version),
                  ),
                  const SizedBox(height: 10),
                  // 평가는 앱 안에서 하므로 앱을 닫으면 멈춘다 → 빨간 글씨로 안내 (12-2 "수정 요청"과 같은 색)
                  Text(
                    '평가가 끝날 때까지 앱을 열어 두세요. 앱을 닫으면 평가가 멈춰요.',
                    textAlign: TextAlign.center,
                    style: AppTextStyles.caption12.copyWith(color: AppColors.alert),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// "AI 평가 받기": 바로 14 AI 평가 중으로
/// 과제 유형(형식)은 따로 고르지 않는다. 업무의 "설명 · 요구사항"에 적힌 내용을 AI가 읽고 파악한다.
void _startAiEvaluation(BuildContext context, String taskId, int version) {
  context.push(Routes.evaluate(taskId, version: version));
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
    required this.onDelete,
    this.deleted = false,
  });

  final FeedbackComment comment;
  final List<FeedbackComment> replies;

  /// 원래 댓글이 지워지고 답글만 남은 묶음이면 true ("삭제된 댓글이에요")
  final bool deleted;

  /// 내 댓글·답글의 "삭제"를 눌렀을 때 (12-7 확인 창)
  final void Function(FeedbackComment comment) onDelete;
  final int latestVersion;

  /// 과제물 올린 사람 (답글에 "작성자" 배지)
  final String uploaderId;
  final VoidCallback onReply;
  final VoidCallback onToggleResolved;

  /// 내가 쓴 댓글이면 "삭제" 글자를 보여 준다
  Widget _deleteLink(FeedbackComment c) => InkWell(
        onTap: () => onDelete(c),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
          child: Text('삭제', style: AppTextStyles.caption12.copyWith(color: AppColors.alert)),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final resolved = comment.isChangeRequest && comment.resolved;
    final myUid = TeamStore.myUid;
    final oldVersion = comment.submissionVersion != null && comment.submissionVersion != latestVersion;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 지워진 댓글 자리는 이름 대신 '-'
            AppAvatar(deleted ? '-' : _initial(TeamStore.memberName(comment.authorId))),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (deleted)
                    // 원래 댓글이 지워진 자리
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        '삭제된 댓글이에요',
                        style: AppTextStyles.body14.copyWith(color: AppColors.textTertiary),
                      ),
                    )
                  else ...[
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
                      if (comment.authorId == myUid) ...[
                        const SizedBox(width: 8),
                        _deleteLink(comment),
                      ],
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
                  ],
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
                          // 내가 쓴 답글이면 "삭제"
                          if (reply.authorId == myUid) _deleteLink(reply),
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

/// 과제물 올리는 중 진행 창 (12 "과제물 올리기" · "새 버전 올리기"를 누른 뒤)
/// 파일 이름 + 진행 막대 + 몇 % 올라갔는지 보여 준다.
class _UploadProgressDialog extends StatelessWidget {
  const _UploadProgressDialog({required this.fileName, required this.progress});

  final String fileName;

  /// 올라간 정도 (0.0 ~ 1.0)
  final ValueNotifier<double> progress;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('과제물 올리는 중', style: AppTextStyles.title18),
      content: ValueListenableBuilder<double>(
        valueListenable: progress,
        builder: (context, value, _) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              fileName,
              style: AppTextStyles.body14,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: AppSpacing.gap),
            LinearProgressIndicator(
              value: value,
              color: AppColors.primary,
              backgroundColor: AppColors.border,
            ),
            const SizedBox(height: 8),
            Text(
              '${(value * 100).round()}%',
              style: AppTextStyles.caption12.copyWith(color: AppColors.textTertiary),
            ),
          ],
        ),
      ),
    );
  }
}
