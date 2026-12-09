import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';

import '../models/submission.dart';
import 'evaluation_service.dart';

/// 과제물 저장: PDF는 Storage, 파일 정보는 Firestore (submissions/v{버전}).
/// 삭제는 올린 사람만, 업무를 지울 때 정리는 서버가 한다.
class SubmissionService {
  SubmissionService._();

  static final FirebaseFirestore _db = FirebaseFirestore.instance;
  static final FirebaseStorage _storage = FirebaseStorage.instance;
  static final FirebaseAuth _auth = FirebaseAuth.instance;

  /// 내려받을 수 있는 최대 크기 (15MB)
  static const int _maxDownloadBytes = 15 * 1024 * 1024;

  /// 그 업무의 과제물 정보 모음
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

  /// Storage 안 PDF 위치 (예: teams/abc/tasks/task-1/v2.pdf)
  static String storagePathOf(String teamId, String taskId, int version) =>
      'teams/$teamId/tasks/$taskId/v$version.pdf';

  /// 과제물 버전 목록 실시간 구독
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

  /// 과제물 올리기: Storage에 PDF → Firestore에 정보 (정보 저장이 실패하면 PDF도 지움)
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

    // 1) Storage에 PDF 올리기 (uploadedBy = 올린 사람)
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

  /// PDF 내려받기 (Storage에 없으면 null)
  static Future<Uint8List?> download(String storagePath) async {
    if (storagePath.isEmpty) return null;
    try {
      return await _storage.ref(storagePath).getData(_maxDownloadBytes);
    } on FirebaseException catch (e) {
      if (e.code == 'object-not-found') return null;
      rethrow;
    }
  }

  /// 과제물 한 버전 삭제 (올린 사람만). 평가 → PDF → 파일 정보 순서로 지우고 댓글은 남긴다.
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
