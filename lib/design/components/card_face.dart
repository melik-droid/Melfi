import 'package:material_ui/material_ui.dart';

import 'money_text.dart';

const List<String> _trShortMonths = [
  'Oca',
  'Şub',
  'Mar',
  'Nis',
  'May',
  'Haz',
  'Tem',
  'Ağu',
  'Eyl',
  'Eki',
  'Kas',
  'Ara',
];

class CardFace extends StatelessWidget {
  const CardFace({
    super.key,
    required this.width,
    required this.color,
    required this.bank,
    required this.name,
    required this.last4,
    required this.debtKurus,
    required this.dueDate,
    this.footer,
  });

  static const double _aspectRatio = 1.586;
  static const double _baseWidth = 350;
  static const Color _darkInk = Color(0xFF0E0E12);
  static const Color _chipStart = Color(0xFFE9D9A6);
  static const Color _chipEnd = Color(0xFFB99B57);

  final double width;
  final Color color;
  final String bank;
  final String name;
  final String last4;
  final int debtKurus;
  final DateTime dueDate;
  final String? footer;

  String _formatDueDate(DateTime date) =>
      'Son ödeme ${date.day} ${_trShortMonths[date.month - 1]}';

  @override
  Widget build(BuildContext context) {
    final scale = width / _baseWidth;
    final height = width / _aspectRatio;
    final fg = color.computeLuminance() > 0.5 ? _darkInk : Colors.white;
    final fgMuted = fg.withValues(alpha: 0.7);
    final footerText = footer ?? _formatDueDate(dueDate);

    return SizedBox(
      width: width,
      height: height,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(18 * scale),
          boxShadow: [
            BoxShadow(
              color: const Color.fromRGBO(14, 14, 18, 0.35),
              offset: Offset(0, 10 * scale),
              blurRadius: 24 * scale,
              spreadRadius: -8 * scale,
            ),
          ],
        ),
        child: Padding(
          padding: EdgeInsets.all(20 * scale),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          bank,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15 * scale,
                            fontWeight: FontWeight.w600,
                            color: fg,
                            height: 1.2,
                          ),
                        ),
                        SizedBox(height: 2 * scale),
                        Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12 * scale,
                            color: fgMuted,
                            height: 1.2,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(width: 12 * scale),
                  _CardChip(scale: scale),
                ],
              ),
              const Spacer(),
              Text(
                'Borç',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11 * scale,
                  color: fgMuted,
                  height: 1.2,
                ),
              ),
              SizedBox(height: 2 * scale),
              SizedBox(
                width: double.infinity,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: MoneyText(
                    debtKurus,
                    wholeOnly: true,
                    size: 28 * scale,
                    weight: FontWeight.w600,
                    color: fg,
                  ),
                ),
              ),
              SizedBox(height: 12 * scale),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    flex: 2,
                    child: Text(
                      '•••• $last4',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12 * scale,
                        color: fgMuted,
                        height: 1.2,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  SizedBox(width: 8 * scale),
                  Flexible(
                    flex: 3,
                    child: Text(
                      footerText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        fontSize: 12 * scale,
                        color: fgMuted,
                        height: 1.2,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CardChip extends StatelessWidget {
  const _CardChip({required this.scale});

  final double scale;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 38 * scale,
      height: 28 * scale,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(6 * scale),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [CardFace._chipStart, CardFace._chipEnd],
          ),
        ),
      ),
    );
  }
}
