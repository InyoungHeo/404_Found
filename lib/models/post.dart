import 'model_utils.dart';

/// 게시글 말머리 (27 팀 게시판 필터·글쓰기)
enum PostCategory {
  /// 이슈 — 업무에 생긴 문제. 해결 상태·연결된 업무·유형이 있다
  issue,

  /// 공지
  notice,
}

/// 이슈 해결 상태 (27-2 글 상세에서 팀원 누구나 바꿀 수 있다)
enum IssueStatus {
  /// 미해결
  open,

  /// 해결 중
  inProgress,

  /// 해결 완료
  resolved,
}

/// 팀 게시판 글 하나 (Firestore: teams/{teamId}/posts/{postId})
///
/// 08 팀 홈 "팀 게시판" 최근 글, 27 팀 게시판 목록, 27-2 글 상세에서 쓴다.
/// 말머리는 이슈 · 공지 두 가지. 이슈만 업무 연결(taskId)과 해결 상태(status)가 있고,
/// 공지는 제목·내용·댓글만 있다.
class Post {
  const Post({
    required this.id,
    required this.category,
    required this.title,
    required this.authorId,
    this.body = '',
    this.taskId,
    this.status = IssueStatus.open,
    this.commentCount = 0,
    this.createdAt,
  });

  final String id;
  final PostCategory category;
  final String title;

  /// 내용 (비어 있어도 된다)
  final String body;

  /// 쓴 사람 uid
  final String authorId;

  /// 연결된 업무 id (이슈에서 골랐을 때만, 아니면 null)
  final String? taskId;

  /// 이슈 해결 상태 (이슈가 아니면 의미 없음)
  final IssueStatus status;

  /// 댓글 수 (댓글을 달고 지울 때 같이 바뀐다 — 목록에서 "댓글 2"로 보여 줌)
  final int commentCount;

  /// 쓴 시각 (방금 쓴 글은 서버 시각이 오기 전까지 null)
  final DateTime? createdAt;

  bool get isIssue => category == PostCategory.issue;

  factory Post.fromMap(String id, Map<String, dynamic> map) {
    return Post(
      id: id,
      // 예전 테스트 글의 질문·자유 등 모르는 말머리는 공지로 보여 준다
      category: readEnum(PostCategory.values, map['category'], PostCategory.notice),
      title: map['title'] as String? ?? '',
      body: map['body'] as String? ?? '',
      authorId: map['authorId'] as String? ?? '',
      taskId: map['taskId'] as String?,
      status: readEnum(IssueStatus.values, map['status'], IssueStatus.open),
      commentCount: readInt(map['commentCount']),
      createdAt: readDate(map['createdAt']),
    );
  }

  Map<String, dynamic> toMap() => {
        'category': category.name,
        'title': title,
        'body': body,
        'authorId': authorId,
        'taskId': taskId,
        'status': status.name,
        'commentCount': commentCount,
        'createdAt': createdAt,
      };
}

/// 게시글 댓글 (Firestore: teams/{teamId}/posts/{postId}/comments/{id})
class PostComment {
  const PostComment({
    required this.id,
    required this.authorId,
    required this.text,
    this.createdAt,
  });

  final String id;
  final String authorId;
  final String text;
  final DateTime? createdAt;

  factory PostComment.fromMap(String id, Map<String, dynamic> map) {
    return PostComment(
      id: id,
      authorId: map['authorId'] as String? ?? '',
      text: map['text'] as String? ?? '',
      createdAt: readDate(map['createdAt']),
    );
  }
}
