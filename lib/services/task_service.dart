import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/task.dart';
import 'comment_service.dart';

/// 팀 업무 Firestore 연결 (09 업무 목록, 10 새 업무·수정, 11 업무 상세).
///
/// Firestore 구조
/// ```
/// teams/{teamId}/tasks/{taskId}   업무 하나 (title, description, assigneeId, dueAt, status, completedAt, reminders, createdBy, createdAt, difficulty, requiredRoles)
/// ```
/// 화면은 이 서비스를 직접 부르지 않고 TeamStore(addTask·updateTask·deleteTask·toggleDone)를 통해 쓴다.
class TaskService {
  TaskService._();

  static final FirebaseFirestore _db = FirebaseFirestore.instance;
  static final FirebaseAuth _auth = FirebaseAuth.instance;

  /// 그 팀의 업무 모음 (teams/{teamId}/tasks)
  static CollectionReference<Map<String, dynamic>> _tasks(String teamId) {
    return _db.collection('teams').doc(teamId).collection('tasks');
  }

  /// 업무 추가 (10 "저장") — 문서 id는 앱에서 만든 업무 id를 그대로 쓴다.
  /// 만든 사람은 로그인한 나, 만든 시각은 서버 시각으로 적는다.
  static Future<void> createTask({
    required String teamId,
    required Task task,
  }) async {
    final uid = _auth.currentUser?.uid;

    if (uid == null) {
      throw StateError('로그인이 필요해요');
    }

    await _tasks(teamId).doc(task.id).set({
      ...task.toMap(),
      'createdBy': uid,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  /// 업무 수정 (10 수정, 11 담당자 변경, 09 완료 체크)
  /// 만든 사람·만든 시각은 그대로 두고 바뀔 수 있는 칸만 덮어쓴다.
  static Future<void> updateTask({
    required String teamId,
    required Task task,
  }) async {
    await _tasks(teamId).doc(task.id).update({
      'title': task.title,
      'description': task.description,
      'assigneeId': task.assigneeId,
      'dueAt': task.dueAt,
      'status': task.status.name,
      'completedAt': task.completedAt,
      'reminders': task.reminders.map((r) => r.name).toList(),
      'difficulty': task.difficulty,
      'requiredRoles': task.requiredRoles,
    });
  }

  /// 업무 삭제 (11 ··· 메뉴)
  /// 댓글(comments)은 같이 지운다. TODO(과제물·AI 평가 연결 후): submissions·evaluations도 같이 지우기
  static Future<void> deleteTask({
    required String teamId,
    required String taskId,
  }) async {
    // 업무 아래 댓글을 먼저 지운다 (Firestore는 하위 문서를 자동으로 안 지움)
    await CommentService.deleteAllComments(teamId: teamId, taskId: taskId);
    await _tasks(teamId).doc(taskId).delete();
  }

  /// 그 팀의 업무 목록을 실시간으로 받는다 (마감이 가까운 순서).
  /// 누가 업무를 추가·수정·삭제·완료하면 바로 새 목록이 다시 들어온다.
  static Stream<List<Task>> watchTasks(String teamId) {
    return _tasks(teamId).snapshots().map((snapshot) {
      final tasks = snapshot.docs
          .map((doc) => Task.fromMap(doc.id, doc.data()))
          .toList();

      tasks.sort((a, b) => a.dueAt.compareTo(b.dueAt));

      return tasks;
    });
  }
}
