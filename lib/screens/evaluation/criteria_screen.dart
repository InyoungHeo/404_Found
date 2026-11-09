import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../data/team_store.dart';
import '../../logic/evaluation_logic.dart';
import '../../models/models.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';
import '../../widgets/widgets.dart';

/// 13 평가 기준 설정 (피그마 화면 13)
///
/// - 항목마다 비중을 −/+ (5%씩) 로 바꾼다. 합계가 100%여야 저장할 수 있다.
/// - "항목 직접 추가"로 항목을 더할 수 있다 (직접 추가한 항목은 지울 수 있다).
/// - 저장하면 새 버전(v3)이 된다. 팀원 누구나 저장할 수 있고, 바뀌면 팀원 모두에게 알림.
/// 기준은 팀 전체에 하나다. (taskId는 어느 업무에서 들어왔는지만 알려 준다)
class CriteriaScreen extends StatefulWidget {
  const CriteriaScreen({super.key, required this.taskId});

  final String taskId;

  @override
  State<CriteriaScreen> createState() => _CriteriaScreenState();
}

class _CriteriaScreenState extends State<CriteriaScreen> {
  /// 고치는 중인 항목 목록 (저장하기 전까지는 TeamStore에 반영 안 됨)
  late List<CriteriaItem> _items = [...TeamStore.criteria.value.items];

  int get _total => _items.fold(0, (sum, i) => sum + i.weight);

  /// 처음과 달라졌는지 (안 바뀌었으면 저장 버튼을 흐리게)
  bool get _changed {
    final original = TeamStore.criteria.value.items;
    if (original.length != _items.length) return true;
    for (var i = 0; i < _items.length; i++) {
      if (original[i].name != _items[i].name || original[i].weight != _items[i].weight) return true;
    }
    return false;
  }

  void _setWeight(int index, int weight) {
    final item = _items[index];
    setState(() {
      _items = [..._items]
        ..[index] = CriteriaItem(
          name: item.name,
          description: item.description,
          weight: weight.clamp(0, 100),
          kind: item.kind,
        );
    });
  }

  void _remove(int index) => setState(() => _items = [..._items]..removeAt(index));

  Future<void> _addItem() async {
    final added = await showModalBottomSheet<CriteriaItem>(
      context: context,
      isScrollControlled: true, // 키보드가 올라와도 가려지지 않게
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.sheet)),
      ),
      builder: (_) => const _AddItemSheet(),
    );
    if (added != null) setState(() => _items = [..._items, added]);
  }

  void _save() {
    TeamStore.saveCriteria(_items);
    final version = TeamStore.criteria.value.version;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('평가 기준을 v$version으로 저장했어요 · 팀원에게 알림이 가요')),
    );
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final current = TeamStore.criteria.value.version;
    final next = current + 1;
    final totalOk = _total == 100;

    return Scaffold(
      appBar: AppTopBar(title: '평가 기준 설정', actionText: '현재 v$current', onAction: null),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(AppSpacing.screenH, 8, AppSpacing.screenH, 16),
                children: [
                  Row(
                    children: [
                      Expanded(child: Text('항목 · 비중', style: AppTextStyles.heading16)),
                      AppBadge('합계 $_total%', tone: totalOk ? AppBadgeTone.soft : AppBadgeTone.alert),
                    ],
                  ),
                  const SizedBox(height: 12),
                  for (var i = 0; i < _items.length; i++) ...[
                    _ItemCard(
                      item: _items[i],
                      onMinus: () => _setWeight(i, _items[i].weight - 5),
                      onPlus: () => _setWeight(i, _items[i].weight + 5),
                      onRemove: _items[i].kind == CriteriaKind.custom ? () => _remove(i) : null,
                    ),
                    const SizedBox(height: 10),
                  ],
                  AppButton(
                    label: '항목 직접 추가',
                    icon: Icons.add_rounded,
                    style: AppButtonStyle.tonal,
                    size: AppButtonSize.small,
                    expand: true,
                    onPressed: _addItem,
                  ),
                  const SizedBox(height: 16),
                  AppNotice(
                    totalOk
                        ? '저장하면 새 버전(v$next)이 돼요. 이후 평가부터 적용되고, 이전 점수는 그때 버전 그대로 남아요. '
                            '팀원 누구나 바꿀 수 있고, 바뀌면 팀원 모두에게 알림이 가요.'
                        : '비중 합계가 100%가 되어야 저장할 수 있어요. 지금 $_total%예요.',
                    tone: totalOk ? AppNoticeTone.info : AppNoticeTone.alert,
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.screenH, 8, AppSpacing.screenH, 16),
              child: AppButton(
                label: '저장 (v$next)',
                expand: true,
                onPressed: totalOk && _changed ? _save : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 항목 카드: 이름 + 종류 배지 / 설명 / − 25% +
class _ItemCard extends StatelessWidget {
  const _ItemCard({
    required this.item,
    required this.onMinus,
    required this.onPlus,
    required this.onRemove,
  });

  final CriteriaItem item;
  final VoidCallback onMinus;
  final VoidCallback onPlus;

  /// 직접 추가한 항목만 지울 수 있다 (null이면 지우기 버튼 없음)
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      shadow: false,
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(child: Text(item.name, style: AppTextStyles.body14Medium)),
                    const SizedBox(width: 6),
                    AppBadge(
                      criteriaKindLabel(item.kind),
                      tone: item.kind == CriteriaKind.base ? AppBadgeTone.line : AppBadgeTone.soft,
                    ),
                    if (onRemove != null)
                      IconButton(
                        onPressed: onRemove,
                        tooltip: '항목 삭제',
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.close_rounded, size: 16, color: AppColors.textTertiary),
                      ),
                  ],
                ),
                if (item.description.isNotEmpty)
                  Text(
                    item.description,
                    style: AppTextStyles.caption12.copyWith(color: AppColors.textSecondary),
                  ),
              ],
            ),
          ),
          _StepButton(icon: Icons.remove_rounded, label: '비중 줄이기', onTap: item.weight > 0 ? onMinus : null),
          SizedBox(
            width: 48,
            child: Text('${item.weight}%', textAlign: TextAlign.center, style: AppTextStyles.body14Medium),
          ),
          _StepButton(icon: Icons.add_rounded, label: '비중 늘리기', onTap: item.weight < 100 ? onPlus : null),
        ],
      ),
    );
  }
}

/// −, + 네모 버튼
class _StepButton extends StatelessWidget {
  const _StepButton({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: AppColors.tint,
        borderRadius: BorderRadius.circular(AppRadius.small),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: 32,
            height: 32,
            child: Icon(icon, size: 18, color: onTap == null ? AppColors.textTertiary : AppColors.textPrimary),
          ),
        ),
      ),
    );
  }
}

/// "항목 직접 추가" 바텀시트: 이름 + 설명
class _AddItemSheet extends StatefulWidget {
  const _AddItemSheet();

  @override
  State<_AddItemSheet> createState() => _AddItemSheetState();
}

class _AddItemSheetState extends State<_AddItemSheet> {
  final _name = TextEditingController();
  final _description = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  void _add() {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = '항목 이름을 입력해 주세요');
      return;
    }
    Navigator.of(context).pop(CriteriaItem(
      name: name,
      description: _description.text.trim(),
      weight: 0, // 비중은 카드에서 + 버튼으로 정한다
      kind: CriteriaKind.custom,
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      // 키보드 높이만큼 위로 올린다
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.screenH, 20, AppSpacing.screenH, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('항목 직접 추가', style: AppTextStyles.heading16),
              const SizedBox(height: 16),
              AppInput(label: '항목 이름', hint: '예: 시각화 품질', controller: _name, errorText: _error),
              const SizedBox(height: 12),
              AppInput(label: '설명 (~했는가)', hint: '예: 그래프가 읽기 쉬운가', controller: _description),
              const SizedBox(height: 8),
              Text(
                '추가한 뒤 + 버튼으로 비중을 정해 주세요. 합계는 100%여야 해요.',
                style: AppTextStyles.caption12.copyWith(color: AppColors.textTertiary),
              ),
              const SizedBox(height: 16),
              AppButton(label: '추가', expand: true, onPressed: _add),
            ],
          ),
        ),
      ),
    );
  }
}
