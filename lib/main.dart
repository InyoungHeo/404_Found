import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'app.dart';
import 'firebase_options.dart';
import 'services/team_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  // 로그인하면 내가 속한 팀 목록을 Firestore에서 실시간으로 받아 온다 (03 팀 목록)
  TeamService.start();

  runApp(const TeamAPlusApp());
}

