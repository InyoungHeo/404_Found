import 'package:flutter/material.dart';

import '../common/placeholder_screen.dart';

/// 17 팀원별 마감 준수율 (피그마 화면 17)
///
/// ⚠️ 아직 빈 화면이다. 피그마 17번 화면을 보고 내용을 채운다.
class DeadlineRateScreen extends StatelessWidget {
  const DeadlineRateScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return PlaceholderScreen(
      number: '17',
      title: '팀원별 마감 준수율',
      description: '팀 전체 마감 준수율 + 팀원별 준수율(낮은 순), 지연된 업무 표시. 계산식: 기한 안에 끝낸 업무 ÷ 완료한 업무.',
    );
  }
}
