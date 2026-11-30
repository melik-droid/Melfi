import 'package:material_ui/material_ui.dart';

import '../../design/design.dart';
import '../payments/due_widgets.dart';

/// One of the six card colours the user can pick.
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
    final skin = cardSkins[data.theme.clamp(0, cardSkins.length - 1)];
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
                  painter: _ArtPainter(art: data.art, color: skin.line),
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

/// The thin line pattern: arcs, diagonals or waves.
class _ArtPainter extends CustomPainter {
  const _ArtPainter({required this.art, required this.color});

  final int art;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.25;
    switch (art % 3) {
      case 0:
        for (final r in [40.0, 70.0, 100.0, 130.0, 160.0]) {
          canvas.drawCircle(const Offset(350, 150), r, paint);
        }
      case 1:
        for (var k = 0; k < 6; k++) {
          canvas.drawLine(
            Offset(140 + 30.0 * k, 230),
            Offset(270 + 30.0 * k, -10),
            paint,
          );
        }
      default:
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
    }
  }

  @override
  bool shouldRepaint(_ArtPainter old) => old.art != art || old.color != color;
}
