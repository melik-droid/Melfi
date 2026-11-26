import 'package:material_ui/material_ui.dart';

import '../../core/utils/money.dart';
import '../tokens.dart';

class MoneyText extends StatelessWidget {
  const MoneyText(
    this.kurus, {
    super.key,
    this.size = 15,
    this.weight = FontWeight.w600,
    this.color,
    this.showSign = false,
    this.split = false,
    this.wholeOnly = false,
  });

  static const Duration _rollDuration = Duration(milliseconds: 450);

  final int kurus;
  final double size;
  final FontWeight weight;
  final Color? color;
  final bool showSign;
  final bool split;
  final bool wholeOnly;

  @override
  Widget build(BuildContext context) {
    final tokens = context.berrak;
    final baseStyle = TextStyle(
      fontSize: size,
      fontWeight: weight,
      color: color ?? tokens.text,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: kurus.toDouble()),
      duration: BerrakMotion.of(context, _rollDuration),
      curve: BerrakMotion.easeOut,
      builder: (context, animatedValue, _) {
        final currentKurus = animatedValue.round();
        final formatted = wholeOnly
            ? MoneyUtils.formatKurus(
                (currentKurus ~/ 100) * 100,
                showSign: showSign,
                compactDecimalsIfZero: true,
              )
            : MoneyUtils.formatKurus(currentKurus, showSign: showSign);

        if (split) {
          final commaIndex = formatted.lastIndexOf(',');
          if (commaIndex != -1) {
            return Text.rich(
              TextSpan(
                style: baseStyle,
                children: [
                  TextSpan(text: formatted.substring(0, commaIndex)),
                  TextSpan(
                    text: formatted.substring(commaIndex),
                    style: baseStyle.copyWith(
                      color: tokens.muted,
                      fontSize: size * 0.58,
                    ),
                  ),
                ],
              ),
              maxLines: 1,
              softWrap: false,
            );
          }
        }

        return Text(formatted, style: baseStyle, maxLines: 1, softWrap: false);
      },
    );
  }
}
