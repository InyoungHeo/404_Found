import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';

/// 매주 반복 일정 시간표 (온보딩 07, 마이페이지 25).
///
/// - 가로: 월~일 7칸, 세로: 9시~20시 (한 칸 = 1시간)
/// - 빈 칸에서 손가락을 대고 끌면 네모 범위를 칠한다. (끄는 동안은 점선 미리보기)
/// - 칠한 칸에서 시작하면 그 범위를 지운다.
/// - 한 번 누르면 그 칸 하나만 칠하거나 지운다.
///
/// 칠한 칸은 "요일 × 24 + 시" 숫자로 저장한다. (예: 화요일(1) 10시 → 1×24+10 = 34)
/// 사용 예:
/// ```dart
/// WeeklyScheduleGrid(cells: _cells, onChanged: (c) => setState(() => _cells = c))
/// ```
class WeeklyScheduleGrid extends StatefulWidget {
  const WeeklyScheduleGrid({
    super.key,
    required this.cells,
    this.onChanged,
    this.startHour = 9,
    this.endHour = 21,
    this.rowHeight = 26,
  });

  /// 칠한 칸 목록
  final Set<int> cells;

  /// 칸이 바뀌면 새 목록을 알려준다 (null이면 보기 전용)
  final ValueChanged<Set<int>>? onChanged;

  /// 첫 줄 시각 (9 → 9시)
  final int startHour;

  /// 마지막 줄 다음 시각 (21 → 20시 줄까지)
  final int endHour;

  /// 한 시간 줄 높이
  final double rowHeight;

  /// 칸 번호 만들기 (day: 0=월 … 6=일)
  static int cellKey(int day, int hour) => day * 24 + hour;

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

  /// 끄는 범위 안의 모든 칸
  Set<int> _dragCells() {
    final a = _dragStart, b = _dragNow;
    if (a == null || b == null) return {};
    final result = <int>{};
    for (var d = a.day < b.day ? a.day : b.day; d <= (a.day > b.day ? a.day : b.day); d++) {
      for (var h = a.hour < b.hour ? a.hour : b.hour; h <= (a.hour > b.hour ? a.hour : b.hour); h++) {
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
      _erasing = widget.cells.contains(WeeklyScheduleGrid.cellKey(cell.day, cell.hour));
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
    if (_erasing) {
      next.removeAll(range);
    } else {
      next.addAll(range);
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
              // 칠한 일정 (요일마다 이어진 시간을 한 덩어리로)
              for (final block in _blocks(widget.cells))
                Positioned(
                  left: _labelWidth + block.day * colWidth + 2,
                  top: (block.from - widget.startHour) * widget.rowHeight + 1,
                  width: colWidth - 4,
                  height: (block.to - block.from + 1) * widget.rowHeight - 2,
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppColors.secondary,
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                ),
              // 끄는 중인 범위 미리보기
              for (final key in preview)
                Positioned(
                  left: _labelWidth + (key ~/ 24) * colWidth + 2,
                  top: (key % 24 - widget.startHour) * widget.rowHeight + 1,
                  width: colWidth - 4,
                  height: widget.rowHeight - 2,
                  child: Container(
                    decoration: BoxDecoration(
                      color: _erasing ? AppColors.white : AppColors.tint,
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

  /// 칠한 칸을 요일별로 이어진 시간 덩어리로 묶는다.
  /// 예: 화요일 10시, 11시 → (화, 10~11) 한 덩어리
  List<({int day, int from, int to})> _blocks(Set<int> cells) {
    final blocks = <({int day, int from, int to})>[];
    for (var d = 0; d < _days; d++) {
      int? from;
      for (var h = widget.startHour; h <= widget.endHour; h++) {
        final filled = h < widget.endHour && cells.contains(WeeklyScheduleGrid.cellKey(d, h));
        if (filled && from == null) from = h;
        if (!filled && from != null) {
          blocks.add((day: d, from: from, to: h - 1));
          from = null;
        }
      }
    }
    return blocks;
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
