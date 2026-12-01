import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/evaluation.dart';

/// AI 평가 결과 Firestore 연결 (14 AI 평가 중 → 15 결과, 16·18·19 지표).
///
/// Firestore 구조
/// ```
/// teams/{teamId}/tasks/{taskId}/evaluations/{evaluationId}
///   submissionVersion, criteriaVersion, items[name·weight·score·evidence·page·note·needsCheck],
///   totalScore(코드가 계산), suggestions(요약 문장),
///   improvements[location·page·problem·fix·summary](15-1 상세보기), createdBy, createdAt(서버 시각)
/// ```
/// 화면은 이 서비스를 직접 부르지 않고 TeamStore(addEvaluation)를 통해 쓴다.
class EvaluationService {
  EvaluationService._();

  static final FirebaseFirestore _db = FirebaseFirestore.instance;
  static final FirebaseAuth _auth = FirebaseAuth.instance;

  /// 그 업무의 평가 결과 모음 (teams/{teamId}/tasks/{taskId}/evaluations)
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

  /// 그 업무의 평가 결과를 실시간으로 받는다.
  /// 팀원이 AI 평가를 받으면 내 화면 점수(15·16·18·19)도 바로 바뀐다.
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

  /// 평가 결과 저장 (14에서 Gemini 평가가 끝났을 때)
  /// 평가한 사람은 로그인한 나, 시각은 서버 시각으로 적는다. 문서 id는 Firestore가 정한다.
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

  /// 과제물 한 버전을 지울 때 그 버전의 평가 결과도 지운다 (12-5)
  /// (업무를 통째로 지울 때는 서버 Cloud Function이 정리한다)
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
