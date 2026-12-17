import 'package:app_quanly_giaidau/core/config/app_theme.dart';
import 'package:app_quanly_giaidau/domain/entities/playoff_bracket.dart';
import 'package:app_quanly_giaidau/features/bracket/utils/playoff_layout.dart';
import 'package:flutter/material.dart';

/// Row height the layout reserves for one card before it is measured.
const double kPlayoffRowPitch = 120;

/// Gap between two cards of one column, measured card to card.
const double kPlayoffCardGap = 16;

const double _kHeaderHeight = 30;
const double _kBottomSpace = 12;

/// One elbow line of the diagram, in the diagram's own coordinates.
class PlayoffLine {
  const PlayoffLine({
    required this.x1,
    required this.y1,
    required this.x2,
    required this.y2,
    required this.bend,
    required this.advanced,
  });

  final double x1;
  final double y1;
  final double x2;
  final double y2;

  /// Fraction of the gap (0..1) where the vertical segment sits.
  final double bend;

  /// The source is finished (or skipped): drawn in the accent colour.
  final bool advanced;
}

class PlayoffLinkPainter extends CustomPainter {
  const PlayoffLinkPainter({
    required this.lines,
    required this.idleColor,
    this.advancedColor = AppTheme.primary,
  });

  final List<PlayoffLine> lines;
  final Color idleColor;
  final Color advancedColor;

  @override
  void paint(Canvas canvas, Size size) {
    for (final line in lines) {
      final bendX = line.x1 + (line.x2 - line.x1) * line.bend;
      final path = Path()
        ..moveTo(line.x1, line.y1)
        ..lineTo(bendX, line.y1)
        ..lineTo(bendX, line.y2)
        ..lineTo(line.x2, line.y2);
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = line.advanced ? advancedColor : idleColor,
      );
    }
  }

  @override
  bool shouldRepaint(PlayoffLinkPainter old) => true;
}

/// Window of the PLAYOFF_KNOCKOUT diagram (Web `PlayoffBracketView`): the
/// columns `visibleStart .. visibleStart + visibleCount - 1` as cards joined
/// by elbow lines. Cards are measured after their first frame, then packed
/// again so a line between two cards stays straight.
class PlayoffDiagram extends StatefulWidget {
  const PlayoffDiagram({
    super.key,
    required this.bracket,
    required this.visibleStart,
    required this.visibleCount,
    required this.cardWidth,
    required this.columnGap,
    required this.columnLabel,
    required this.matchCard,
    required this.byeCard,
    required this.groupCard,
    required this.isAdvanced,
  });

  final PlayoffBracket bracket;
  final int visibleStart;
  final int visibleCount;
  final double cardWidth;
  final double columnGap;
  final String Function(int column) columnLabel;
  final Widget Function(PlayoffNode node) matchCard;
  final Widget Function(PlayoffBye bye) byeCard;
  final Widget Function(int groupIndex) groupCard;

  /// Whether the line [feed] is drawn in the accent colour.
  final bool Function(PlayoffFeed feed) isAdvanced;

  @override
  State<PlayoffDiagram> createState() => _PlayoffDiagramState();
}

class _PlayoffDiagramState extends State<PlayoffDiagram> {
  final Map<String, double> _heights = {};

  void _onSize(String key, double height) {
    final known = _heights[key];
    if (known != null && (known - height).abs() < 0.5) return;
    setState(() => _heights[key] = height);
  }

  Widget _positioned(PlayoffPos pos, double left, double top, Widget child) {
    final key = pos.measureKey!;
    return Positioned(
      key: ValueKey('playoff-diagram-card-$key'),
      left: left,
      top: top,
      width: widget.cardWidth,
      child: _Measured(onSize: (h) => _onSize(key, h), child: child),
    );
  }

  @override
  Widget build(BuildContext context) {
    final start = widget.visibleStart;
    final end = start + widget.visibleCount;
    bool visible(int column) => column >= start && column < end;
    // A row is the tallest measured match card plus the card gap, so pairings
    // stand evenly apart and a pairing packed under a group card is no looser.
    var tallest = 0.0;
    for (final f in widget.bracket.fixtures) {
      final h = f.phase == 'GROUP' ? null : _heights[f.id];
      if (h != null && h > tallest) tallest = h;
    }
    final rowPitch = tallest > 0 ? tallest + kPlayoffCardGap : kPlayoffRowPitch;
    final layout = layoutPlayoffBracket(widget.bracket, rowPitch);
    compactPlayoffRounds(
      layout,
      start,
      rowPitch,
      cardHeights: _heights,
      gap: kPlayoffCardGap,
    );
    final nodes = layout.nodes.where((n) => visible(n.column)).toList();
    final byes = layout.byes.where((b) => visible(b.column)).toList();
    final groups = visible(0) ? layout.groups : const <PlayoffGroupPos>[];
    final feeds = layout.feeds
        .where((f) => visible(f.from.column) && visible(f.target.column))
        .toList();
    final bends = playoffConnectorBends(feeds);

    // Measured height, else the layout's estimate for that kind of card.
    double heightOf(PlayoffPos p) =>
        _heights[p.measureKey] ??
        switch (p) {
          PlayoffBye() => 76,
          PlayoffGroupPos() =>
            rowPitch * kPlayoffGroupCardRows - kPlayoffCardGap,
          _ => rowPitch - kPlayoffCardGap,
        };
    final cards = <PlayoffPos>[...nodes, ...byes, ...groups];
    final header = widget.visibleCount > 1 ? _kHeaderHeight : 0.0;
    var top = double.infinity;
    for (final p in cards) {
      final cardTop = p.center - heightOf(p) / 2;
      if (cardTop < top) top = cardTop;
    }
    if (top == double.infinity) top = 0;
    double y(double center) => center - top + header;
    var height = header;
    for (final p in cards) {
      final bottom = y(p.center) + heightOf(p) / 2;
      if (bottom > height) height = bottom;
    }
    final pitch = widget.cardWidth + widget.columnGap;
    double x(int column) => (column - start) * pitch;
    final width =
        widget.visibleCount * widget.cardWidth +
        (widget.visibleCount - 1) * widget.columnGap;
    final lines = [
      for (final f in feeds)
        PlayoffLine(
          x1: x(f.from.column) + widget.cardWidth,
          y1: y(f.from.center),
          x2: x(f.target.column),
          y2: y(f.target.center),
          bend: bends[f] ?? 0.5,
          advanced: widget.isAdvanced(f),
        ),
    ];
    return SizedBox(
      key: const ValueKey('playoff-diagram'),
      width: width,
      height: height + _kBottomSpace,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: PlayoffLinkPainter(
                lines: lines,
                idleColor: context.colors.border,
              ),
            ),
          ),
          if (widget.visibleCount > 1)
            for (var column = start; column < end; column++)
              Positioned(
                left: x(column),
                top: 0,
                width: widget.cardWidth,
                height: _kHeaderHeight,
                child: Center(
                  child: Text(
                    widget.columnLabel(column),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: context.colors.textSecondary,
                    ),
                  ),
                ),
              ),
          for (final g in groups)
            _positioned(
              g,
              x(0),
              y(g.center) - heightOf(g) / 2,
              widget.groupCard(g.index),
            ),
          for (final b in byes)
            _positioned(
              b,
              x(b.column),
              y(b.center) - heightOf(b) / 2,
              widget.byeCard(b),
            ),
          for (final n in nodes)
            _positioned(
              n,
              x(n.column),
              y(n.center) - heightOf(n) / 2,
              widget.matchCard(n),
            ),
        ],
      ),
    );
  }
}

/// Reports its child's height after layout and whenever it changes.
class _Measured extends StatefulWidget {
  const _Measured({required this.onSize, required this.child});

  final ValueChanged<double> onSize;
  final Widget child;

  @override
  State<_Measured> createState() => _MeasuredState();
}

class _MeasuredState extends State<_Measured> {
  @override
  void initState() {
    super.initState();
    _report();
  }

  @override
  void didUpdateWidget(_Measured oldWidget) {
    super.didUpdateWidget(oldWidget);
    _report();
  }

  void _report() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final size = context.size;
      if (size != null) widget.onSize(size.height);
    });
  }

  @override
  Widget build(BuildContext context) =>
      NotificationListener<SizeChangedLayoutNotification>(
        onNotification: (_) {
          _report();
          return false;
        },
        child: SizeChangedLayoutNotifier(child: widget.child),
      );
}
