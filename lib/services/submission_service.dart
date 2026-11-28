import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';

import '../models/submission.dart';
import 'evaluation_service.dart';

/// 과제물(PDF) 저장 연결 (12 과제물 화면, 14 AI 평가 중).
///
/// 저장하는 곳이 두 군데다.
/// ```
/// Firebase Storage   teams/{teamId}/tasks/{taskId}/v{버전}.pdf      ← PDF 파일 자체
/// Firestore          teams/{teamId}/tasks/{taskId}/submissions/v{버전}
///                      version, fileName, storagePath, uploadedBy, sizeBytes, pageCount, uploadedAt
/// ```
/// - 파일은 크니까 Storage에, 파일 정보(이름·크기·누가 올렸는지)는 Firestore에 둔다.
/// - Firestore 문서 id를 'v1', 'v2'처럼 버전으로 정해서, 두 사람이 같은 버전을 동시에 올리면
///   나중 사람이 실패한다 (보안 규칙이 "이미 있는 파일 덮어쓰기"를 막는다).
/// - 과제물 한 버전 삭제(12-5)는 올린 사람만 할 수 있다 (PDF에 붙인 uploadedBy 표시로 보안 규칙이 확인).
/// - 업무를 통째로 지울 때의 정리는 서버(Cloud Function cleanupDeletedTask)가 한다.
/// 화면은 이 서비스를 직접 부르지 않고 TeamStore(addSubmission·loadSubmissionFile)를 통해 쓴다.
class SubmissionService {
  SubmissionService._();

  static final FirebaseFirestore _db = FirebaseFirestore.instance;
  static final FirebaseStorage _storage = FirebaseStorage.instance;
  static final FirebaseAuth _auth = FirebaseAuth.instance;

  /// 내려받을 수 있는 가장 큰 파일 크기 (올릴 때 14MB까지라 여유 있게 15MB)
  static const int _maxDownloadBytes = 15 * 1024 * 1024;

  /// 그 업무의 과제물 정보 모음 (teams/{teamId}/tasks/{taskId}/submissions)
  static CollectionReference<Map<String, dynamic>> _submissions(
    String teamId,
    String taskId,
  ) {
    return _db
        .collection('teams')
        .doc(teamId)
        .collection('tasks')
        .doc(taskId)
        .collection('submissions');
  }

  /// Storage 안 PDF 저장 위치 (예: teams/abc/tasks/task-1/v2.pdf)
  static String storagePathOf(String teamId, String taskId, int version) =>
      'teams/$teamId/tasks/$taskId/v$version.pdf';

  /// 그 업무의 과제물 버전 목록을 실시간으로 받는다 (v1, v2 … 순서).
  /// 팀원이 새 버전을 올리면 바로 새 목록이 다시 들어온다.
  static Stream<List<Submission>> watchSubmissions(
    String teamId,
    String taskId,
  ) {
    return _submissions(teamId, taskId).snapshots().map((snapshot) {
      final list = snapshot.docs
          .map((doc) => Submission.fromMap(doc.id, doc.data()))
          .toList();
      list.sort((a, b) => a.version.compareTo(b.version));
      return list;
    });
  }

  /// 과제물 올리기 (12 "과제물 올리기", 12-2 "새 버전 올리기")
  ///
  /// 1) PDF를 Storage에 올린다 (올라가는 정도를 onProgress로 0.0~1.0 알려 준다)
  /// 2) 다 올라가면 파일 정보를 Firestore에 저장한다
  /// 2)가 실패하면 1)에서 올린 파일을 지워서, 정보 없는 파일이 남지 않게 한다.
  static Future<Submission> upload({
    required String teamId,
    required String taskId,
    required int version,
    required String fileName,
    required Uint8List bytes,
    void Function(double progress)? onProgress,
  }) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) throw StateError('로그인이 필요해요');

    final path = storagePathOf(teamId, taskId, version);
    final ref = _storage.ref(path);

    // 1) Storage에 PDF 올리기
    // uploadedBy: 올린 사람 표시 → 보안 규칙이 "올린 사람만 삭제"를 확인할 때 쓴다
    final uploadTask = ref.putData(
      bytes,
      SettableMetadata(
        contentType: 'application/pdf',
        customMetadata: {'uploadedBy': uid},
      ),
    );
    final progressSub = uploadTask.snapshotEvents.listen((snap) {
      if (snap.totalBytes > 0) {
        onProgress?.call(snap.bytesTransferred / snap.totalBytes);
      }
    }, onError: (_) {}); // 오류는 아래 await에서 처리한다
    try {
      await uploadTask;
    } finally {
      await progressSub.cancel();
    }

    // 2) Firestore에 파일 정보 저장 (문서 id = v1, v2 …)
    final submission = Submission(
      id: 'v$version',
      version: version,
      fileName: fileName,
      storagePath: path,
      uploadedBy: uid,
      sizeBytes: bytes.length,
    );
    try {
      await _submissions(teamId, taskId).doc(submission.id).set({
        ...submission.toMap(),
        'uploadedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      // 정보 저장이 실패하면 올린 파일도 지운다 (지우기도 실패하면 그냥 둔다)
      await ref.delete().catchError((_) {});
      rethrow;
    }
    return submission;
  }

  /// PDF 내려받기 (14 AI 평가 중 — 앱을 다시 켰거나 다른 팀원이 올린 파일일 때)
  ///
  /// 파일이 Storage에 없으면(예시 데이터 과제물 등) null을 돌려준다.
  /// 인터넷 문제 같은 다른 오류는 그대로 던진다.
  static Future<Uint8List?> download(String storagePath) async {
    if (storagePath.isEmpty) return null;
    try {
      return await _storage.ref(storagePath).getData(_maxDownloadBytes);
    } on FirebaseException catch (e) {
      if (e.code == 'object-not-found') return null;
      rethrow;
    }
  }

  /// 과제물 한 버전 삭제 (12-5 "삭제") — 올린 사람만 (화면에서 막고, 보안 규칙도 막는다)
  ///
  /// 지우는 순서: 그 버전의 AI 평가 → Storage PDF → Firestore 파일 정보
  /// (평가를 먼저 지우는 이유: 보안 규칙이 "그 버전을 올린 사람인지"를 파일 정보로 확인하기 때문)
  /// 피드백 댓글은 남겨 둔다.
  static Future<void> deleteVersion({
    required String teamId,
    required String taskId,
    required Submission submission,
  }) async {
    // 1) 그 버전의 AI 평가 결과
    await EvaluationService.deleteForVersion(
      teamId: teamId,
      taskId: taskId,
      submissionVersion: submission.version,
    );

    // 2) Storage PDF (이미 없는 파일이면 넘어간다)
    if (submission.storagePath.isNotEmpty) {
      try {
        await _storage.ref(submission.storagePath).delete();
      } on FirebaseException catch (e) {
        if (e.code != 'object-not-found') rethrow;
      }
    }

    // 3) Firestore 파일 정보
    await _submissions(teamId, taskId).doc(submission.id).delete();
  }
}
