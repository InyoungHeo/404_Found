import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';

/// 매주 반복 일정 시간표 (온보딩 07, 마이페이지 25).
///
/// - 가로: 월~일 7칸, 세로: 9시~23시 줄 = 9시부터 자정까지 (한 칸 = 1시간)
/// - 빈 칸에서 손가락을 대고 끌면 네모 범위를 지금 고른 종류(brush)로 칠한다.
/// - 이미 칠한 칸에서 시작해서 끌면 그 범위를 지운다.
/// - 한 번 누르면 그 칸 하나만 칠하거나 지운다.
///
/// 칠한 칸은 {칸 번호: 일정 이름}으로 저장한다.
/// 칸 번호 = 요일 × 24 + 시 (예: 화요일(1) 10시 → 1×24+10 = 34)
/// 일정 이름은 '수업', '알바', 또는 기타 일정의 직접 입력 이름(예: '스터디')이다.
///
/// 사용 예:
/// ```dart
/// WeeklyScheduleGrid(
///   cells: _cells,
///   brush: '수업',
///   onChanged: (c) => setState(() => _cells = c),
/// )
/// ```
class WeeklyScheduleGrid extends StatefulWidget {
  const WeeklyScheduleGrid({
    super.key,
    required this.cells,
    this.brush = WeeklyScheduleGrid.kindClass,
    this.onChanged,
    this.startHour = 9,
    this.endHour = 24,
    this.rowHeight = 26,
    this.showLabels = true,
  });

  /// 종류 이름
  static const kindClass = '수업';
  static const kindJob = '알바';

  /// 칠한 칸 {칸 번호: 일정 이름}
  final Map<int, String> cells;

  /// 지금 칠할 일정 이름
  final String brush;

  /// 칸이 바뀌면 새 값을 알려준다 (null이면 보기 전용)
  final ValueChanged<Map<int, String>>? onChanged;

  /// 첫 줄 시각 (9 → 9시)
  final int startHour;

  /// 마지막 줄 다음 시각 (24 → 23시 줄까지 = 자정까지)
  final int endHour;

  /// 한 시간 줄 높이
  final double rowHeight;

  /// 덩어리 안에 이름을 쓸지 (작은 카드에서는 false)
  final bool showLabels;

  /// 칸 번호 만들기 (day: 0=월 … 6=일)
  static int cellKey(int day, int hour) => day * 24 + hour;

  /// 일정 이름에 따른 색 (배경, 글자)
  /// 수업 = 진청, 알바 = 연파랑, 그 밖(기타) = 연한 남색
  static (Color, Color) colorsFor(String label) => switch (label) {
        WeeklyScheduleGrid.kindClass => (AppColors.secondary, AppColors.textOnPrimary),
        WeeklyScheduleGrid.kindJob => (AppColors.plus, AppColors.textPrimary),
        _ => (AppColors.surface, AppColors.secondary),
      };

  @override
  State<WeeklyScheduleGrid> createState() => _WeeklyScheduleGridState();
}

class _WeeklyScheduleGridState extends State<WeeklyScheduleGrid> {
  static const double _labelWidth = 32; // 왼쪽 시각 글자 칸
  static const int _days = 7;

  // 끄는 중인 범위 (시작 칸, 지금 칸)
  ({int day, int hour})? _dragStart;
  ({int day, int hour})? _dragNow;
  bool _erasing = false; // true면 지우기, false면 칠하기

  int get _rows => widget.endHour - widget.startHour;

  /// 손가락 위치 → 칸 (시각 글자 칸 위면 null)
  ({int day, int hour})? _cellAt(Offset p, double colWidth) {
    if (p.dx < _labelWidth) return null;
    final day = ((p.dx - _labelWidth) / colWidth).floor().clamp(0, _days - 1).toInt();
    final row = (p.dy / widget.rowHeight).floor().clamp(0, _rows - 1).toInt();
    return (day: day, hour: widget.startHour + row);
  }

  /// 끄는 범위 안의 모든 칸 번호
  Set<int> _dragCells() {
    final a = _dragStart, b = _dragNow;
    if (a == null || b == null) return {};
    final result = <int>{};
    final d1 = a.day < b.day ? a.day : b.day, d2 = a.day > b.day ? a.day : b.day;
    final h1 = a.hour < b.hour ? a.hour : b.hour, h2 = a.hour > b.hour ? a.hour : b.hour;
    for (var d = d1; d <= d2; d++) {
      for (var h = h1; h <= h2; h++) {
        result.add(WeeklyScheduleGrid.cellKey(d, h));
      }
    }
    return result;
  }

  void _onDown(Offset p, double colWidth) {
    final cell = _cellAt(p, colWidth);
    if (cell == null) return;
    setState(() {
      _dragStart = cell;
      _dragNow = cell;
      _erasing = widget.cells.containsKey(WeeklyScheduleGrid.cellKey(cell.day, cell.hour));
    });
  }

  void _onMove(Offset p, double colWidth) {
    if (_dragStart == null) return;
    final cell = _cellAt(p, colWidth);
    if (cell == null || cell == _dragNow) return;
    setState(() => _dragNow = cell);
  }

  void _onUp() {
    if (_dragStart == null) return;
    final range = _dragCells();
    final next = {...widget.cells};
    for (final key in range) {
      if (_erasing) {
        next.remove(key);
      } else {
        next[key] = widget.brush;
      }
    }
    setState(() {
      _dragStart = null;
      _dragNow = null;
    });
    widget.onChanged?.call(next);
  }

  @override
  Widget build(BuildContext context) {
    final height = _rows * widget.rowHeight;
    return LayoutBuilder(
      builder: (context, constraints) {
        final colWidth = (constraints.maxWidth - _labelWidth) / _days;
        final preview = _dragCells();
        final (previewBg, _) = WeeklyScheduleGrid.colorsFor(widget.brush);

        final grid = Container(
          height: height,
          decoration: BoxDecoration(
            color: AppColors.white,
            borderRadius: BorderRadius.circular(AppRadius.input),
            border: Border.all(color: AppColors.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              // 격자 선
              Positioned.fill(
                child: CustomPaint(
                  painter: _GridPainter(
                    rows: _rows,
                    rowHeight: widget.rowHeight,
                    labelWidth: _labelWidth,
                    colWidth: colWidth,
                  ),
                ),
              ),
              // 왼쪽 시각 글자
              for (var r = 0; r < _rows; r++)
                Positioned(
                  left: 0,
                  width: _labelWidth,
                  top: r * widget.rowHeight + 6,
                  child: Text(
                    '${widget.startHour + r}',
                    textAlign: TextAlign.center,
                    style: AppTextStyles.micro11.copyWith(color: AppColors.textTertiary),
                  ),
                ),
              // 칠한 일정 (요일마다 이어진 같은 이름을 한 덩어리로)
              for (final block in _blocks(widget.cells))
                Positioned(
                  left: _labelWidth + block.day * colWidth + 2,
                  top: (block.from - widget.startHour) * widget.rowHeight + 1,
                  width: colWidth - 4,
                  height: (block.to - block.from + 1) * widget.rowHeight - 2,
                  child: _Block(label: block.label, showLabel: widget.showLabels),
                ),
              // 끄는 중인 범위 미리보기 (칠하기: 연한 고른 색, 지우기: 흰색)
              for (final key in preview)
                Positioned(
                  left: _labelWidth + (key ~/ 24) * colWidth + 2,
                  top: (key % 24 - widget.startHour) * widget.rowHeight + 1,
                  width: colWidth - 4,
                  height: widget.rowHeight - 2,
                  child: Container(
                    decoration: BoxDecoration(
                      color: _erasing
                          ? AppColors.white
                          : previewBg.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: AppColors.secondary),
                    ),
                  ),
                ),
            ],
          ),
        );

        if (widget.onChanged == null) return grid; // 보기 전용

        // 시간표 위에서 손가락을 대면 화면 스크롤 대신 칠하기가 되도록
        // EagerGestureRecognizer로 터치를 바로 가져온다.
        return RawGestureDetector(
          gestures: {
            EagerGestureRecognizer: GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(
              () => EagerGestureRecognizer(),
              (_) {},
            ),
          },
          child: Listener(
            onPointerDown: (e) => _onDown(e.localPosition, colWidth),
            onPointerMove: (e) => _onMove(e.localPosition, colWidth),
            onPointerUp: (_) => _onUp(),
            onPointerCancel: (_) => _onUp(),
            child: grid,
          ),
        );
      },
    );
  }

  /// 칠한 칸을 요일별로 "이어진 시간 + 같은 이름" 덩어리로 묶는다.
  /// 예: 화요일 10시 수업, 11시 수업 → (화, 10~11, 수업) 한 덩어리
  List<({int day, int from, int to, String label})> _blocks(Map<int, String> cells) {
    final blocks = <({int day, int from, int to, String label})>[];
    for (var d = 0; d < _days; d++) {
      int? from;
      String? label;
      for (var h = widget.startHour; h <= widget.endHour; h++) {
        final current =
            h < widget.endHour ? cells[WeeklyScheduleGrid.cellKey(d, h)] : null;
        // 덩어리가 끝나는 경우: 빈 칸이 나오거나 이름이 바뀔 때
        if (from != null && current != label) {
          blocks.add((day: d, from: from, to: h - 1, label: label!));
          from = null;
          label = null;
        }
        if (current != null && from == null) {
          from = h;
          label = current;
        }
      }
    }
    return blocks;
  }
}

/// 칠한 덩어리 하나 (종류별 색 + 이름)
class _Block extends StatelessWidget {
  const _Block({required this.label, required this.showLabel});

  final String label;
  final bool showLabel;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = WeeklyScheduleGrid.colorsFor(label);
    return Container(
      padding: const EdgeInsets.all(4),
      alignment: Alignment.topLeft,
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(6)),
      child: showLabel
          ? Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.clip,
              style: AppTextStyles.micro11.copyWith(color: fg),
            )
          : null,
    );
  }
}

/// 시간표 격자 선 그리기
class _GridPainter extends CustomPainter {
  _GridPainter({
    required this.rows,
    required this.rowHeight,
    required this.labelWidth,
    required this.colWidth,
  });

  final int rows;
  final double rowHeight;
  final double labelWidth;
  final double colWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.border
      ..strokeWidth = 1;
    for (var r = 1; r < rows; r++) {
      final y = r * rowHeight;
      canvas.drawLine(Offset(labelWidth, y), Offset(size.width, y), paint);
    }
    for (var c = 0; c < 7; c++) {
      final x = labelWidth + c * colWidth;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
  }

  @override
  bool shouldRepaint(_GridPainter old) =>
      old.colWidth != colWidth || old.rows != rows || old.rowHeight != rowHeight;
}
