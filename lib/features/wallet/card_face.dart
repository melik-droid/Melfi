import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../design/design.dart';
import '../payments/due_widgets.dart';

/// One of the card colours the user can pick. The label is for screen
/// readers only: the form shows the colour.
class CardSkin {
  const CardSkin({
    required this.label,
    required this.stops,
    required this.positions,
    required this.fg,
    required this.line,
    required this.edge,
  });

  final String label;
  final List<Color> stops;
  final List<double> positions;
  final Color fg;
  final Color line;
  final Color edge;
}

const List<CardSkin> cardSkins = [
  CardSkin(
    label: 'Siyah',
    stops: [Color(0xFF2B2D34), Color(0xFF121317), Color(0xFF1E2026)],
    positions: [0, 0.58, 1],
    fg: Color(0xFFFFFFFF),
    line: Color(0x29FFFFFF),
    edge: Color(0xFF34363E),
  ),
  CardSkin(
    label: 'Kobalt',
    stops: [Color(0xFF416FEA), Color(0xFF2D5BE3), Color(0xFF1C3FA8)],
    positions: [0, 0.45, 1],
    fg: Color(0xFFFFFFFF),
    line: Color(0x33FFFFFF),
    edge: Color(0xFF2A4FC4),
  ),
  CardSkin(
    label: 'Gümüş',
    stops: [Color(0xFFF4F5F7), Color(0xFFD8DBE2), Color(0xFFE9EBEF)],
    positions: [0, 0.55, 1],
    fg: Color(0xFF16171B),
    line: Color(0x2116171B),
    edge: Color(0xFFC9CCD4),
  ),
  CardSkin(
    label: 'Orman',
    stops: [Color(0xFF2A6355), Color(0xFF163D34), Color(0xFF215145)],
    positions: [0, 0.6, 1],
    fg: Color(0xFFFFFFFF),
    line: Color(0x2BFFFFFF),
    edge: Color(0xFF2A5A4E),
  ),
  CardSkin(
    label: 'Mürdüm',
    stops: [Color(0xFF6A3A5C), Color(0xFF3D1F35), Color(0xFF552D49)],
    positions: [0, 0.6, 1],
    fg: Color(0xFFFFFFFF),
    line: Color(0x2BFFFFFF),
    edge: Color(0xFF613855),
  ),
  CardSkin(
    label: 'Kum',
    stops: [Color(0xFFEFE5D1), Color(0xFFD6C5A4), Color(0xFFE6D9BF)],
    positions: [0, 0.55, 1],
    fg: Color(0xFF231D12),
    line: Color(0x24231D12),
    edge: Color(0xFFCBB995),
  ),
  // Added 2026-12-05. The first four are general; the rest borrow the
  // colours Turkish banks are known for, without names or logos.
  CardSkin(
    label: 'Bordo',
    stops: [Color(0xFF8A2234), Color(0xFF6B1422), Color(0xFF7D1C2C)],
    positions: [0, 0.6, 1],
    fg: Color(0xFFFFFFFF),
    line: Color(0x2BFFFFFF),
    edge: Color(0xFF7A1D2D),
  ),
  CardSkin(
    label: 'Gül',
    stops: [Color(0xFFF6CBD5), Color(0xFFE79AAE), Color(0xFFF0B6C4)],
    positions: [0, 0.55, 1],
    fg: Color(0xFF2B1018),
    line: Color(0x262B1018),
    edge: Color(0xFFDC8DA2),
  ),
  CardSkin(
    label: 'Grafit',
    stops: [Color(0xFF4A5160), Color(0xFF353B47), Color(0xFF424855)],
    positions: [0, 0.58, 1],
    fg: Color(0xFFFFFFFF),
    line: Color(0x29FFFFFF),
    edge: Color(0xFF4A505D),
  ),
  CardSkin(
    label: 'Altın',
    stops: [Color(0xFFEBDBA6), Color(0xFFCDB06A), Color(0xFFE0C987)],
    positions: [0, 0.55, 1],
    fg: Color(0xFF2A2310),
    line: Color(0x262A2310),
    edge: Color(0xFFC2A45C),
  ),
  CardSkin(
    label: 'Kırmızı',
    stops: [Color(0xFFE8202B), Color(0xFFC8101C), Color(0xFFA30C16)],
    positions: [0, 0.5, 1],
    fg: Color(0xFFFFFFFF),
    line: Color(0x33FFFFFF),
    edge: Color(0xFFB80E1A),
  ),
  CardSkin(
    label: 'Mavi',
    stops: [Color(0xFF1A5BB0), Color(0xFF0A4594), Color(0xFF06336F)],
    positions: [0, 0.5, 1],
    fg: Color(0xFFFFFFFF),
    line: Color(0x33FFFFFF),
    edge: Color(0xFF0B3F86),
  ),
  CardSkin(
    label: 'Lacivert',
    stops: [Color(0xFF1C3F78), Color(0xFF0D2B5C), Color(0xFF081E45)],
    positions: [0, 0.55, 1],
    fg: Color(0xFFFFFFFF),
    line: Color(0x2BFFFFFF),
    edge: Color(0xFF16346A),
  ),
  CardSkin(
    label: 'Açık mavi',
    stops: [Color(0xFF3A93DC), Color(0xFF1773C2), Color(0xFF0E5A9C)],
    positions: [0, 0.5, 1],
    fg: Color(0xFFFFFFFF),
    line: Color(0x33FFFFFF),
    edge: Color(0xFF1468AE),
  ),
  CardSkin(
    label: 'Yeşil',
    stops: [Color(0xFF1E9E62), Color(0xFF00844A), Color(0xFF00683A)],
    positions: [0, 0.5, 1],
    fg: Color(0xFFFFFFFF),
    line: Color(0x33FFFFFF),
    edge: Color(0xFF007942),
  ),
  CardSkin(
    label: 'Açık yeşil',
    stops: [Color(0xFF8ED084), Color(0xFF5AAE4F), Color(0xFF7CC271)],
    positions: [0, 0.55, 1],
    fg: Color(0xFF10240E),
    line: Color(0x2610240E),
    edge: Color(0xFF52A047),
  ),
  CardSkin(
    label: 'Sarı',
    stops: [Color(0xFFFFD84F), Color(0xFFF9B800), Color(0xFFFFCB2E)],
    positions: [0, 0.55, 1],
    fg: Color(0xFF1C1600),
    line: Color(0x291C1600),
    edge: Color(0xFFE5A800),
  ),
  CardSkin(
    label: 'Turuncu',
    stops: [Color(0xFFFF8A3D), Color(0xFFFF6200), Color(0xFFFF7A22)],
    positions: [0, 0.55, 1],
    fg: Color(0xFF2A1100),
    line: Color(0x292A1100),
    edge: Color(0xFFEB5A00),
  ),
  CardSkin(
    label: 'Erik',
    stops: [Color(0xFF7A1F5C), Color(0xFF5E1048), Color(0xFF470A36)],
    positions: [0, 0.5, 1],
    fg: Color(0xFFFFFFFF),
    line: Color(0x2BFFFFFF),
    edge: Color(0xFF661552),
  ),
  CardSkin(
    label: 'Mor',
    stops: [Color(0xFF7A4BC4), Color(0xFF5F33A8), Color(0xFF4A2687)],
    positions: [0, 0.5, 1],
    fg: Color(0xFFFFFFFF),
    line: Color(0x33FFFFFF),
    edge: Color(0xFF5730A0),
  ),
  CardSkin(
    label: 'Turkuaz',
    stops: [Color(0xFF14A08E), Color(0xFF007A6B), Color(0xFF006356)],
    positions: [0, 0.5, 1],
    fg: Color(0xFFFFFFFF),
    line: Color(0x33FFFFFF),
    edge: Color(0xFF007062),
  ),
];

/// The colour stored as [theme]; an index the app does not know is the first.
CardSkin skinOf(int theme) =>
    theme >= 0 && theme < cardSkins.length ? cardSkins[theme] : cardSkins.first;

/// The line patterns, in the order they are stored. The labels are for
/// screen readers only.
const cardPatternLabels = [
  'Yaylar',
  'Çaprazlar',
  'Dalgalar',
  'Noktalar',
  'Çizgiler',
  'Kareler',
  'Kıvrımlar',
  'Halkalar',
  'Zikzak',
  'Düz',
];

/// What a card face shows, already formatted.
class CardFaceData {
  const CardFaceData({
    required this.name,
    required this.bank,
    this.last4,
    required this.theme,
    required this.art,
    required this.debtText,
    required this.debtLabel,
    required this.leftText,
    this.dueText,
    this.isDefault = false,
    this.chip,
  });

  final String name;
  final String bank;
  final String? last4;
  final int theme;
  final int art;
  final String debtText;
  final String debtLabel;
  final String leftText;
  final String? dueText;
  final bool isDefault;

  /// A payment warning shown between the name and the debt.
  final String? chip;
}

/// A bank-card-like face, drawn at 350×221 and scaled to [width].
class CardFace extends StatelessWidget {
  const CardFace({
    super.key,
    required this.data,
    this.width = 350,
    this.elevation = 1.0,
  });

  static const designSize = Size(350, 221);

  final CardFaceData data;
  final double width;

  /// Relative elevation (`0.0` resting/background, `1.0` standard, `1.2` focused).
  final double elevation;

  @override
  Widget build(BuildContext context) {
    final skin = skinOf(data.theme);
    final base = Theme.of(context).textTheme.bodyMedium!.copyWith(
      color: skin.fg,
      height: 1.25,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    TextStyle style(double size, {FontWeight? weight, double opacity = 1}) =>
        base.copyWith(
          fontSize: size,
          fontWeight: weight,
          letterSpacing: size >= 18 ? -0.36 : null,
          color: skin.fg.withValues(alpha: opacity),
        );
    Widget amount(String text, TextStyle s, {TextAlign? align}) => FittedBox(
      fit: BoxFit.scaleDown,
      alignment: AlignmentDirectional.centerEnd,
      child: Text(text, style: s, maxLines: 1),
    );
    Widget line(String text, TextStyle s, {TextAlign? align}) => Text(
      text,
      style: s,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: align,
    );

    final face = Container(
      width: designSize.width,
      height: designSize.height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(Radii.hero),
        border: Border.all(color: skin.edge),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: skin.stops,
          stops: skin.positions,
        ),
        boxShadow: [
          BoxShadow(
            color: Color.fromRGBO(
              14,
              15,
              18,
              (0.24 + 0.31 * elevation).clamp(0.18, 0.62),
            ),
            offset: Offset(0, 6 + 8 * elevation),
            blurRadius: 12 + 12 * elevation,
            spreadRadius: -10 - 6 * elevation,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(Radii.hero - 1),
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.3,
          child: Stack(
            children: [
              Positioned.fill(
                child: CustomPaint(
                  key: const Key('cardPattern'),
                  painter: CardPatternPainter(
                    pattern: data.art,
                    color: skin.line,
                  ),
                ),
              ),
              Positioned(
                left: 20,
                right: 20,
                top: 14,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          line(data.name, style(18, weight: FontWeight.w600)),
                          line(
                            data.isDefault
                                ? '${data.bank} · Varsayılan'
                                : data.bank,
                            style(12, opacity: 0.74),
                          ),
                        ],
                      ),
                    ),
                    if (data.chip != null) ...[
                      const SizedBox(width: 8),
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: DueChip(data.chip!),
                      ),
                    ],
                    const SizedBox(width: 12),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 140),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          // Amounts shrink rather than lose digits.
                          amount(
                            data.debtText,
                            style(18, weight: FontWeight.w600),
                            align: TextAlign.end,
                          ),
                          line(
                            data.debtLabel,
                            style(12, opacity: 0.74),
                            align: TextAlign.end,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const Positioned(
                left: 20,
                top: 82,
                child: CustomPaint(size: Size(46, 35), painter: _ChipPainter()),
              ),
              Positioned(
                left: 76,
                top: 88,
                child: Icon(
                  Lu.nfc,
                  size: 24,
                  color: skin.fg.withValues(alpha: 0.8),
                ),
              ),
              if (data.last4 != null)
                Positioned(
                  left: 20,
                  right: 20,
                  bottom: 48,
                  child: line(
                    '•••• •••• •••• ${data.last4}',
                    style(17)
                        .copyWith(fontFamily: 'GeistMono', letterSpacing: 1.7),
                  ),
                ),
              Positioned(
                left: 20,
                right: 20,
                bottom: 16,
                child: Row(
                  children: [
                    Expanded(
                      child: line(data.dueText ?? '', style(11, opacity: 0.8)),
                    ),
                    const SizedBox(width: 12),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 170),
                      child: amount(
                        data.leftText,
                        style(12, weight: FontWeight.w600),
                        align: TextAlign.end,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );

    return Semantics(
      container: true,
      label: [
        '${data.name} kartı',
        '${data.debtLabel} ${data.debtText}',
        ?data.chip,
      ].join(', '),
      child: ExcludeSemantics(
        child: SizedBox(
          width: width,
          height: width * designSize.height / designSize.width,
          child: FittedBox(child: face),
        ),
      ),
    );
  }
}

/// The contact chip.
class _ChipPainter extends CustomPainter {
  const _ChipPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final body = RRect.fromRectAndRadius(
      const Rect.fromLTWH(0.5, 0.5, 45, 34),
      const Radius.circular(6.5),
    );
    canvas.drawRRect(body, Paint()..color = const Color(0xFFD9BE7E));
    canvas.drawRRect(
      body,
      Paint()
        ..color = const Color(0xFFB59653)
        ..style = PaintingStyle.stroke,
    );
    final contacts = Path()
      ..moveTo(0, 12)
      ..lineTo(14, 12)
      ..cubicTo(17, 12, 18, 14, 18, 16)
      ..lineTo(18, 19)
      ..cubicTo(18, 21, 17, 23, 14, 23)
      ..lineTo(0, 23)
      ..moveTo(46, 12)
      ..lineTo(32, 12)
      ..cubicTo(29, 12, 28, 14, 28, 16)
      ..lineTo(28, 19)
      ..cubicTo(28, 21, 29, 23, 32, 23)
      ..lineTo(46, 23)
      ..moveTo(18, 17)
      ..lineTo(28, 17)
      ..moveTo(23, 0)
      ..lineTo(23, 11)
      ..cubicTo(23, 13, 21, 14, 18, 14)
      ..moveTo(23, 35)
      ..lineTo(23, 24)
      ..cubicTo(23, 22, 25, 21, 28, 21);
    canvas.drawPath(
      contacts,
      Paint()
        ..color = const Color(0xFF9C7F41)
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(_ChipPainter oldDelegate) => false;
}

/// The thin line pattern of a card face, drawn in the face's own
/// coordinates and scaled to [size]. In a small preview the lines keep about
/// one pixel. An index the app does not know draws the first pattern.
class CardPatternPainter extends CustomPainter {
  const CardPatternPainter({required this.pattern, required this.color});

  final int pattern;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final known = pattern >= 0 && pattern < cardPatternLabels.length;
    final kind = known ? pattern : 0;
    if (kind == 9) return; // Düz
    final scale = size.width / CardFace.designSize.width;
    canvas.scale(scale);
    final w = CardFace.designSize.width, h = CardFace.designSize.height;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.25, 1 / scale);
    switch (kind) {
      case 0: // Yaylar
        for (final r in [40.0, 70.0, 100.0, 130.0, 160.0]) {
          canvas.drawCircle(const Offset(350, 150), r, paint);
        }
      case 1: // Çaprazlar
        for (var k = 0; k < 6; k++) {
          canvas.drawLine(
            Offset(140 + 30.0 * k, 230),
            Offset(270 + 30.0 * k, -10),
            paint,
          );
        }
      case 2: // Dalgalar
        for (var k = 0; k < 4; k++) {
          final o = 20.0 * k;
          canvas.drawPath(
            Path()
              ..moveTo(-5, 140 + o)
              ..cubicTo(80, 95 + o, 160, 190 + o, 240, 145 + o)
              ..cubicTo(320, 100 + o, 340, 105 + o, 360, 120 + o),
            paint,
          );
        }
      case 3: // Noktalar
        final dot = Paint()..color = color;
        final r = math.max(1.6, 1.2 / scale);
        for (var x = 196.0; x < w; x += 18) {
          for (var y = 18.0; y < h; y += 18) {
            canvas.drawCircle(Offset(x, y), r, dot);
          }
        }
      case 4: // Çizgiler
        for (var y = 128.0; y < h; y += 12) {
          canvas.drawLine(Offset(0, y), Offset(w, y), paint);
        }
      case 5: // Kareler
        for (final half in [22.0, 46.0, 70.0, 94.0, 118.0]) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCircle(center: const Offset(320, 52), radius: half),
              Radius.circular(half / 5),
            ),
            paint,
          );
        }
      case 6: // Kıvrımlar
        for (var k = 1; k <= 5; k++) {
          final path = Path();
          for (var i = 0; i <= 72; i++) {
            final a = i / 72 * 2 * math.pi;
            final r = 22.0 * k * (1 + 0.12 * math.sin(3 * a + k));
            final p = Offset(
              290 + 1.35 * r * math.cos(a),
              175 + r * math.sin(a),
            );
            i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
          }
          canvas.drawPath(path..close(), paint);
        }
      case 7: // Halkalar
        canvas.drawCircle(const Offset(270, 30), 150, paint);
        canvas.drawCircle(const Offset(390, 230), 130, paint);
      case 8: // Zikzak
        for (var k = 0; k < 4; k++) {
          final y = 150.0 + 18 * k;
          final path = Path()..moveTo(-12, y);
          for (var x = -12.0, up = true; x < w + 12; up = !up) {
            x += 18;
            path.lineTo(x, up ? y - 10 : y);
          }
          canvas.drawPath(path, paint);
        }
      default:
        break;
    }
  }

  @override
  bool shouldRepaint(CardPatternPainter old) =>
      old.pattern != pattern || old.color != color;
}
