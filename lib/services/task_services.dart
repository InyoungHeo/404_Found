import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/task.dart';

/// 팀 업무 데이터를 Firestore에서 관리하는 서비스
class TaskService {
  TaskService._();

  static final FirebaseFirestore _db = FirebaseFirestore.instance;
  static final FirebaseAuth _auth = FirebaseAuth.instance;

  /// 팀의 업무 컬렉션
  static CollectionReference<Map<String, dynamic>> _tasks(String teamId) {
    return _db.collection('teams').doc(teamId).collection('tasks');
  }

  /// 업무 등록
  static Future<void> createTask({
    required String teamId,
    required Task task,
  }) async {
    final uid = _auth.currentUser?.uid;

    if (uid == null) {
      throw StateError('로그인이 필요합니다.');
    }

    await _tasks(teamId).doc(task.id).set({
      ...task.toMap(),
      'createdBy': uid,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  /// 업무 수정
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
    });
  }

  /// 업무 삭제
  static Future<void> deleteTask({
    required String teamId,
    required String taskId,
  }) async {
    await _tasks(teamId).doc(taskId).delete();
  }

  /// 팀 업무 목록 실시간 조회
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
