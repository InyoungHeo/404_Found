import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/task.dart';

/// 팀 업무 (teams/{teamId}/tasks)
class TaskService {
  TaskService._();

  static final FirebaseFirestore _db = FirebaseFirestore.instance;
  static final FirebaseAuth _auth = FirebaseAuth.instance;

  /// 그 팀의 업무 모음 (teams/{teamId}/tasks)
  static CollectionReference<Map<String, dynamic>> _tasks(String teamId) {
    return _db.collection('teams').doc(teamId).collection('tasks');
  }

  /// 업무 추가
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

  /// 업무 수정 (만든 사람·시각은 그대로)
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
      'assignmentType': task.assignmentType,
    });
  }

  /// 업무 삭제. 하위 데이터와 PDF는 서버(cleanupDeletedTask)가 정리한다.
  static Future<void> deleteTask({
    required String teamId,
    required String taskId,
  }) async {
    await _tasks(teamId).doc(taskId).delete();
  }

  /// 업무 실시간 구독 (마감 순)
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
