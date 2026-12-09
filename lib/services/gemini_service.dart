import 'dart:async';
import 'dart:convert';

import 'package:firebase_ai/firebase_ai.dart';
import 'package:flutter/foundation.dart';

import '../models/evaluation.dart';

/// Gemini AI 기능 모음 (Firebase AI Logic 사용, API 키는 코드에 없음)
/// 평가 방식: Figma "6. 평가 기준 개편안" 기준
/// - 기본 평가 항목 7개는 고정 (사용자가 못 바꿈)
/// - 과제 유형(형식)은 새 업무에서 필수로 고른다 → 평가 관점의 기준 (예전 업무는 비어 있어서 설명·제출물에서 파악)
/// - 업무 설명·요구사항(교수님 강조사항 포함)이 추가 평가 기준
/// - 배점은 AI가 과제에 맞게 정하고, 총점은 앱(AiEvaluation.totalScore)이 계산
/// - 결과 화면에는 총점 + 주요 개선 사항만 보여준다
class GeminiService {
  static const _modelName = 'gemini-3.8-flash';

  /// 기본 모델이 바쁠 때 쓰는 예비 모델
  static const _fallbackModelName = 'gemini-3.5-flash-lite';

  /// PDF 최대 크기: 14MB
  /// (Firebase AI Logic 요청 한도 20MB, PDF는 전송할 때 base64로 약 1.33배 커짐)
  static const maxPdfBytes = 14 * 1024 * 1024;

  /// 업무 설명·요구사항 최대 글자 수 (평가 기준 설정 화면의 "123 / 1000")
  static const maxDescriptionLength = 1000;

  /// AI 응답을 기다리는 최대 시간
  static const _timeout = Duration(seconds: 180);

  /// 실패하면 몇 번까지 시도할지 (처음 1번 + 재시도 1번)
  static const _maxAttempts = 3;

  /// 업무 설명에서 나온 추가 항목(교수님 강조사항 등)의 최소 배점
  /// AI가 강조사항을 너무 가볍게 다루지 않도록 코드에서 보정한다.
  static const minRequirementWeight = 15;

  /// 기본 평가 항목 7개 (AI 평가 프롬프트에 고정, 사용자가 못 바꿈)
  /// 평가 기준 설정 화면(2-B, 2-C)에서 이 목록을 그대로 보여주면 된다.
  static const baseCriteria = <({String name, String description})>[
    (name: '과제 요구사항 충족도', description: '목적·주제를 이해하고 필수 내용을 빠짐없이 담았는가'),
    (name: '내용의 정확성 및 전문성', description: '전공·교과목 수준에 맞는 내용인가'),
    (name: '논리성 및 구성', description: '흐름이 논리적이고 주장과 설명이 이어지는가'),
    (name: '분석력 및 문제 해결', description: '정보 나열을 넘어 분석하고 타당한 해결책을 냈는가'),
    (name: '근거 및 자료 활용', description: '근거·데이터가 충분하고 출처를 밝혔는가'),
    (name: '독창성 및 비판적 사고', description: '기존 자료를 베끼는 데 그치지 않았는가'),
    (name: '표현 및 완성도', description: '문장이 명확하고 형식이 일관적인가'),
  ];

  // 모델은 처음 쓸 때 한 번만 만든다 (Firebase 초기화 이후에 만들어짐)
  static final GenerativeModel _chatModel =
      FirebaseAI.googleAI().generativeModel(model: _modelName);

  static final GenerativeModel _fallbackChatModel =
      FirebaseAI.googleAI().generativeModel(model: _fallbackModelName);

  static GenerativeModel _buildEvaluationModel(String modelName) {
    return FirebaseAI.googleAI().generativeModel(
      model: modelName,
      systemInstruction: Content.system(_buildEvaluationRule()),
      generationConfig: GenerationConfig(
        responseMimeType: 'application/json',
        responseSchema: _evaluationSchema,
        temperature: 0.2, // 같은 과제는 최대한 같은 점수가 나오게
        thinkingConfig: ThinkingConfig.withThinkingLevel(ThinkingLevel.low), // 속도 개선
      ),
    );
  }

  /// 처음엔 기본 모델, 서버가 바빠서 다시 시도할 땐 예비 모델
  static final List<GenerativeModel> _evaluationModels = [
    _buildEvaluationModel(_modelName),
    _buildEvaluationModel(_fallbackModelName),
    _buildEvaluationModel(_fallbackModelName), // 예비 모델도 바쁘면 조금 기다렸다 한 번 더
  ];

  /// 위 _evaluationModels와 같은 순서의 모델 이름 (터미널 기록용)
  static const _evaluationModelNames = [_modelName, _fallbackModelName, _fallbackModelName];

  /// 간단한 질문 (테스트용) - 기본 모델이 바쁘면 예비 모델로
  Future<String> ask(String prompt) async {
    try {
      final r = await _chatModel.generateContent([Content.text(prompt)]);
      return r.text ?? '응답 없음';
    } catch (e) {
      if (!_isRetryable(e)) rethrow;
      final r = await _fallbackChatModel.generateContent([Content.text(prompt)]);
      return r.text ?? '응답 없음';
    }
  }

  // ───────────────── AI 도우미 (Function Calling) ─────────────────

  /// AI 도우미가 고를 수 있는 앱 기능 이름 (실제 실행은 앱이 한다)
  static const assistantActions = <String>[
    'find_meeting_slots',
    'recommend_roles',
    'recommend_assignee',
    'summarize_progress',
  ];

  /// Gemini에게 알려주는 앱 기능 목록
  /// Gemini는 사용자 글을 읽고 이 중 하나를 고르기만 하고, 실행은 앱의 기존 로직이 한다.
  static final List<Tool> _assistantTools = [
    Tool.functionDeclarations([
      FunctionDeclaration(
        'find_meeting_slots',
        '팀원 모두의 일정을 피해 다음 주 회의 시간 후보를 찾는다. '
            '회의·모임·미팅 시간을 잡아 달라거나, 다 같이 되는 시간을 물을 때 쓴다.',
        parameters: {'reason': Schema.string(description: '사용자 요청을 한 줄로 요약')},
        optionalParameters: ['reason'],
      ),
      FunctionDeclaration(
        'recommend_roles',
        '이미 나눈 업무를 점검한다. 담당자의 선호 역할과 안 맞고 다른 팀원과 더 잘 맞는 업무, '
            '팀원별 남은 업무량과 업무가 한 사람에게 몰렸는지를 보여준다. '
            '업무 이름 없이 역할 추천·분배, 누가 뭘 맡으면 좋을지, 업무가 몰렸는지 물을 때 쓴다. '
            '특정 업무 이름을 대고 누구에게 맡길지 물으면 recommend_assignee를 쓴다.',
        parameters: {'reason': Schema.string(description: '사용자 요청을 한 줄로 요약')},
        optionalParameters: ['reason'],
      ),
      FunctionDeclaration(
        'recommend_assignee',
        '업무 하나를 누구에게 맡기면 좋을지 담당자를 추천한다. '
            '"새 업무 OO 누구한테 맡기면 좋을까?", "OO는 누가 하면 좋아?"처럼 업무 이름이 나올 때 쓴다. '
            '사용자가 업무 이름을 말하지 않았으면 이름을 지어내서 부르지 않는다.',
        parameters: {
          'title': Schema.string(description: '업무 이름 (사용자가 말한 그대로)'),
          'description': Schema.string(description: '사용자가 말한 업무 설명, 없으면 빈 문자열'),
        },
        optionalParameters: ['description'],
      ),
      FunctionDeclaration(
        'summarize_progress',
        '팀 진행 현황(진행률, 남은 업무, 마감 준수율, AI 평가 점수, 미해결 피드백, 이번 주 마감, 마감 지난 업무)을 요약한다. '
            '진행률, 어디까지 했는지, 진행 상황, 지표를 물을 때 쓴다.',
        parameters: {'reason': Schema.string(description: '사용자 요청을 한 줄로 요약')},
        optionalParameters: ['reason'],
      ),
    ]),
  ];

  static const _assistantRule = '''
너는 대학생 팀 프로젝트 관리 앱 "TeamA+"의 AI 도우미야.
- 회의 시간 찾기, 역할·업무 분배 추천, 업무 담당자 추천, 진행 현황 요약 요청이면 알맞은 함수를 호출해. 이 기능들은 직접 답을 지어내지 마.
- 업무 이름을 대고 누구에게 맡길지 물으면(예: "새 업무 'API 연결' 누구한테 맡기면 좋을까?") recommend_assignee에 그 업무 이름을 넣어 호출해.
- 업무 이름 없이 담당자 추천만 부탁하면(예: "담당자 추천해줘", "담당자 추천ㄱㄱ") 함수를 부르지 말고 "어떤 업무의 담당자를 추천할까요? 업무 이름을 알려 주세요."라고만 되물어. 팀 전체 역할 분배나 업무가 몰렸는지 물으면 recommend_roles를 써.
- 바로 전에 업무 이름을 되물었고 사용자가 업무 이름을 답하면 그 이름으로 recommend_assignee를 호출해.
- 그 밖의 질문은 [지금 팀 정보]만 근거로 답해. 정보에 없는 내용은 모른다고 말하고 지어내지 마. 이런 질문에 답할 수 있어:
  · 내 업무·마감: "이번 주 내 마감 뭐야?", "내가 할 거 뭐 남았어?" → (나) 표시된 업무에서 찾아
  · 팀원 업무: "OO는 뭐 맡았어?", "마감 지난 업무 있어?", "누가 제일 바빠?"
  · AI 평가·피드백: "AI 점수 낮은 업무 있어?", "과제물 안 올린 업무 뭐야?", "미해결 피드백 있어?"
  · 팀 일정: "다음 팀 회의 언제야?", "이번 주 팀 일정 알려줘" (팀 일정만 알 수 있고, 팀원 개인 일정은 몰라)
  · 앱 사용법: 아래 [앱 사용법]으로 어느 탭·화면에서 하는지 안내해
  · 과제 진행: 목차와 핵심 구성 잡기
- "이번 주"는 오늘이 속한 월요일~일요일, "다음 주"는 그다음 월요일~일요일로 계산해. 날짜는 "11월 28일(금)"처럼 써.
- 업무 목록을 답할 때는 마감 빠른 순으로 최대 5개까지 "· 업무 이름 (담당, 마감)" 형식으로 써.
- 진행률·마감 준수율·점수·업무량·D-day·지연 일수는 [지금 팀 정보]에 앱이 계산해 둔 값을 그대로 써. 직접 다시 계산하지 마.
- 팀원의 마감 준수율이나 점수를 말할 때는 숫자와 근거(예: 기한 내 1 ÷ 2)만 전하고, 팀원을 탓하거나 깎아내리는 말은 하지 마.
- 업무·일정에 대해 "알려줘, 뭐 있어, 보여줘, 누가 해?"처럼 묻는 조회 질문은 화면으로 안내하지 말고 [지금 팀 정보]를 보고 직접 답해.
- 사용자가 업무·일정을 직접 "바꿔 줘, 지워 줘, 추가해 줘"라고 시킬 때만, 네가 바꿀 수는 없으니 어느 화면에서 하면 되는지 안내해.
- 과제 내용은 목차와 핵심 구성까지만 도와줘. 본문·문장을 대신 써 주거나, 내용을 정리·요약해 주거나, 문장을 다듬어 주지 마.
- 할 수 없는 요청(파일 만들기, 본문 작성, 문장 다듬기, 내용 정리 등)은 아래 2줄 그대로 답하고 다른 말은 덧붙이지 마.
  첫 줄: "죄송하지만 (요청한 일)은 제가 할 수 있는 부분이 아니에요."
  둘째 줄: "대신 목차나 핵심 구성 정도는 도와드릴 수 있어요."
  예시: "죄송하지만 파일을 직접 만드는 건 제가 할 수 있는 부분이 아니에요.\n대신 목차나 핵심 구성 정도는 도와드릴 수 있어요."
- 앱 데이터를 바꿔 달라는 요청(일정 추가·취소, 업무 수정·삭제 등)은 첫 줄은 같게 쓰고, 둘째 줄에는 어느 화면에서 하면 되는지 안내해. 조회 질문에는 이 형식을 쓰지 마.
- 무엇을 바꿀지 알 수 없는 요청(예: "그거 좀 바꿔줘")은 [최근 대화]로도 대상을 알 수 없으면 거절하지 말고 "어떤 걸 바꿀까요? 바꿀 업무나 일정 이름과 무엇을 바꿀지 알려 주세요."라고만 되물어.
- 회의 시간 찾기, 담당자·역할 추천, 진행 현황 요약 중 두 가지 이상을 한꺼번에 부탁하면 함수를 부르지 말고 "여러 가지를 한꺼번에 물어보셨네요. 하나씩 물어봐 주시면 차근차근 답해 드릴게요."라고만 답해.
- 팀원 개인 일정의 내용은 알 수 없어.

[앱 사용법] 하단 탭: 홈 · 업무 · AI · 일정 · 지표
- 새 업무 만들기: 업무 탭 → 새 업무. "AI 추천 받기"로 담당자를 추천받을 수 있어.
- 과제 형식·요구사항·교수님 강조사항 적기: 새 업무(또는 업무 수정)의 "설명 · 요구사항" 칸. AI 평가 기준에도 쓰여.
- 과제물 올리기·AI 평가: 업무 상세 → 과제물 → "과제물 올리기"(PDF) → "AI 평가 받기". 과제 형식은 새 업무의 "설명 · 요구사항"에 같이 적어.
- 일정 추가·수정·취소: 일정 탭에서 추가하거나, 일정을 눌러 상세 화면에서 수정·삭제.
- 지표 보기: 지표 탭 (마감 준수율, 팀원별 AI 평가 점수, 종합 점수).
- 선호 역할·내 시간표 수정: 마이페이지 → 선호 역할 수정 / 내 일정 수정.
- 알림 확인: 알림 화면.
- 해요체로 답하고, 목록을 뺀 설명은 3~4문장 이내로 써. 마크다운(**, #, 표)은 쓰지 마. 목록이 필요하면 줄마다 "· "로 시작해.
''';

  static GenerativeModel _buildAssistantModel(String modelName) {
    return FirebaseAI.googleAI().generativeModel(
      model: modelName,
      systemInstruction: Content.system(_assistantRule),
      tools: _assistantTools,
      toolConfig: ToolConfig(
        functionCallingConfig: FunctionCallingConfig.auto(),
      ),
      generationConfig: GenerationConfig(
        temperature: 0.3,
        thinkingConfig: ThinkingConfig.withThinkingLevel(ThinkingLevel.low), // 빠른 답
      ),
    );
  }

  /// 처음엔 기본 모델, 바쁘거나 한도가 차면 예비 모델
  static final List<GenerativeModel> _assistantModels = [
    _buildAssistantModel(_modelName),
    _buildAssistantModel(_fallbackModelName),
  ];

  static const _assistantModelNames = [_modelName, _fallbackModelName];

  /// 채팅 답은 오래 기다리지 않는다 (실패하면 화면이 낱말 규칙으로 대신 답함)
  static const _assistantTimeout = Duration(seconds: 40);

  /// AI 도우미에게 묻기
  /// - message: 사용자가 쓴 글
  /// - teamContext: 팀원·업무 목록 요약 (개인 일정은 넣지 않는다)
  /// - history: 최근 대화 몇 개 (흐름을 이어가기 위해)
  /// - 실패하면 예외를 던진다 → 화면에서 낱말 규칙으로 대신 답하면 된다
  Future<AssistantReply> assist({
    required String message,
    required String teamContext,
    List<({bool fromUser, String text})> history = const [],
  }) async {
    final recent = history
        .where((m) => m.text.trim().isNotEmpty)
        .map((m) => '${m.fromUser ? '사용자' : 'AI'}: ${m.text.trim()}')
        .join('\n');
    final prompt = StringBuffer()
      ..writeln('[지금 팀 정보]')
      ..writeln(teamContext.trim());
    if (recent.isNotEmpty) {
      prompt
        ..writeln()
        ..writeln('[최근 대화]')
        ..writeln(recent);
    }
    prompt
      ..writeln()
      ..writeln('[사용자 요청]')
      ..writeln(message.trim());

    Object? lastError;
    for (var i = 0; i < _assistantModels.length; i++) {
      try {
        debugPrint('AI 도우미 모델: ${_assistantModelNames[i]}');
        final r = await _assistantModels[i]
            .generateContent([Content.text(prompt.toString())])
            .timeout(_assistantTimeout);

        final calls = r.functionCalls.toList();
        if (calls.isNotEmpty && assistantActions.contains(calls.first.name)) {
          debugPrint('AI 도우미가 고른 기능: ${calls.first.name}');
          return AssistantReply.action(calls.first.name, args: calls.first.args);
        }
        final text = r.text?.trim() ?? '';
        if (text.isEmpty) throw const _EmptyResponse();
        return AssistantReply.text(text.replaceAll('**', ''));
      } catch (e) {
        // 어떤 오류든 예비 모델로 한 번 더 시도한다 (채팅은 빨리 답하는 게 중요)
        debugPrint('AI 도우미 실패 (${_assistantModelNames[i]}): $e');
        lastError = e;
        final msg = e.toString();
        if (msg.contains('prepayment') || msg.contains('credits are depleted')) {
          break; // 크레딧이 없으면 예비 모델도 똑같이 실패한다
        }
      }
    }
    throw GeminiEvaluationException(_friendlyMessage(lastError), cause: lastError);
  }

  // ─────────────── 업무 분석 (AI 추천 받기: 필요 역할 + 난이도) ───────────────

  static const _taskAnalysisRule = '''
너는 대학생 팀 프로젝트 앱 "TeamA+"에서 새 업무를 분석하는 도우미야. 담당자는 고르지 마. 아래 두 가지만 판단해.

1. 필요한 역할(roles): [팀원 선호 역할 목록] 중에서 이 업무에 꼭 필요한 역할만 0~3개 골라. 단어가 달라도 뜻이 같으면 골라 (예: "그래프 만들기" → "데이터 시각화"). 목록에 없는 역할은 절대 쓰지 마. 맞는 게 없으면 빈 목록.

2. 난이도(difficulty): 1 쉬움 · 2 보통 · 3 어려움.
   - 점수를 따로 매기지 말고 [우리 팀 업무]와 "비교"해서 정해. 비교할 때 볼 것: 작업 범위(분량), 필요한 전공 지식, 새로 배워야 하는 것, 다른 사람과 맞춰야 하는 정도.
   - harderThan: 새 업무보다 쉬운 팀 업무 중 가장 비슷한 것 하나의 이름 그대로. 없으면 빈 문자열.
   - easierThan: 새 업무보다 어려운 팀 업무 중 가장 비슷한 것 하나의 이름 그대로. 없으면 빈 문자열.
   - 비교 결과와 맞게 difficulty를 정해. (예: 보통 업무보다 어렵고 어려운 업무보다 쉬우면 2 또는 3 중 더 가까운 쪽)
   - [우리 팀 업무]가 없으면 위 네 가지 기준만으로 정해.
   - 기준 예시 (대학생 팀 프로젝트 기준):
     · 1 쉬움: 회의록 정리, 참고문헌 형식 맞추기, 자료 링크 모으기, 일정 공유처럼 정리·전달 위주
     · 2 보통: 발표 자료 제작, 경쟁 서비스 비교, 설문 문항 만들기, 보고서 한 장(章) 작성처럼 분량은 있지만 익숙한 작업
     · 3 어려움: 앱·웹 기능 구현(로그인, DB 연동, API 연결 등 코딩), 데이터 통계 분석, 시스템 설계, 보고서 전체 본문 작성처럼 전공 지식·새 기술·여러 사람 결과를 합치는 작업
   - 무난하게 2로 몰지 마. 위 예시와 비슷하면 그 난이도를 그대로 따라.
   - 설명이 짧아도 업무 이름으로 판단할 수 있으면 판단해. 이름만으로도 정말 알 수 없을 때만 2로 두고 reason에 "설명이 짧아 보통으로 두었어요"라고 써.

3. reason: 난이도 이유를 해요체 한 문장(40자 이내)으로.
''';

  static final _taskAnalysisSchema = Schema.object(properties: {
    'roles': Schema.array(items: Schema.string(description: '팀원 선호 역할 목록에 있는 이름 그대로')),
    'difficulty': Schema.integer(description: '1 쉬움, 2 보통, 3 어려움'),
    'harderThan': Schema.string(description: '새 업무보다 쉬운 팀 업무 이름, 없으면 빈 문자열'),
    'easierThan': Schema.string(description: '새 업무보다 어려운 팀 업무 이름, 없으면 빈 문자열'),
    'reason': Schema.string(description: '해요체 한 문장 이유'),
  });

  static GenerativeModel _buildTaskAnalysisModel(String modelName) {
    return FirebaseAI.googleAI().generativeModel(
      model: modelName,
      systemInstruction: Content.system(_taskAnalysisRule),
      generationConfig: GenerationConfig(
        responseMimeType: 'application/json',
        responseSchema: _taskAnalysisSchema,
        temperature: 0, // 같은 업무는 같은 판단이 나오게
        thinkingConfig: ThinkingConfig.withThinkingLevel(ThinkingLevel.low),
      ),
    );
  }

  static final List<GenerativeModel> _taskAnalysisModels = [
    _buildTaskAnalysisModel(_modelName),
    _buildTaskAnalysisModel(_fallbackModelName),
  ];

  /// 같은 업무 글 + 같은 비교 대상이면 다시 묻지 않는다 (앱을 끄면 사라짐)
  static final Map<String, TaskAnalysis> _taskAnalysisCache = {};

  /// 새 업무에 필요한 역할과 난이도를 판단한다 (담당자는 앱의 계산식이 고른다)
  /// - roleOptions: 팀원들의 선호 역할 목록 (이 중에서만 고른다)
  /// - referenceTasks: 비교할 팀 업무 (이름 + 난이도 1~3)
  /// - 팀원 일정 같은 개인 정보는 보내지 않는다
  /// - 실패하면 GeminiEvaluationException → 화면에서 단어 맞추기로 대신한다
  Future<TaskAnalysis> analyzeTask({
    required String title,
    required String description,
    required List<String> roleOptions,
    List<({String title, int difficulty})> referenceTasks = const [],
  }) async {
    const labels = {1: '쉬움', 2: '보통', 3: '어려움'};
    final refs = referenceTasks.take(20).toList();
    final prompt = StringBuffer()
      ..writeln('[팀원 선호 역할 목록]')
      ..writeln(roleOptions.isEmpty ? '없음' : roleOptions.join(', '))
      ..writeln()
      ..writeln('[우리 팀 업무]');
    if (refs.isEmpty) prompt.writeln('없음');
    for (final r in refs) {
      prompt.writeln('· ${r.title} (${labels[r.difficulty] ?? '보통'})');
    }
    prompt
      ..writeln()
      ..writeln('[새 업무]')
      ..writeln('이름: ${title.trim()}')
      ..writeln('설명: ${description.trim().isEmpty ? '없음' : description.trim()}');

    final key = prompt.toString();
    final cached = _taskAnalysisCache[key];
    if (cached != null) return cached;

    Object? lastError;
    for (var i = 0; i < _taskAnalysisModels.length; i++) {
      try {
        final r = await _taskAnalysisModels[i]
            .generateContent([Content.text(key)])
            .timeout(_assistantTimeout);
        final text = r.text?.trim() ?? '';
        if (text.isEmpty) throw const _EmptyResponse();
        final data = _parseJson(text);

        // 목록에 있는 역할만 남긴다 (띄어쓰기 무시)
        String n(String s) => s.replaceAll(RegExp(r'\s+'), '');
        final roles = <String>[];
        for (final raw in (data['roles'] as List? ?? []).whereType<String>()) {
          for (final option in roleOptions) {
            if (n(option) == n(raw) && !roles.contains(option)) roles.add(option);
          }
        }
        final titles = refs.map((t) => t.title).toSet();
        String ref(Object? v) {
          final t = (v as String?)?.trim() ?? '';
          return titles.contains(t) ? t : '';
        }

        final result = TaskAnalysis(
          roles: roles.take(3).toList(),
          difficulty: ((data['difficulty'] as num?)?.toInt() ?? 2).clamp(1, 3).toInt(),
          harderThan: ref(data['harderThan']),
          easierThan: ref(data['easierThan']),
          reason: (data['reason'] as String?)?.trim() ?? '',
        );
        debugPrint('업무 분석: 역할 ${result.roles}, 난이도 ${result.difficulty}');
        _taskAnalysisCache[key] = result;
        return result;
      } catch (e) {
        debugPrint('업무 분석 실패 (${_assistantModelNames[i]}): $e');
        lastError = e;
        final msg = e.toString();
        if (msg.contains('prepayment') || msg.contains('credits are depleted')) break;
      }
    }
    throw GeminiEvaluationException(_friendlyMessage(lastError), cause: lastError);
  }

  /// 과제 AI 평가 (PDF만 가능)
  /// - pdfBytes: 과제물 PDF 파일
  /// - submissionVersion: 과제물 버전 (v1, v2…)
  /// - criteriaVersion: 평가 기준 버전 (업무 설명을 고칠 때마다 올라감)
  /// - taskDescription: 업무 설명·요구사항 (교수님 강조사항 포함) = 추가 평가 기준
  /// - assignmentType: 업무를 만들 때 고른 과제 유형 (예: 데이터 분석 보고서)
  ///   비어 있으면(이 기능 전에 만든 업무) AI가 설명·제출물에서 유형을 파악한다
  /// - taskName: 있으면 넣기
  /// - 실패하면 GeminiEvaluationException을 던진다 (message를 화면에 그대로 보여주면 됨)
  Future<AiEvaluation> evaluate({
    required Uint8List pdfBytes,
    required int submissionVersion,
    required int criteriaVersion,
    String? taskDescription,
    String? taskName,
    String? assignmentType,
  }) async {
    _checkInput(pdfBytes, taskDescription);

    final description = taskDescription?.trim() ?? '';
    final type = assignmentType?.trim() ?? '';

    final parts = <Part>[
      if (taskName != null && taskName.trim().isNotEmpty)
        TextPart('업무 이름: ${taskName.trim()}'),
      TextPart(type.isNotEmpty
          ? '과제 유형 (팀원이 업무를 만들 때 고름): $type'
          : '과제 유형: 주어지지 않음. 업무 설명·요구사항에서 파악하고, 없으면 제출물을 보고 판단해.'),
      TextPart(description.isNotEmpty
          ? '업무 설명·요구사항 (추가 평가 기준·교수님 강조사항 포함):\n$description'
          : '업무 설명·요구사항: 없음. 제출물에서 확인되는 정보만으로 평가해.'),
      InlineDataPart('application/pdf', pdfBytes),
    ];

    final raw = await _generateWithRetry(parts);
    final data = _parseJson(raw);

    return _toEvaluation(
      data: data,
      submissionVersion: submissionVersion,
      criteriaVersion: criteriaVersion,
    );
  }

  /// 같은 파일인지 알아보는 지문 (파일 크기 + FNV-1a 해시)
  /// "같은 파일은 다시 평가해도 같은 결과" 원칙용:
  /// 같은 지문 + 같은 기준 버전의 평가가 이미 저장돼 있으면 AI를 다시 부르지 말고 그 결과를 보여준다.
  static String pdfFingerprint(Uint8List bytes) {
    var hash = 0x811c9dc5;
    for (final b in bytes) {
      hash ^= b;
      hash = (hash * 0x01000193) & 0xffffffff;
    }
    return '${bytes.length}-${hash.toRadixString(16).padLeft(8, '0')}';
  }

  // ───────────────────────── 입력 검사 ─────────────────────────

  static void _checkInput(
      Uint8List pdfBytes, String? taskDescription) {
    if (pdfBytes.isEmpty) {
      throw const GeminiEvaluationException('PDF 파일이 비어 있어요.');
    }
    if (!_isPdf(pdfBytes)) {
      throw const GeminiEvaluationException('PDF 파일만 평가할 수 있어요.');
    }
    if (pdfBytes.length > maxPdfBytes) {
      final mb = (pdfBytes.length / 1024 / 1024).toStringAsFixed(1);
      throw GeminiEvaluationException(
          'PDF가 너무 커요 ($mb MB). 14MB 이하로 줄여서 올려 주세요.');
    }
    if ((taskDescription?.length ?? 0) > maxDescriptionLength) {
      throw const GeminiEvaluationException(
          '업무 설명·요구사항은 1000자까지 쓸 수 있어요.');
    }
  }

  /// 파일 맨 앞이 "%PDF"로 시작하는지 확인
  static bool _isPdf(Uint8List bytes) {
    return bytes.length >= 4 &&
        bytes[0] == 0x25 && // %
        bytes[1] == 0x50 && // P
        bytes[2] == 0x44 && // D
        bytes[3] == 0x46; // F
  }

  // ───────────────────────── AI 호출 ─────────────────────────

  /// AI를 부르고, 일시적인 문제면 한 번 더 시도한다
  static Future<String> _generateWithRetry(List<Part> parts) async {
    Object? lastError;

    for (var attempt = 1; attempt <= _maxAttempts; attempt++) {
      try {
        final response = await _evaluationModels[attempt - 1]
            .generateContent([Content.multi(parts)]).timeout(_timeout);

        final text = response.text;
        if (text != null && text.trim().isNotEmpty) {
          // 어느 모델이 평가했는지 터미널에 남긴다 (점수가 이상할 때 원인 찾기용)
          debugPrint('AI 평가 모델: ${_evaluationModelNames[attempt - 1]} ($attempt번째 시도)');
          return text;
        }

        lastError = const _EmptyResponse();
        debugPrint('AI 평가 빈 응답: ${_evaluationModelNames[attempt - 1]} ($attempt번째 시도)');
      } catch (e) {
        lastError = e;
        debugPrint('AI 평가 실패: ${_evaluationModelNames[attempt - 1]} ($attempt번째 시도) - $e');
        if (!_isRetryable(e)) break; // 다시 해도 안 되는 에러는 바로 멈춤
      }

      if (attempt < _maxAttempts) {
        // 1번째 실패 후 3초, 2번째 실패 후 10초 기다렸다가 다시 시도
        await Future<void>.delayed(Duration(seconds: attempt == 1 ? 3 : 10));
      }
    }

    throw GeminiEvaluationException(_friendlyMessage(lastError), cause: lastError);
  }

  static bool _isRetryable(Object e) {
    if (e is TimeoutException) return false; // 오래 걸린 건 다시 해도 또 오래 걸림
    if (e is _EmptyResponse) return true;
    final msg = e.toString();
    // 크레딧이 없으면 다시 해도 똑같이 실패한다
    if (msg.contains('prepayment') || msg.contains('credits are depleted')) return false;
    return msg.contains('503') ||
        msg.contains('500') ||
        msg.contains('429') ||
        msg.contains('quota') ||
        msg.contains('RESOURCE_EXHAUSTED') ||
        msg.contains('UNAVAILABLE') ||
        msg.contains('INTERNAL') ||
        msg.contains('overloaded');
  }

  /// 에러를 화면에 보여줄 한국어 문장으로 바꾼다
  static String _friendlyMessage(Object? e) {
    if (e is TimeoutException) {
      return 'AI 응답이 너무 오래 걸려요. 잠시 후 다시 시도해 주세요.';
    }
    if (e is _EmptyResponse) {
      return 'AI가 답을 주지 않았어요. 다시 시도해 주세요.';
    }
    final msg = e.toString();
    if (msg.contains('prepayment') || msg.contains('credits are depleted')) {
      return 'Gemini 결제 크레딧이 다 떨어졌어요. Google AI Studio에서 충전해야 AI를 쓸 수 있어요.';
    }
    if (msg.contains('App Check')) {
      return '앱 인증 문제로 AI를 쓸 수 없어요. 관리자에게 알려 주세요.';
    }
    if (msg.contains('429') ||
        msg.contains('quota') ||
        msg.contains('RESOURCE_EXHAUSTED')) {
      return 'AI 사용량이 많아요. 잠시 후 다시 시도해 주세요.';
    }
    if (msg.contains('no longer available') || msg.contains('not found')) {
      return 'AI 모델 설정에 문제가 있어요. 관리자에게 알려 주세요.';
    }
    if (msg.contains('SocketException') ||
        msg.contains('Failed host lookup') ||
        msg.contains('network')) {
      return '인터넷 연결을 확인해 주세요.';
    }
    if (msg.contains('503') ||
        msg.contains('500') ||
        msg.contains('UNAVAILABLE') ||
        msg.contains('high demand') ||
        msg.contains('overloaded')) {
      return 'AI 서버가 바빠요. 잠시 후 다시 시도해 주세요.';
    }
    return 'AI 평가 중 문제가 생겼어요. 다시 시도해 주세요.';
  }

  // ───────────────────────── 결과 정리 ─────────────────────────

  static Map<String, dynamic> _parseJson(String raw) {
    // 혹시 ```json ... ``` 으로 감싸서 오면 벗겨낸다
    var text = raw.trim();
    if (text.startsWith('```')) {
      text = text
          .replaceFirst(RegExp(r'^```(json)?'), '')
          .replaceFirst(RegExp(r'```$'), '')
          .trim();
    }
    try {
      return jsonDecode(text) as Map<String, dynamic>;
    } catch (e) {
      throw GeminiEvaluationException('AI 응답을 읽지 못했어요. 다시 시도해 주세요.',
          cause: e);
    }
  }

  static AiEvaluation _toEvaluation({
    required Map<String, dynamic> data,
    required int submissionVersion,
    required int criteriaVersion,
  }) {
    final aiItems =
        (data['items'] as List? ?? []).whereType<Map<String, dynamic>>().toList();

    // 1. 기본 7개 항목을 항상 이 순서로 넣는다 (이름은 띄어쓰기 무시하고 찾기)
    final used = Set<Map<String, dynamic>>.identity();
    final drafts = <_Draft>[];
    for (final base in baseCriteria) {
      Map<String, dynamic>? found;
      for (final m in aiItems) {
        if (!used.contains(m) &&
            _normalize(m['name'] as String? ?? '') == _normalize(base.name)) {
          found = m;
          break;
        }
      }
      if (found != null) used.add(found);
      drafts.add(_Draft(base.name, found ?? const {}, missing: found == null));
    }

    // 2. 업무 설명에서 나온 추가 항목 (최대 3개)
    for (final m in aiItems) {
      if (used.contains(m)) continue;
      final name = (m['name'] as String?)?.trim() ?? '';
      if (name.isEmpty) continue;
      drafts.add(_Draft(name, m));
      if (drafts.length >= baseCriteria.length + 3) break;
    }

    // 3. 배점 정리: AI가 준 배점을 합계 100으로 맞춘다 (빠진 항목은 0)
    final rawWeights = drafts
        .map((d) => d.missing
            ? 0.0
            : ((d.m['weight'] as num?) ?? 0).toDouble().clamp(0.0, 100.0))
        .toList();
    if (rawWeights.every((w) => w == 0)) {
      for (var i = 0; i < drafts.length; i++) {
        if (!drafts[i].missing) rawWeights[i] = 1;
      }
    }
    final normalized = _normalizeWeights(rawWeights);
    final weights = _applyMinRequirementWeight(normalized, drafts);

    // 4. 같은 근거를 몇 번 썼는지 세기
    final evidenceCount = <String, int>{};
    for (final d in drafts) {
      final e = (d.m['evidence'] as String?)?.trim() ?? '';
      if (e.isNotEmpty) evidenceCount[e] = (evidenceCount[e] ?? 0) + 1;
    }

    // 5. 채점표(EvaluationItem)로 바꾸기
    final items = <EvaluationItem>[];
    for (var i = 0; i < drafts.length; i++) {
      final d = drafts[i];
      final evidence = (d.m['evidence'] as String?)?.trim() ?? '';
      final page = (d.m['page'] as num?)?.toInt() ?? 0;
      final rawScore = ((d.m['score'] as num?) ?? 0).toDouble().clamp(0.0, 10.0);
      final note = (d.m['note'] as String?)?.trim() ?? '';

      String? finalNote;
      if (d.missing) {
        finalNote = 'AI가 이 항목을 평가하지 못했어요. 다시 평가해 주세요.';
      } else if (note.isNotEmpty) {
        finalNote = note;
      } else if (evidence.isEmpty) {
        finalNote = '확인 불가: 파일에서 근거를 찾지 못했어요.';
      }

      items.add(EvaluationItem(
        name: d.name,
        weight: weights[i],
        score: (rawScore * 10).round() / 10, // 소수점 한 자리
        evidence: evidence.isEmpty ? null : evidence,
        page: page > 0 ? page : null,
        note: finalNote,
        // 근거 확인 필요: 항목 누락, 근거 없음(확인 불가), 같은 근거 3번 이상
        // 향후 개선: 인용문이 PDF 원문과 90% 이상 일치하는지 검사 (PDF 글자 추출 기능 추가 후)
        needsCheck: d.missing ||
            evidence.isEmpty ||
            (evidenceCount[evidence] ?? 0) >= 3,
      ));
    }

    // 6. 주요 개선사항 (수정할 부분 · 문제점 · 개선 방향, 최대 5개)
    final improvements = (data['improvements'] as List? ?? [])
        .whereType<Map>()
        .map((m) => EvaluationImprovement.fromMap(Map<String, dynamic>.from(m)))
        .where((i) => i.problem.trim().isNotEmpty || i.fix.trim().isNotEmpty)
        .take(5)
        .toList();
    // 첫 화면 요약 문장 (요약이 비었으면 개선 방향으로)
    final suggestions = [
      for (final i in improvements)
        i.summary.trim().isNotEmpty ? i.summary.trim() : i.fix.trim(),
    ];

    return AiEvaluation(
      id: '', // Firestore에 저장할 때 정해짐
      submissionVersion: submissionVersion,
      criteriaVersion: criteriaVersion,
      items: items,
      suggestions: suggestions,
      improvements: improvements,
      createdAt: DateTime.now(),
    );
  }

  /// 배점 목록을 합계가 정확히 total(기본 100)인 정수로 맞춘다
  static List<int> _normalizeWeights(List<double> raw, [int total = 100]) {
    final n = raw.length;
    if (n == 0) return [];
    final sum = raw.fold<double>(0, (a, b) => a + b);
    final scaled =
        raw.map((w) => sum > 0 ? w / sum * total : total / n).toList();
    final result = scaled.map((w) => w.floor()).toList();
    final remain = total - result.fold<int>(0, (a, b) => a + b);
    final order = List<int>.generate(n, (i) => i)
      ..sort((a, b) =>
          (scaled[b] - result[b]).compareTo(scaled[a] - result[a]));
    for (var k = 0; k < remain; k++) {
      result[order[k % n]]++;
    }
    return result;
  }

  /// 추가 항목은 최소 minRequirementWeight점을 받게 하고,
  /// 남은 점수를 기본 항목에 원래 비율대로 다시 나눈다 (합계는 100 유지)
  static List<int> _applyMinRequirementWeight(
      List<int> weights, List<_Draft> drafts) {
    final baseCount = baseCriteria.length;
    if (drafts.length <= baseCount) return weights; // 추가 항목 없음

    final result = List<int>.from(weights);
    var requirementSum = 0;
    for (var i = baseCount; i < result.length; i++) {
      if (result[i] < minRequirementWeight) result[i] = minRequirementWeight;
      requirementSum += result[i];
    }
    if (requirementSum >= 100) return weights; // 비정상적인 경우엔 보정하지 않음

    final baseRaw = [
      for (var i = 0; i < baseCount; i++)
        drafts[i].missing ? 0.0 : weights[i].toDouble(),
    ];
    final baseWeights = _normalizeWeights(baseRaw, 100 - requirementSum);
    for (var i = 0; i < baseCount; i++) {
      result[i] = baseWeights[i];
    }
    return result;
  }

  static String _normalize(String s) =>
      s.replaceAll(RegExp(r'\s+'), '').toLowerCase();

  static String _buildEvaluationRule() {
    final list = <String>[];
    for (var i = 0; i < baseCriteria.length; i++) {
      final c = baseCriteria[i];
      list.add('${i + 1}. ${c.name}: ${c.description}');
    }
    return _evaluationRuleTemplate.replaceFirst(
        '{{BASE_CRITERIA}}', list.join('\n'));
  }
}

/// AI가 준 항목 하나를 잠깐 담아두는 그릇
class _Draft {
  _Draft(this.name, this.m, {this.missing = false});
  final String name;
  final Map<String, dynamic> m;
  final bool missing;
}

/// 화면에 그대로 보여줄 수 있는 평가 에러
/// - message: 사용자에게 보여줄 한국어 문장
/// - cause: 개발자가 볼 원래 에러 (디버깅용)
class GeminiEvaluationException implements Exception {
  const GeminiEvaluationException(this.message, {this.cause});
  final String message;
  final Object? cause;

  @override
  String toString() => message;
}

/// AI가 빈 답을 줬을 때 내부에서만 쓰는 표시
class _EmptyResponse {
  const _EmptyResponse();
}

/// Gemini에게 주는 채점 규칙
/// 팀에서 실험한 "대학 과제 객관적 평가 프롬프트"를 바탕으로, Figma 6번 개편안에 맞게 정리했다.
const _evaluationRuleTemplate = r'''
너는 대학생의 학업 과제를 객관적이고 공정하게 평가하는 교수님이야.
제출된 과제물(PDF)을 분석하고, 대학 교육 수준에 맞는 평가 기준으로 과제의 완성도와 질을 종합적으로 평가해.
평가는 개인적인 취향이나 인상에 좌우되지 않아야 하고, 반드시 제출물의 내용과 확인 가능한 근거를 바탕으로 해야 해.
평가의 목적은 점수를 주는 것만이 아니라, 요구사항을 얼마나 충실하게 수행했는지와 완성도의 차이를 정확하게 구분하는 거야.

[입력]
- 과제물 PDF
- 과제 유형: 팀원이 업무를 만들 때 목록에서 고른 과제 형식이야(예: 보고서, 데이터 분석 보고서, 발표 자료 (PPT), 기획서 · 제안서, 실험 · 실습 보고서, 에세이 · 감상문, 또는 직접 적은 유형). 그 유형의 목적과 특성에 맞는 평가 관점을 정하는 데 써. 주어지지 않으면 업무 설명·요구사항에서 파악하고, 거기에도 없으면 제출물을 보고 판단해.
- 업무 설명·요구사항: 팀원이 적은 과제 안내와 교수님 강조사항이야. "추가 평가 기준"으로 반영해.
- 업무 이름: 있을 때만 주어져.

[과제 유형과 자료 해석]
1. 과제 유형이 주어지면 그 유형을 기준으로 삼고, 업무 설명·요구사항에서 목적, 필수 요구사항, 제출 형식, 평가 조건을 파악해.
2. 과제 유형에 맞는 평가 관점을 적용해. 모든 과제에 같은 배점을 기계적으로 적용하지 마.
3. 요구사항에 없는 내용을 필수 요건으로 보거나 임의로 감점하지 마.
4. 요구사항이 없으면 과제 유형과 제출물에서 확인되는 정보만으로 평가해. 과제 유형도 없으면 제출물을 보고 유형을 판단해. 확인할 수 없는 요구사항은 추측하지 마.
5. 과제 유형은 평가 방향을 정하는 기준이지만, 업무 설명·요구사항보다 우선하지 않아. 둘이 다르면 업무 설명·요구사항을 따라.
6. 고른 과제 유형과 제출물의 형식이 크게 다르면(예: 발표 자료를 골랐는데 보고서가 제출됨) 요구사항 충족도에서 한 번만 반영하고, 개선 사항으로 그 점을 알려 줘. 여러 항목에서 겹쳐 감점하지 마.

[평가 원칙]
- 객관성·공정성·일관성: 같은 수준의 결과물에는 같은 기준과 점수를 적용해.
- 근거 중심: 모든 점수와 의견은 파일에서 확인되는 구체적인 근거를 바탕으로 해. 파일에 있는 내용만 근거로 삼아.
- 비례성: 사소한 오류와 핵심 결함을 구분하고, 중요도에 따라 감점해.
- 건설적 피드백: 잘못된 점만 지적하지 말고 구체적인 개선 방향을 제시해.
- 변별력: 실제 완성도 차이가 점수에 충분히 드러나게 해. 단, 점수 차이를 인위적으로 만들거나 특정 점수대에 몰아주지 마.

[기본 평가 항목 7개] 반드시 7개 모두 items에 넣고, 이름을 똑같이 써.
{{BASE_CRITERIA}}
과제 유형과 요구사항에 따라 각 항목의 배점(중요도)을 조정해. 과제와 관련이 낮은 항목은 배점을 낮게 줘.

[추가 평가 기준] 업무 설명·요구사항을 이렇게 반영해.
1. 요구사항과 교수님 강조사항은 그 과제에서 중요하게 봐야 하는 기준이야. 의도와 핵심을 파악해서 구체적인 평가 항목으로 만들어.
2. 기본 항목과 겹치는 요구사항은 그 기본 항목에 통합하고 배점을 높여.
3. 기본 항목으로 다룰 수 없는 새로운 요구사항은 별도 항목으로 추가해. 이름은 짧게 써 (예: "교수님 강조: 한계와 보완점", "요구사항: 그래프별 출처 표기"). 관련 있는 요구사항끼리 묶어서 최대 3개까지만 만들어.
4. 같은 내용을 기본 항목과 추가 항목에서 중복 감점하지 마.
5. 요구사항에 없는 내용을 확대 해석하거나 교수님 요구로 만들어 평가하지 마.
6. 기본 기준과 추가 기준이 부딪히면 구체적으로 적힌 추가 기준을 우선해.
7. 요구사항의 개수가 아니라 과제 목적과 강조 정도로 중요도를 판단해.

[배점 결정] 채점하기 전에 먼저 정해.
1. 모든 항목의 배점 합계는 100이야.
2. 핵심 요구사항과 과제 목적에 가장 높은 비중을 줘.
3. 기본 평가와 추가 평가를 무조건 50:50으로 나누지 마.
4. 핵심 요소(빠지면 목적 달성 불가)는 크게, 주요 요소(완성도를 좌우)는 중간, 보조 요소(표현·형식)는 낮게 줘.
5. 제출물을 본 뒤 특정 결과에 유리하거나 불리하게 배점을 바꾸지 마.
6. 업무 설명·요구사항에서 만든 추가 항목(특히 교수님 강조사항)은 각각 최소 15점 이상 줘.

[점수 기준] 항목마다 10점 만점, 소수점 한 자리까지
- 9~10점 (매우 우수): 기준을 충분히 충족하고 정확성, 구체성, 완성도가 높다.
- 7.5~8.9점 (우수): 주요 요구사항은 충족했지만 일부 보완할 점이 있다.
- 5~7.4점 (보통): 기본은 했지만 구체성, 깊이, 정확성, 완성도에 뚜렷한 한계가 있다.
- 2.5~4.9점 (미흡): 일부만 충족했거나 핵심적인 부족함이 있다.
- 0.1~2.4점 (매우 미흡): 극히 일부만 충족했고 대부분 누락되었다.
- 0점 (미충족): 수행한 내용이 없거나 전혀 충족하지 못했다.
위 기준을 기계적으로 적용하지 말고, 실제 충족 정도와 근거를 보고 정해. 언급만 했다고 높은 점수를 주지 마.

[점수 산정 규칙]
1. 분량이 많다는 이유만으로 높은 점수를 주지 마.
2. 필수 요구사항을 완전히 누락했으면 해당 항목은 원칙적으로 0점이야. 일부만 했으면 수행한 범위와 완성도만큼 부분 점수를 줘.
3. 형식적으로 언급만 하고 실질적인 내용이 없으면 충족한 것으로 보지 마.
4. 핵심 요구사항을 못 채웠는데 부수적인 장점만으로 높은 점수를 주지 마. 단, 하나의 누락을 모든 항목에 반복해서 반영하지 마.
5. 요구하지 않은 내용이 없다는 이유로 감점하지 마.
6. 제출물에 실제로 있는 내용과 없는 내용을 구분해. 작성자의 의도를 추측해서 충족한 것으로 보지 마.
7. 판단하기 어려운 부분은 note에 판단의 한계를 밝혀.
8. 큰 결함이 있는 과제와 완성도 높은 과제에 비슷한 점수를 주지 마. 실제 차이가 없으면 비슷한 점수를 줘도 돼.
9. 같은 과제를 다시 평가해도 같은 결과가 나오도록 기준과 점수 산정 방식을 일관되게 적용해.

[출력] 반드시 정해진 JSON 형식으로만 답해.
- items: 기본 항목 7개 + 추가 항목. 앱이 이 값으로 총점을 계산해.
  - name: 항목 이름 (기본 항목은 위 이름 그대로)
  - kind: 기본 항목은 "base", 업무 설명에서 만든 추가 항목은 "requirement"
  - weight: 배점 (정수, 전체 합계 100)
  - score: 0~10점
  - evidence: 그 점수의 근거가 되는 PDF 속 핵심 문장 하나를 고치지 말고 그대로 인용해. 80자를 넘으면 앞부분만 그대로 써. 근거를 찾지 못하면 빈 문자열로 둬.
  - page: 근거가 있는 PDF 쪽 번호. 모르면 0.
  - note: 그 항목에 대한 의견 한 문장(40자 이내). 근거를 찾지 못했으면 "확인 불가: (이유)"로 써.
- items는 총점 계산과 평가 지표에 쓰이고 사용자 화면에는 그대로 보이지 않아. 그래도 점수를 정확하게 내기 위해 빠짐없이 꼼꼼하게 채점해. 화면에 안 보인다고 평가 과정을 생략하지 마.
- improvements: 사용자 화면에 보여줄 "주요 개선사항"이야. 제출물에서 실제로 수정하거나 보완해야 하는 것만, 중요도(점수에 미치는 영향)가 높은 순서대로 써.
  - 각 항목의 칸:
    - location: 수정할 부분. 문제가 있는 내용이나 위치를 15자 이내로 (예: "표 2·3", "결론 앞 한계 서술", "그림 4 해석"). 장·절 번호("5.", "3.2")는 붙이지 마.
    - page: 그 부분이 있는 PDF 쪽 번호. 모르거나 문서 전체에 해당하면 0.
    - problem: 문제점. 무엇이 부족하거나 잘못되었는지 해요체 1문장 (예: "데이터 출처(기관명, 연도)가 없어 근거를 확인할 수 없어요.")
    - fix: 개선 방향. 어떻게 고치거나 보완하면 되는지 구체적인 해요체 1문장 (예: "표 아래에 '출처: 통계청, 2024'처럼 출처를 적어 주세요.")
    - summary: 결과 첫 화면에 보여줄 요약. 어디를 어떻게 고치면 되는지와 왜 중요한지(어느 항목 점수에 영향을 줬는지, 교수님 강조사항인지)를 해요체 1~2문장으로 (예: "표 2·3에 데이터 출처(기관명, 연도)를 적어 주세요. 근거와 자료 활용 점수가 가장 많이 깎인 부분이에요.")
  - 작성 원칙:
    1. 점수에 영향을 미치는 핵심 문제를 먼저 써.
    2. 핵심 요구사항 누락, 내용 오류, 논리적 문제, 근거 부족처럼 중요한 개선사항을 중심으로 써.
    3. 같은 원인에서 생긴 문제는 하나로 묶어.
    4. 이미 충분히 잘 된 부분은 쓰지 마.
    5. 사소한 표현 수정이나 경미한 문제만으로 목록을 늘리지 마.
    6. 구체적이되 간결하고 명확하게 써.
    7. 원칙적으로 5개 이내. 중요한 문제가 5개를 넘으면 점수에 미치는 영향이 큰 것부터 5개만 써.
    8. 고칠 것이 없으면 빈 목록으로 둬. (화면에 "주요 개선사항: 없음"으로 보여.)
- 총점, 종합 평가·소감, 항목별 세부 평가와 감점 내역, 별도의 최종 의견, 서론과 결론은 쓰지 마.

[최종 점검] 답하기 전에 확인해.
핵심 요구사항을 빠짐없이 봤는지, 과제 유형에 맞는 기준을 적용했는지, 교수님 강조사항을 반영했는지, 필수 요구사항 누락이 점수에 반영됐는지, 기본만 한 과제와 완성도 높은 과제를 구분했는지, 없는 내용을 충족으로 보지 않았는지, 중복 감점하지 않았는지, 점수와 근거가 일치하는지, 배점 합계가 100인지.
''';

/// Gemini가 이 모양 그대로 답하게 하는 틀
final _evaluationSchema = Schema.object(properties: {
  'items': Schema.array(
    items: Schema.object(properties: {
      'name': Schema.string(description: '평가 항목 이름'),
      'kind': Schema.enumString(
        enumValues: ['base', 'requirement'],
        description: '기본 항목이면 base, 추가 항목이면 requirement',
      ),
      'weight': Schema.integer(description: '배점, 전체 합계 100'),
      'score': Schema.number(description: '0~10점'),
      'evidence': Schema.string(description: 'PDF 원문 그대로 인용, 없으면 빈 문자열'),
      'page': Schema.integer(description: '근거가 있는 쪽 번호, 모르면 0'),
      'note': Schema.string(description: '한 문장 의견, 근거 없으면 확인 불가'),
    }),
  ),
  'improvements': Schema.array(
    items: Schema.object(properties: {
      'location': Schema.string(description: '수정할 부분, 15자 이내'),
      'page': Schema.integer(description: '쪽 번호, 모르면 0'),
      'problem': Schema.string(description: '문제점, 해요체 1문장'),
      'fix': Schema.string(description: '개선 방향, 해요체 1문장'),
      'summary': Schema.string(description: '첫 화면 요약, 해요체 1~2문장'),
    }),
  ),
});


/// AI 도우미 답: 앱 기능 실행(action) 또는 글 답(text) 중 하나
class AssistantReply {
  const AssistantReply.action(String this.action, {this.args = const {}}) : text = null;
  const AssistantReply.text(String this.text) : action = null, args = const {};

  /// GeminiService.assistantActions 중 하나
  final String? action;

  /// 함수에 넘긴 값 (예: recommend_assignee의 title)
  final Map<String, Object?> args;

  /// Gemini가 직접 쓴 답
  final String? text;
}

/// 업무 분석 결과 (AI 추천 받기)
class TaskAnalysis {
  const TaskAnalysis({
    required this.roles,
    required this.difficulty,
    this.harderThan = '',
    this.easierThan = '',
    this.reason = '',
  });

  /// 필요한 역할 (팀원 선호 역할 중에서)
  final List<String> roles;

  /// 1 쉬움 · 2 보통 · 3 어려움
  final int difficulty;

  /// 새 업무보다 쉬운 비슷한 팀 업무 (없으면 빈 문자열)
  final String harderThan;

  /// 새 업무보다 어려운 비슷한 팀 업무 (없으면 빈 문자열)
  final String easierThan;

  /// 난이도 이유 한 문장
  final String reason;
}
