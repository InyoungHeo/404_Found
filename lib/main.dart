import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'app.dart';
import 'firebase_options.dart';
import 'services/notification_service.dart';
import 'services/team_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  // 팀 목록 실시간 연결
  TeamService.start();

  // FCM 알림 서비스 시작
  await NotificationService.start();

  runApp(const TeamAPlusApp());
}
