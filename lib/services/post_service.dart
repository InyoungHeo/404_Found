import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/post.dart';

/// 팀 게시판 Firestore 연결 (08 팀 홈 최근 글, 27 팀 게시판, 27-1 글쓰기, 27-2 글 상세).
///
/// Firestore 구조
/// ```
/// teams/{teamId}/posts/{postId}
///   category(issue·notice), title, body, authorId,
///   taskId(이슈만, 연결된 업무), status(이슈 상태 open·inProgress·resolved), commentCount, createdAt(서버 시각)
///   └─ comments/{commentId}   authorId, text, createdAt
/// ```
/// 화면은 이 서비스를 직접 부르지 않고 TeamStore를 통해 쓴다.
class PostService {
  PostService._();

  static final FirebaseFirestore _db = FirebaseFirestore.instance;
  static final FirebaseAuth _auth = FirebaseAuth.instance;

  /// 그 팀의 게시글 모음 (teams/{teamId}/posts)
  static CollectionReference<Map<String, dynamic>> _posts(String teamId) {
    return _db.collection('teams').doc(teamId).collection('posts');
  }

  /// 그 글의 댓글 모음 (teams/{teamId}/posts/{postId}/comments)
  static CollectionReference<Map<String, dynamic>> _comments(
    String teamId,
    String postId,
  ) {
    return _posts(teamId).doc(postId).collection('comments');
  }

  static String _myUid() {
    final uid = _auth.currentUser?.uid;
    if (uid == null) throw StateError('로그인이 필요해요');
    return uid;
  }

  /// 팀 게시글을 실시간으로 받는다 (최신 글이 위로).
  /// 방금 쓴 글은 서버 시각이 아직 없어서(null) 맨 위로 보낸다.
  static Stream<List<Post>> watchPosts(String teamId) {
    return _posts(teamId).snapshots().map((snapshot) {
      final list = snapshot.docs
          .map((doc) => Post.fromMap(doc.id, doc.data()))
          .toList();
      final justNow = DateTime.now();
      list.sort(
        (a, b) => (b.createdAt ?? justNow).compareTo(a.createdAt ?? justNow),
      );
      return list;
    });
  }

  /// 글쓰기 (27-1 "올리기") — 쓴 사람은 로그인한 나, 시각은 서버 시각
  static Future<void> addPost({
    required String teamId,
    required PostCategory category,
    required String title,
    required String body,
    String? taskId,
  }) async {
    final uid = _myUid();
    await _posts(teamId).add({
      'category': category.name,
      'title': title,
      'body': body,
      'authorId': uid,
      // 이슈만 업무를 연결한다
      'taskId': category == PostCategory.issue ? taskId : null,
      'status': IssueStatus.open.name,
      'commentCount': 0,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  /// 이슈 상태 바꾸기 (27-2 "해결 중으로" 등) — 팀원 누구나
  static Future<void> setStatus({
    required String teamId,
    required String postId,
    required IssueStatus status,
  }) async {
    await _posts(teamId).doc(postId).update({'status': status.name});
  }

  /// 글 삭제 (27-2 ··· → 삭제) — 쓴 사람만.
  /// 댓글을 먼저 지운다 (Firestore는 하위 문서를 자동으로 안 지움).
  /// 보안 규칙이 "글쓴이는 자기 글의 댓글을 지울 수 있음"으로 되어 있어야 한다.
  static Future<void> deletePost({
    required String teamId,
    required String postId,
  }) async {
    final snapshot = await _comments(teamId, postId).get();
    final batch = _db.batch();
    for (final doc in snapshot.docs) {
      batch.delete(doc.reference);
    }
    batch.delete(_posts(teamId).doc(postId));
    await batch.commit();
  }

  /// 그 글의 댓글을 실시간으로 받는다 (오래된 순서, 방금 쓴 댓글은 맨 아래)
  static Stream<List<PostComment>> watchComments(String teamId, String postId) {
    return _comments(teamId, postId).snapshots().map((snapshot) {
      final list = snapshot.docs
          .map((doc) => PostComment.fromMap(doc.id, doc.data()))
          .toList();
      final justNow = DateTime.now();
      list.sort(
        (a, b) => (a.createdAt ?? justNow).compareTo(b.createdAt ?? justNow),
      );
      return list;
    });
  }

  /// 댓글 쓰기 — 댓글 저장 + 글의 댓글 수 +1 을 한 번에 (둘 중 하나만 되는 일이 없게)
  static Future<void> addComment({
    required String teamId,
    required String postId,
    required String text,
  }) async {
    final uid = _myUid();
    final batch = _db.batch();
    batch.set(_comments(teamId, postId).doc(), {
      'authorId': uid,
      'text': text,
      'createdAt': FieldValue.serverTimestamp(),
    });
    batch.update(_posts(teamId).doc(postId), {
      'commentCount': FieldValue.increment(1),
    });
    await batch.commit();
  }

  /// 댓글 삭제 (쓴 사람만) — 댓글 삭제 + 글의 댓글 수 -1 을 한 번에
  static Future<void> deleteComment({
    required String teamId,
    required String postId,
    required String commentId,
  }) async {
    final batch = _db.batch();
    batch.delete(_comments(teamId, postId).doc(commentId));
    batch.update(_posts(teamId).doc(postId), {
      'commentCount': FieldValue.increment(-1),
    });
    await batch.commit();
  }
}
