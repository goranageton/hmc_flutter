import 'dart:ui' as ui;

class TechnicianSpriteSet {
  TechnicianSpriteSet({
    required this.down,
    required this.up,
    required this.right,
    required this.left,
    required this.clean,
    required this.pack,
    required this.computer,
  });

  final List<ui.Image> down; // 3 frames: idle, step1, step2
  final List<ui.Image> up;
  final List<ui.Image> right;
  final List<ui.Image> left;
  final List<ui.Image> clean; // 2 frames
  final List<ui.Image> pack;
  final List<ui.Image> computer;

  static const _ink = ui.Color(0xFF10141F);
  static const _hairHi = ui.Color(0xFF7B4F34);
  static const _hairMid = ui.Color(0xFF583724);
  static const _hairDark = ui.Color(0xFF362014);
  static const _skinHi = ui.Color(0xFFF8BE87);
  static const _skinMid = ui.Color(0xFFE99C65);
  static const _skinWarm = ui.Color(0xFFD47C48);
  static const _skinShadow = ui.Color(0xFFB05C34);
  static const _beardHi = ui.Color(0xFF6B452D);
  static const _beardMid = ui.Color(0xFF4F311F);
  static const _beardDark = ui.Color(0xFF301C11);
  static const _glasses = ui.Color(0xFF0E131E);
  static const _eyeWhite = ui.Color(0xFFFFFFFF);
  static const _shirtHi = ui.Color(0xFF3974BF);
  static const _shirtMid = ui.Color(0xFF24538E);
  static const _shirtDark = ui.Color(0xFF173863);
  static const _shirtDeep = ui.Color(0xFF102747);
  static const _pantsHi = ui.Color(0xFF424756);
  static const _pantsMid = ui.Color(0xFF2B2F3A);
  static const _pantsDark = ui.Color(0xFF1B1E26);
  static const _shoeDark = ui.Color(0xFF12151C);
  static const _shoeSole = ui.Color(0xFF4B5563);

  static Future<TechnicianSpriteSet> generate() async {
    final down = [
      await _renderFront(0),
      await _renderFront(1),
      await _renderFront(2),
    ];
    final up = [
      await _renderBack(0),
      await _renderBack(1),
      await _renderBack(2),
    ];
    final right = [
      await _renderRight(0),
      await _renderRight(1),
      await _renderRight(2),
    ];
    final left = [
      await _flipHorizontal(right[0]),
      await _flipHorizontal(right[1]),
      await _flipHorizontal(right[2]),
    ];
    final clean = [
      await _renderAction('clean', 0),
      await _renderAction('clean', 1),
    ];
    final pack = [
      await _renderAction('pack', 0),
      await _renderAction('pack', 1),
    ];
    final computer = [
      await _renderAction('computer', 0),
      await _renderAction('computer', 1),
    ];

    return TechnicianSpriteSet(
      down: down,
      up: up,
      right: right,
      left: left,
      clean: clean,
      pack: pack,
      computer: computer,
    );
  }

  static void _px(
    ui.Canvas canvas,
    double x,
    double y,
    double w,
    double h,
    ui.Color color,
  ) {
    canvas.drawRect(
      ui.Rect.fromLTWH(x, y, w, h),
      ui.Paint()..color = color,
    );
  }

  static void _rrect(
    ui.Canvas canvas,
    double x,
    double y,
    double w,
    double h,
    double r,
    ui.Color fill, [
    ui.Color? stroke,
    double lineWidth = 2.0,
  ]) {
    final rr = ui.RRect.fromRectAndRadius(
      ui.Rect.fromLTWH(x, y, w, h),
      ui.Radius.circular(r),
    );
    canvas.drawRRect(rr, ui.Paint()..color = fill);
    if (stroke != null) {
      canvas.drawRRect(
        rr,
        ui.Paint()
          ..color = stroke
          ..style = ui.PaintingStyle.stroke
          ..strokeWidth = lineWidth,
      );
    }
  }

  static Future<ui.Image> _record(void Function(ui.Canvas) draw) async {
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder, const ui.Rect.fromLTWH(0, 0, 64, 78));
    draw(canvas);
    final pic = recorder.endRecording();
    return pic.toImage(64, 78);
  }

  static Future<ui.Image> _flipHorizontal(ui.Image src) async {
    return _record((canvas) {
      canvas.translate(64, 0);
      canvas.scale(-1, 1);
      canvas.drawImage(src, ui.Offset.zero, ui.Paint());
    });
  }

  static void _paintFront(ui.Canvas c, int step) {
    final bob = step == 0 ? 0.0 : 2.0;
    final leftLift = step == 1 ? -4.0 : 0.0;
    final rightLift = step == 2 ? -4.0 : 0.0;

    _rrect(c, 14, 68, 36, 8, 4, const ui.Color(0x61080E1A));

    // Legs
    _rrect(c, 18, 52 + leftLift, 13, 18, 3, _pantsMid, _ink, 2.5);
    _px(c, 20, 54 + leftLift, 4, 12, _pantsHi);
    _px(c, 27, 54 + leftLift, 2, 12, _pantsDark);
    _rrect(c, 16, 65 + leftLift, 15, 7, 3, _shoeDark, _ink, 2);
    _px(c, 18, 69 + leftLift, 11, 2, _shoeSole);

    _rrect(c, 33, 52 + rightLift, 13, 18, 3, _pantsDark, _ink, 2.5);
    _px(c, 35, 54 + rightLift, 4, 12, _pantsMid);
    _rrect(c, 33, 65 + rightLift, 15, 7, 3, _shoeDark, _ink, 2);
    _px(c, 35, 69 + rightLift, 11, 2, _shoeSole);

    // Waistband
    _rrect(c, 18, 49 + bob, 28, 6, 2, _pantsDark, _ink, 2);

    // Arms
    final lArmY = step == 2 ? -2.0 : (step == 1 ? 2.0 : 0.0);
    final rArmY = step == 1 ? -2.0 : (step == 2 ? 2.0 : 0.0);
    _rrect(c, 9, 32 + bob + lArmY, 10, 12, 4, _shirtMid, _ink, 2.5);
    _px(c, 11, 34 + bob + lArmY, 4, 6, _shirtHi);
    _rrect(c, 9, 42 + bob + lArmY, 9, 13, 4, _skinMid, _ink, 2.5);
    _px(c, 11, 44 + bob + lArmY, 3, 8, _skinHi);

    _rrect(c, 45, 32 + bob + rArmY, 10, 12, 4, _shirtDark, _ink, 2.5);
    _px(c, 47, 34 + bob + rArmY, 4, 6, _shirtMid);
    _rrect(c, 46, 42 + bob + rArmY, 9, 13, 4, _skinWarm, _ink, 2.5);
    _px(c, 48, 44 + bob + rArmY, 3, 8, _skinMid);

    // Blue t-shirt
    _rrect(c, 16, 30 + bob, 32, 22, 6, _shirtMid, _ink, 2.5);
    _rrect(c, 19, 33 + bob, 26, 7, 3, _shirtHi);
    _px(c, 18, 46 + bob, 28, 4, _shirtDark);
    _rrect(c, 25, 29 + bob, 14, 6, 3, _shirtDeep, _ink, 2);
    _rrect(c, 27, 28 + bob, 10, 4, 2, _skinWarm);

    // Ears
    _rrect(c, 13, 16 + bob, 6, 9, 3, _skinWarm, _ink, 2);
    _px(c, 15, 18 + bob, 2, 4, _skinShadow);
    _rrect(c, 45, 16 + bob, 6, 9, 3, _skinWarm, _ink, 2);
    _px(c, 47, 18 + bob, 2, 4, _skinShadow);

    // Head
    _rrect(c, 16, 4 + bob, 32, 28, 10, _skinMid, _ink, 2.5);
    _rrect(c, 20, 9 + bob, 24, 9, 4, _skinHi);
    _px(c, 18, 18 + bob, 3, 6, _skinWarm);
    _px(c, 43, 18 + bob, 3, 6, _skinWarm);

    // Hair
    _rrect(c, 16, 3 + bob, 32, 9, 6, _hairMid, _ink, 2.5);
    _rrect(c, 21, 5 + bob, 20, 4, 2, _hairHi);
    _px(c, 16, 10 + bob, 4, 7, _hairDark);
    _px(c, 44, 10 + bob, 4, 7, _hairDark);
    _rrect(c, 21, 8 + bob, 22, 5, 3, _skinHi);

    // Eyebrows
    _px(c, 20, 13 + bob, 8, 2, _hairDark);
    _px(c, 36, 13 + bob, 8, 2, _hairDark);

    // Glasses
    _rrect(c, 18, 15 + bob, 13, 9, 2, _glasses);
    _rrect(c, 33, 15 + bob, 13, 9, 2, _glasses);
    _px(c, 30, 17 + bob, 4, 3, _glasses);
    _px(c, 16, 17 + bob, 3, 2, _glasses);
    _px(c, 45, 17 + bob, 3, 2, _glasses);

    // Eyes
    _rrect(c, 20, 17 + bob, 9, 5, 1, _eyeWhite);
    _rrect(c, 35, 17 + bob, 9, 5, 1, _eyeWhite);
    _px(c, 24, 18 + bob, 3, 3, _ink);
    _px(c, 24, 18 + bob, 1, 1, const ui.Color(0xFFE0F2FE));
    _px(c, 38, 18 + bob, 3, 3, _ink);
    _px(c, 38, 18 + bob, 1, 1, const ui.Color(0xFFE0F2FE));

    // Nose
    _rrect(c, 29, 20 + bob, 6, 5, 2, _skinWarm);
    _px(c, 30, 21 + bob, 3, 2, _skinHi);

    // Beard & mustache
    _rrect(c, 16, 23 + bob, 32, 11, 6, _beardMid, _ink, 2.5);
    _rrect(c, 19, 28 + bob, 26, 5, 3, _beardDark);
    _rrect(c, 23, 24 + bob, 18, 4, 2, _beardHi);
    _px(c, 27, 27 + bob, 10, 2, _skinShadow);
    _px(c, 28, 27 + bob, 8, 1, _skinWarm);
  }

  static Future<ui.Image> _renderFront(int step) =>
      _record((c) => _paintFront(c, step));

  static Future<ui.Image> _renderBack(int step) => _record((c) {
        final bob = step == 0 ? 0.0 : 2.0;
        final leftLift = step == 1 ? -4.0 : 0.0;
        final rightLift = step == 2 ? -4.0 : 0.0;

        _rrect(c, 14, 68, 36, 8, 4, const ui.Color(0x61080E1A));

        _rrect(c, 18, 52 + leftLift, 13, 18, 3, _pantsMid, _ink, 2.5);
        _rrect(c, 16, 65 + leftLift, 15, 7, 3, _shoeDark, _ink, 2);
        _rrect(c, 33, 52 + rightLift, 13, 18, 3, _pantsDark, _ink, 2.5);
        _rrect(c, 33, 65 + rightLift, 15, 7, 3, _shoeDark, _ink, 2);

        final lArmY = step == 2 ? -2.0 : (step == 1 ? 2.0 : 0.0);
        final rArmY = step == 1 ? -2.0 : (step == 2 ? 2.0 : 0.0);
        _rrect(c, 9, 32 + bob + lArmY, 10, 12, 4, _shirtMid, _ink, 2.5);
        _rrect(c, 9, 42 + bob + lArmY, 9, 13, 4, _skinWarm, _ink, 2.5);
        _rrect(c, 45, 32 + bob + rArmY, 10, 12, 4, _shirtDark, _ink, 2.5);
        _rrect(c, 46, 42 + bob + rArmY, 9, 13, 4, _skinShadow, _ink, 2.5);

        _rrect(c, 16, 30 + bob, 32, 23, 6, _shirtMid, _ink, 2.5);
        _rrect(c, 20, 33 + bob, 24, 7, 3, _shirtHi);
        _px(c, 18, 47 + bob, 28, 4, _shirtDark);

        _rrect(c, 25, 26 + bob, 14, 7, 3, _skinWarm, _ink, 2);
        _rrect(c, 13, 16 + bob, 6, 8, 3, _skinWarm, _ink, 2);
        _rrect(c, 45, 16 + bob, 6, 8, 3, _skinWarm, _ink, 2);

        _rrect(c, 16, 4 + bob, 32, 26, 10, _hairMid, _ink, 2.5);
        _rrect(c, 21, 6 + bob, 22, 8, 4, _hairHi);
        _rrect(c, 18, 22 + bob, 28, 7, 3, _hairDark);
      });

  static Future<ui.Image> _renderRight(int step) => _record((c) {
        final bob = step == 0 ? 0.0 : 2.0;

        _rrect(c, 16, 68, 32, 8, 4, const ui.Color(0x61080E1A));

        if (step == 0) {
          _rrect(c, 23, 51, 16, 19, 4, _pantsMid, _ink, 2.5);
          _px(c, 26, 53, 5, 13, _pantsHi);
          _rrect(c, 22, 65, 22, 7, 3, _shoeDark, _ink, 2);
          _px(c, 24, 69, 18, 2, _shoeSole);
        } else if (step == 1) {
          _rrect(c, 16, 52, 13, 17, 4, _pantsDark, _ink, 2.5);
          _rrect(c, 13, 64, 17, 7, 3, _shoeDark, _ink, 2);
          _rrect(c, 32, 51, 14, 18, 4, _pantsMid, _ink, 2.5);
          _px(c, 35, 53, 4, 12, _pantsHi);
          _rrect(c, 33, 65, 19, 7, 3, _shoeDark, _ink, 2);
          _px(c, 35, 69, 15, 2, _shoeSole);
        } else {
          _rrect(c, 30, 52, 13, 17, 4, _pantsDark, _ink, 2.5);
          _rrect(c, 30, 64, 18, 7, 3, _shoeDark, _ink, 2);
          _rrect(c, 18, 51, 14, 18, 4, _pantsMid, _ink, 2.5);
          _px(c, 21, 53, 4, 12, _pantsHi);
          _rrect(c, 17, 65, 19, 7, 3, _shoeDark, _ink, 2);
          _px(c, 19, 69, 15, 2, _shoeSole);
        }

        _rrect(c, 19, 30 + bob, 26, 23, 6, _shirtMid, _ink, 2.5);
        _rrect(c, 22, 33 + bob, 19, 7, 3, _shirtHi);
        _px(c, 21, 47 + bob, 22, 4, _shirtDark);

        final armOx = step == 1 ? 5.0 : (step == 2 ? -5.0 : 0.0);
        _rrect(c, 26 + armOx, 33 + bob, 11, 11, 4, _shirtHi, _ink, 2.5);
        _rrect(c, 27 + armOx, 42 + bob, 10, 12, 4, _skinMid, _ink, 2.5);
        _px(c, 29 + armOx, 44 + bob, 3, 7, _skinHi);

        _rrect(c, 18, 4 + bob, 29, 28, 10, _skinMid, _ink, 2.5);
        _rrect(c, 31, 9 + bob, 13, 11, 4, _skinHi);

        _rrect(c, 17, 3 + bob, 26, 10, 6, _hairMid, _ink, 2.5);
        _rrect(c, 17, 9 + bob, 13, 16, 4, _hairDark, _ink, 2);
        _rrect(c, 22, 5 + bob, 16, 4, 2, _hairHi);

        _rrect(c, 26, 16 + bob, 6, 8, 3, _skinWarm, _ink, 2);

        _px(c, 28, 16 + bob, 14, 3, _glasses);
        _rrect(c, 37, 14 + bob, 11, 9, 2, _glasses);
        _rrect(c, 39, 16 + bob, 7, 5, 1, _eyeWhite);
        _px(c, 43, 17 + bob, 3, 3, _ink);
        _px(c, 43, 17 + bob, 1, 1, const ui.Color(0xFFE0F2FE));

        _rrect(c, 44, 19 + bob, 5, 5, 2, _skinWarm, _ink, 1.5);

        _rrect(c, 28, 23 + bob, 20, 11, 5, _beardMid, _ink, 2.5);
        _rrect(c, 30, 28 + bob, 16, 5, 3, _beardDark);
        _px(c, 36, 25 + bob, 10, 3, _beardHi);
      });

  static Future<ui.Image> _renderAction(String mode, int frame) => _record((c) {
        c.save();
        if (frame == 1) c.translate(0, 2);
        _paintFront(c, 0);
        c.restore();

        if (mode == 'clean') {
          final ox = frame == 0 ? -2.0 : 4.0;
          _rrect(c, 8 + ox, 39, 15, 10, 4, const ui.Color(0xFF38BDF8), _ink, 2);
          _px(c, 11 + ox, 41, 9, 3, const ui.Color(0xFFE0F2FE));
          _rrect(c, 42 - ox, 37, 11, 13, 3, const ui.Color(0xFF10B981), _ink, 2);
          _rrect(c, 44 - ox, 33, 7, 5, 2, const ui.Color(0xFFF8FAFC), _ink, 1.5);
        } else if (mode == 'pack') {
          final dx = frame == 0 ? -3.0 : 4.0;
          _rrect(c, 10 + dx, 39, 14, 11, 3, const ui.Color(0xFFD49A60), _ink, 2);
          _px(c, 12 + dx, 41, 10, 3, const ui.Color(0xFFF0D8B1));
          _rrect(c, 40 - dx, 36, 14, 12, 3, const ui.Color(0xFFF59E0B), _ink, 2);
          _rrect(c, 43 - dx, 38, 7, 7, 3, const ui.Color(0xFFFEF3C7), _ink, 1.5);
          _px(c, 36 - dx, 42, 6, 3, const ui.Color(0xFFFDE68A));
        } else {
          final ly = frame == 0 ? 41.0 : 45.0;
          final ry = frame == 0 ? 45.0 : 41.0;
          _rrect(c, 15, ly, 12, 8, 4, _skinHi, _ink, 2);
          _rrect(c, 37, ry, 12, 8, 4, _skinHi, _ink, 2);
        }
      });
}
