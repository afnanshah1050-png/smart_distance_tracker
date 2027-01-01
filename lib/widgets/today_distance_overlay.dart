import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../database/database_helper.dart';
import '../services/tracking_service.dart';
import 'units.dart';

/// Draws today's real distance over the number baked into main_card.png.
class TodayDistanceOverlay extends StatefulWidget {
  const TodayDistanceOverlay({super.key});

  @override
  State<TodayDistanceOverlay> createState() => _TodayDistanceOverlayState();
}

class _TodayDistanceOverlayState extends State<TodayDistanceOverlay> {
  double _savedKm = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    DatabaseHelper.changes.addListener(_load);
    Units.miles.addListener(_load);
    // Resets the number after midnight.
    _timer = Timer.periodic(const Duration(minutes: 1), (_) => _load());
    _load();
  }

  @override
  void dispose() {
    DatabaseHelper.changes.removeListener(_load);
    Units.miles.removeListener(_load);
    _timer?.cancel();
    super.dispose();
  }

  String get _today => DateTime.now().toIso8601String().substring(0, 10);

  Future<void> _load() async {
    final km = await DatabaseHelper.instance.distanceForDay(_today);
    if (mounted) setState(() => _savedKm = km);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, size) {
        final w = size.maxWidth;
        final h = size.maxHeight;

        return ValueListenableBuilder<Map<String, dynamic>>(
          valueListenable: TrackingService.trackingData,
          builder: (context, data, _) {
            var km = _savedKm;

            // Add the running session, which is not saved yet.
            final start = data['startTime'] as String? ?? '';
            if (data['isActive'] == true && start.startsWith(_today)) {
              km += ((data['distance'] as num?) ?? 0) / 1000;
            }

            return Stack(
              children: [
                Positioned.fill(child: CustomPaint(painter: _CoverPainter())),
                Positioned(
                  left: w * 0.072,
                  top: 0,
                  child: Baseline(
                    baseline: h * 0.586,
                    baselineType: TextBaseline.alphabetic,
                    child: SizedBox(
                      width: w * 0.53,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text.rich(
                          TextSpan(
                            text: Units.convert(km).toStringAsFixed(2),
                            children: [
                              TextSpan(
                                text: ' ${Units.label.toUpperCase()}',
                                style: TextStyle(fontSize: w * 0.092),
                              ),
                            ],
                          ),
                          textScaler: TextScaler.noScaling,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: w * 0.128,
                            fontWeight: FontWeight.w800,
                            height: 1,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

/// Hides the old "0.00 KM" with the card's own background colours.
/// Positions and colours were measured from a screenshot of main_card.png.
class _CoverPainter extends CustomPainter {
  static const _xs = [50, 62, 93, 124, 155, 186, 217, 248, 278, 308, 322];
  static const _ys = [659, 668, 736, 745];

  static const _top = [
    0xFF086DEF,
    0xFF0D6BEF,
    0xFF0D67EF,
    0xFF1363F0,
    0xFF145FEC,
    0xFF175CEB,
    0xFF1E5CEF,
    0xFF225AEF,
    0xFF2558F2,
    0xFF264FE9,
    0xFF2850EE,
  ];
  static const _bottom = [
    0xFF0274F9,
    0xFF0173F8,
    0xFF036CF9,
    0xFF0968F8,
    0xFF1262F9,
    0xFF185FF9,
    0xFF1D5CF9,
    0xFF2258F8,
    0xFF2754F7,
    0xFF2A54FA,
    0xFF2D53FA,
  ];

  @override
  void paint(Canvas canvas, Size size) {
    Offset point(int i, int j) => Offset(
      (_xs[i] - 30) / 516 * size.width,
      (_ys[j] - 531) / 331 * size.height,
    );

    Color color(int i, int j) {
      final c = Color.lerp(
        Color(_top[i]),
        Color(_bottom[i]),
        ((_ys[j] - 662) / 80).clamp(0.0, 1.0),
      )!;
      // The outer ring is transparent, so the patch has soft edges.
      final edge = i == 0 || i == _xs.length - 1 || j == 0 || j == 3;
      return edge ? c.withValues(alpha: 0) : c;
    }

    final points = <Offset>[];
    final colors = <Color>[];

    for (var i = 0; i < _xs.length - 1; i++) {
      for (var j = 0; j < _ys.length - 1; j++) {
        for (final (a, b) in [(0, 0), (1, 0), (0, 1), (1, 0), (1, 1), (0, 1)]) {
          points.add(point(i + a, j + b));
          colors.add(color(i + a, j + b));
        }
      }
    }

    canvas.drawVertices(
      ui.Vertices(VertexMode.triangles, points, colors: colors),
      BlendMode.dst,
      Paint(),
    );
  }

  @override
  bool shouldRepaint(_CoverPainter oldDelegate) => false;
}
