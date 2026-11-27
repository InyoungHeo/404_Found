import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/submission.dart';

/// 과제물 피드백 댓글 Firestore 연결 (12-1 · 12-2 과제물 화면의 댓글).
///
/// Firestore 구조
/// ```
/// teams/{teamId}/tasks/{taskId}/comments/{commentId}
///   authorId, text, submissionVersion(v1·v2…), isChangeRequest(수정 요청),
///   resolved(해결됨), parentId(답글이면 원래 댓글 id), createdAt(서버 시각)
/// ```
/// 화면은 이 서비스를 직접 부르지 않고 TeamStore(addComment·toggleResolved)를 통해 쓴다.
class CommentService {
  CommentService._();

  static final FirebaseFirestore _db = FirebaseFirestore.instance;
  static final FirebaseAuth _auth = FirebaseAuth.instance;

  /// 그 업무의 댓글 모음 (teams/{teamId}/tasks/{taskId}/comments)
  static CollectionReference<Map<String, dynamic>> _comments(
    String teamId,
    String taskId,
  ) {
    return _db
        .collection('teams')
        .doc(teamId)
        .collection('tasks')
        .doc(taskId)
        .collection('comments');
  }

  /// 그 업무의 댓글을 실시간으로 받는다 (오래된 순서).
  /// 팀원이 댓글을 달거나 "해결됨"을 누르면 바로 새 목록이 다시 들어온다.
  static Stream<List<FeedbackComment>> watchComments(
    String teamId,
    String taskId,
  ) {
    return _comments(teamId, taskId).snapshots().map((snapshot) {
      final list = snapshot.docs
          .map((doc) => FeedbackComment.fromMap(doc.id, doc.data()))
          .toList();
      // 방금 쓴 댓글은 서버 시각이 아직 없어서(null) 맨 뒤로 보낸다.
      list.sort((a, b) {
        final at = a.createdAt, bt = b.createdAt;
        if (at == null && bt == null) return 0;
        if (at == null) return 1;
        if (bt == null) return -1;
        return at.compareTo(bt);
      });
      return list;
    });
  }

  /// 댓글 쓰기 (12 댓글 입력칸 "보내기")
  /// 작성자는 로그인한 나, 시각은 서버 시각으로 적는다.
  static Future<void> addComment({
    required String teamId,
    required String taskId,
    required String text,
    required bool isChangeRequest,
    int? submissionVersion,
    String? parentId,
  }) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) throw StateError('로그인이 필요해요');

    await _comments(teamId, taskId).add({
      'authorId': uid,
      'text': text,
      'submissionVersion': submissionVersion,
      // 답글에는 수정 요청 표시를 달지 않는다
      'isChangeRequest': parentId == null && isChangeRequest,
      'resolved': false,
      'parentId': parentId,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  /// 수정 요청 "해결됨" 표시 켜고 끄기
  static Future<void> setResolved({
    required String teamId,
    required String taskId,
    required String commentId,
    required bool resolved,
  }) async {
    await _comments(teamId, taskId).doc(commentId).update({'resolved': resolved});
  }

  /// 업무를 지울 때 그 업무의 댓글도 모두 지운다 (Firestore는 하위 문서를 자동으로 안 지움)
  static Future<void> deleteAllComments({
    required String teamId,
    required String taskId,
  }) async {
    final snapshot = await _comments(teamId, taskId).get();
    if (snapshot.docs.isEmpty) return;
    final batch = _db.batch();
    for (final doc in snapshot.docs) {
      batch.delete(doc.reference);
    }
    await batch.commit();
  }
}
