import 'dart:convert';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';

class SignatureController extends ChangeNotifier {
  final List<List<Offset>> strokes = [];
  bool get isEmpty => strokes.every((s) => s.length < 2);

  void begin(Offset p) {
    strokes.add([p]);
    notifyListeners();
  }

  void extend(Offset p) {
    if (strokes.isEmpty) return;
    strokes.last.add(p);
    notifyListeners();
  }

  void clear() {
    strokes.clear();
    notifyListeners();
  }

  /// PNG data URL, as the API expects (data:image/png;base64,...).
  Future<String> toDataUrl(Size size) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);
    _SignaturePainter(strokes).paint(canvas, size);
    final img = await recorder.endRecording().toImage(size.width.ceil(), size.height.ceil());
    final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
    return 'data:image/png;base64,${base64Encode(bytes!.buffer.asUint8List())}';
  }
}

/// Finger signature for the digital contract.
class SignaturePad extends StatelessWidget {
  const SignaturePad({super.key, required this.controller, this.height = 170});
  final SignatureController controller;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Kz.line, width: 2),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Stack(
          children: [
            GestureDetector(
              onPanStart: (d) => controller.begin(d.localPosition),
              onPanUpdate: (d) => controller.extend(d.localPosition),
              child: ListenableBuilder(
                listenable: controller,
                builder: (_, _) => CustomPaint(painter: _SignaturePainter(controller.strokes), size: Size.infinite),
              ),
            ),
            const Positioned(
              left: 12,
              bottom: 8,
              child: IgnorePointer(
                child: Text('Sign here with your finger', style: TextStyle(color: Kz.line, fontSize: 12)),
              ),
            ),
            Positioned(
              right: 4,
              top: 4,
              child: TextButton(onPressed: controller.clear, child: const Text('Clear')),
            ),
          ],
        ),
      ),
    );
  }
}

class _SignaturePainter extends CustomPainter {
  _SignaturePainter(this.strokes);
  final List<List<Offset>> strokes;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Kz.blue
      ..strokeWidth = 2.8
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    for (final s in strokes) {
      if (s.length < 2) continue;
      final path = Path()..moveTo(s.first.dx, s.first.dy);
      for (final p in s.skip(1)) {
        path.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _SignaturePainter old) => true;
}
