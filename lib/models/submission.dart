import 'model_utils.dart';

/// 과제물 파일 한 버전 (Firestore: teams/{teamId}/tasks/{taskId}/submissions/{id})
///
/// PDF 원본은 Firebase Storage에 저장하고, 여기에는 파일 정보만 둔다.
/// 과제물 화면(12)에서 쓴다. 다시 올리면 version이 1씩 늘어난다(v1, v2, v3…).
class Submission {
  const Submission({
    required this.id,
    required this.version,
    required this.fileName,
    required this.storagePath,
    required this.uploadedBy,
    this.sizeBytes = 0,
    this.pageCount,
    this.uploadedAt,
  });

  final String id;

  /// 버전 번호 (1부터)
  final int version;

  /// 파일 이름 (예: 보고서_v2.pdf)
  final String fileName;

  /// Storage 안 저장 위치
  final String storagePath;

  /// 올린 사람 uid
  final String uploadedBy;

  final int sizeBytes;
  final int? pageCount;
  final DateTime? uploadedAt;

  /// 화면에 보여 줄 크기 (예: 2.3MB)
  String get sizeLabel => '${(sizeBytes / (1024 * 1024)).toStringAsFixed(1)}MB';

  factory Submission.fromMap(String id, Map<String, dynamic> map) {
    return Submission(
      id: id,
      version: readInt(map['version'], 1),
      fileName: map['fileName'] as String? ?? '',
      storagePath: map['storagePath'] as String? ?? '',
      uploadedBy: map['uploadedBy'] as String? ?? '',
      sizeBytes: readInt(map['sizeBytes']),
      pageCount: map['pageCount'] is num ? readInt(map['pageCount']) : null,
      uploadedAt: readDate(map['uploadedAt']),
    );
  }

  Map<String, dynamic> toMap() => {
        'version': version,
        'fileName': fileName,
        'storagePath': storagePath,
        'uploadedBy': uploadedBy,
        'sizeBytes': sizeBytes,
        'pageCount': pageCount,
        'uploadedAt': uploadedAt,
      };
}

/// 과제물 피드백 댓글 (Firestore: teams/{teamId}/tasks/{taskId}/comments/{id})
///
/// 과제물 화면(12-2)에서 댓글처럼 보인다. 수정 요청은 해결/미해결 표시가 있다.
class FeedbackComment {
  const FeedbackComment({
    required this.id,
    required this.authorId,
    required this.text,
    this.submissionVersion,
    this.isChangeRequest = false,
    this.resolved = false,
    this.parentId,
    this.createdAt,
  });

  final String id;
  final String authorId;
  final String text;

  /// 어느 버전에 단 댓글인지 (v1, v2 …)
  final int? submissionVersion;

  /// 수정 요청이면 true (그냥 의견이면 false)
  final bool isChangeRequest;

  /// 수정 요청이 해결됐는지
  final bool resolved;

  /// 답글이면 원래 댓글 id
  final String? parentId;

  final DateTime? createdAt;

  factory FeedbackComment.fromMap(String id, Map<String, dynamic> map) {
    return FeedbackComment(
      id: id,
      authorId: map['authorId'] as String? ?? '',
      text: map['text'] as String? ?? '',
      submissionVersion:
          map['submissionVersion'] is num ? readInt(map['submissionVersion']) : null,
      isChangeRequest: map['isChangeRequest'] as bool? ?? false,
      resolved: map['resolved'] as bool? ?? false,
      parentId: map['parentId'] as String?,
      createdAt: readDate(map['createdAt']),
    );
  }

  Map<String, dynamic> toMap() => {
        'authorId': authorId,
        'text': text,
        'submissionVersion': submissionVersion,
        'isChangeRequest': isChangeRequest,
        'resolved': resolved,
        'parentId': parentId,
        'createdAt': createdAt,
      };
}
