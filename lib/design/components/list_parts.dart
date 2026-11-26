import 'package:material_ui/material_ui.dart';

import '../tokens.dart';
import 'pressable.dart';

class SurfaceBox extends StatelessWidget {
  const SurfaceBox({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 16),
  });

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final tokens = context.berrak;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: tokens.surf,
        borderRadius: BorderRadius.circular(BerrakRadius.box),
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final tokens = context.berrak;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: tokens.text,
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

class RowTile extends StatelessWidget {
  const RowTile({
    super.key,
    this.leading,
    required this.title,
    this.subtitle,
    this.amount,
    this.trailing,
    this.divider = true,
    this.onTap,
  });

  final Widget? leading;
  final String title;
  final String? subtitle;
  final Widget? amount;
  final Widget? trailing;
  final bool divider;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.berrak;
    final rowContent = Padding(
      padding: const EdgeInsets.symmetric(vertical: 13),
      child: Row(
        children: [
          if (leading != null) ...[leading!, const SizedBox(width: 12)],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: tokens.text,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    style: TextStyle(fontSize: 13, color: tokens.muted),
                  ),
                ],
              ],
            ),
          ),
          if (amount != null) ...[const SizedBox(width: 12), amount!],
          if (trailing != null) ...[const SizedBox(width: 8), trailing!],
        ],
      ),
    );

    final interactive = onTap != null
        ? Pressable(onTap: onTap, child: rowContent)
        : rowContent;

    if (!divider) {
      return interactive;
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        interactive,
        Divider(height: 1, thickness: 1, color: tokens.line),
      ],
    );
  }
}

class Monogram extends StatelessWidget {
  const Monogram(this.letter, {super.key});

  final String letter;

  @override
  Widget build(BuildContext context) {
    final tokens = context.berrak;
    return Container(
      width: 36,
      height: 36,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: tokens.raised, shape: BoxShape.circle),
      child: Text(
        letter,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: tokens.text,
        ),
      ),
    );
  }
}

class DateCell extends StatelessWidget {
  const DateCell(this.day, this.month, {super.key});

  final int day;
  final String month;

  @override
  Widget build(BuildContext context) {
    final tokens = context.berrak;
    return SizedBox(
      width: 36,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$day',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: tokens.text,
              height: 1.1,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          Text(
            month,
            style: TextStyle(fontSize: 11, color: tokens.muted, height: 1.2),
          ),
        ],
      ),
    );
  }
}

class PhIcon extends StatelessWidget {
  const PhIcon(this.icon, {super.key, this.size = 22, this.color});

  final IconData icon;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Icon(icon, size: size, color: color ?? context.berrak.text);
  }
}
