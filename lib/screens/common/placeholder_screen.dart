import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';
import '../../widgets/widgets.dart';

/// 빈 화면에서 다른 화면으로 가는 버튼 하나.
class PlaceholderLink {
  const PlaceholderLink(this.label, this.path, {this.replace = false});

  /// 버튼 글자 (예: '업무 상세 (11)')
  final String label;

  /// 갈 화면 주소 (Routes 값)
  final String path;

  /// true: 지금 화면을 닫고 이동 (뒤로가기로 못 돌아옴, 예: 로그인 → 팀 목록)
  /// false: 지금 화면 위에 새 화면을 쌓음 (뒤로가기로 돌아옴)
  final bool replace;
}

/// ⚠️ 임시 빈 화면.
///
/// 아직 내용을 만들지 않은 화면이 이 모양으로 보인다.
/// 각 기능 담당자가 화면을 만들 때 이 위젯을 지우고 실제 내용으로 바꾼다.
/// - 화면 번호·이름 (피그마와 같음)
/// - 이 화면에서 할 일 설명
/// - 피그마 흐름대로 이어지는 화면으로 가는 버튼
class PlaceholderScreen extends StatelessWidget {
  const PlaceholderScreen({
    super.key,
    required this.number,
    required this.title,
    required this.description,
    this.links = const [],
    this.isTab = false,
  });

  /// 피그마 화면 번호 (예: '08')
  final String number;

  /// 화면 이름 (예: '팀 홈')
  final String title;

  /// 이 화면에 들어갈 내용 설명
  final String description;

  /// 피그마 흐름대로 이어지는 화면들
  final List<PlaceholderLink> links;

  /// 하단 탭 화면이면 true (뒤로가기 화살표를 숨긴다)
  final bool isTab;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppTopBar(title: title, showBack: !isTab),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.screenH),
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    AppBadge(number, tone: AppBadgeTone.navy),
                    const SizedBox(width: 8),
                    Expanded(child: Text(title, style: AppTextStyles.title18)),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  description,
                  style: AppTextStyles.body14.copyWith(color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.gap),
          const AppNotice('아직 만들지 않은 빈 화면이에요. 피그마 같은 번호 화면을 보고 채워 주세요.'),
          if (links.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.section),
            Text('이어지는 화면', style: AppTextStyles.heading16),
            const SizedBox(height: AppSpacing.gap),
            for (final link in links) ...[
              AppButton(
                label: link.label,
                style: AppButtonStyle.outline,
                expand: true,
                onPressed: () =>
                    link.replace ? context.go(link.path) : context.push(link.path),
              ),
              const SizedBox(height: 8),
            ],
          ],
        ],
      ),
    );
  }
}
