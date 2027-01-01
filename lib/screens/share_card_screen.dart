import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:share_plus/share_plus.dart';

/// A picture of the journey that can be shared.
class ShareCardScreen extends StatefulWidget {
  final String mode;
  final String distance;
  final String duration;
  final String date;
  final List<LatLng> points;

  const ShareCardScreen({
    super.key,
    required this.mode,
    required this.distance,
    required this.duration,
    required this.date,
    required this.points,
  });

  @override
  State<ShareCardScreen> createState() => _ShareCardScreenState();
}

class _ShareCardScreenState extends State<ShareCardScreen> {
  final _card = GlobalKey();

  Future<void> _share() async {
    final boundary =
        _card.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 3);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();

    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile.fromData(data!.buffer.asUint8List(), mimeType: 'image/png'),
        ],
        fileNameOverrides: ['journey.png'],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const white = TextStyle(color: Colors.white);
    return Scaffold(
      appBar: AppBar(title: const Text('Share journey')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              RepaintBoundary(
                key: _card,
                child: Container(
                  width: 320,
                  padding: const EdgeInsets.all(22),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF142B68), Color(0xFF5B3BB8)],
                    ),
                  ),
                  child: Column(
                    children: [
                      Text('${widget.mode}  •  ${widget.date}', style: white),
                      if (widget.points.length > 1)
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: CustomPaint(
                            size: const Size(240, 200),
                            painter: _RoutePainter(widget.points),
                          ),
                        ),
                      Text(
                        widget.distance,
                        style: white.copyWith(
                          fontSize: 40,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      Text(widget.duration, style: white),
                      const SizedBox(height: 14),
                      const Text('Smart Distance', style: white),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              ElevatedButton.icon(
                onPressed: _share,
                icon: const Icon(Icons.share_rounded),
                label: const Text('Share image'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Draws the route line without map tiles.
class _RoutePainter extends CustomPainter {
  final List<LatLng> points;

  _RoutePainter(this.points);

  @override
  void paint(Canvas canvas, Size size) {
    // Longitude degrees get narrower away from the equator.
    final shrink = cos(points.first.latitude * pi / 180);
    final xy = [
      for (final p in points) Offset(p.longitude * shrink, -p.latitude),
    ];

    var box = Rect.fromPoints(xy.first, xy.first);
    for (final p in xy) {
      box = box.expandToInclude(Rect.fromPoints(p, p));
    }
    final longest = max(box.width / size.width, box.height / size.height);
    if (longest == 0) return;

    Offset place(Offset p) =>
        (p - box.center) / longest + size.center(Offset.zero);

    final start = place(xy.first);
    final path = Path()..moveTo(start.dx, start.dy);
    for (final p in xy.skip(1)) {
      final q = place(p);
      path.lineTo(q.dx, q.dy);
    }

    canvas.drawPath(
      path,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawCircle(start, 6, Paint()..color = Colors.greenAccent);
    canvas.drawCircle(place(xy.last), 6, Paint()..color = Colors.redAccent);
  }

  @override
  bool shouldRepaint(_RoutePainter old) => old.points != points;
}
