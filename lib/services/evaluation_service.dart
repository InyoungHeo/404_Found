import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/evaluation.dart';

/// AI 평가 결과 (tasks/{taskId}/evaluations)
class EvaluationService {
  EvaluationService._();

  static final FirebaseFirestore _db = FirebaseFirestore.instance;
  static final FirebaseAuth _auth = FirebaseAuth.instance;

  /// 그 업무의 평가 결과 모음
  static CollectionReference<Map<String, dynamic>> _evaluations(
    String teamId,
    String taskId,
  ) {
    return _db
        .collection('teams')
        .doc(teamId)
        .collection('tasks')
        .doc(taskId)
        .collection('evaluations');
  }

  /// 평가 결과 실시간 구독
  static Stream<List<AiEvaluation>> watchEvaluations(
    String teamId,
    String taskId,
  ) {
    return _evaluations(teamId, taskId).snapshots().map(
      (snapshot) => snapshot.docs
          .map((doc) => AiEvaluation.fromMap(doc.id, doc.data()))
          .toList(),
    );
  }

  /// 평가 결과 저장
  static Future<void> addEvaluation({
    required String teamId,
    required String taskId,
    required AiEvaluation evaluation,
  }) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) throw StateError('로그인이 필요해요');

    await _evaluations(teamId, taskId).add({
      ...evaluation.toMap(),
      'createdBy': uid,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  /// 과제물 버전을 지울 때 그 버전의 평가도 지운다
  static Future<void> deleteForVersion({
    required String teamId,
    required String taskId,
    required int submissionVersion,
  }) async {
    final snapshot = await _evaluations(
      teamId,
      taskId,
    ).where('submissionVersion', isEqualTo: submissionVersion).get();
    if (snapshot.docs.isEmpty) return;
    final batch = _db.batch();
    for (final doc in snapshot.docs) {
      batch.delete(doc.reference);
    }
    await batch.commit();
  }
}
