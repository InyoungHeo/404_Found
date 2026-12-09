import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/submission.dart';

/// 과제물 피드백 댓글 (tasks/{taskId}/comments)
class CommentService {
  CommentService._();

  static final FirebaseFirestore _db = FirebaseFirestore.instance;
  static final FirebaseAuth _auth = FirebaseAuth.instance;

  /// 그 업무의 댓글 모음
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

  /// 댓글 실시간 구독 (오래된 순)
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

  /// 댓글 쓰기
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

  /// 댓글 삭제 (쓴 사람만, 남의 답글은 남김)
  static Future<void> deleteComment({
    required String teamId,
    required String taskId,
    required String commentId,
  }) async {
    await _comments(teamId, taskId).doc(commentId).delete();
  }
}
