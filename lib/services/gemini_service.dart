import 'package:firebase_ai/firebase_ai.dart';

class GeminiService {
  // 모델 이름은 Firebase AI Logic 문서의 '지원 모델' 목록에서 최신 이름으로 확인
  final GenerativeModel _model = FirebaseAI.googleAI().generativeModel(
    model: 'gemini-3.8-flash',
  );

  Future<String> ask(String prompt) async {
    final response = await _model.generateContent([Content.text(prompt)]);
    return response.text ?? '응답 없음';
  }
}