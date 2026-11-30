import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../design/design.dart';

/// The widest the phone layout gets; the web layout comes later.
const double _maxWidth = 560;

const List<(String, IconData)> _tabs = [
  ('Özet', Lu.house),
  ('Hareketler', Lu.arrowLeftRight),
  ('Cüzdan', Lu.wallet),
  ('Bütçe', Lu.chartPie),
];

class MelfiShell extends StatelessWidget {
  const MelfiShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _maxWidth),
            child: shell,
          ),
        ),
      ),
      bottomNavigationBar: _BottomBar(shell: shell),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.shell});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return DecoratedBox(
      key: const Key('bottomBar'),
      decoration: BoxDecoration(
        color: c.card,
        border: Border(top: BorderSide(color: c.line)),
      ),
      child: SafeArea(
        top: false,
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _maxWidth),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  for (final (index, (label, icon)) in _tabs.indexed)
                    Expanded(
                      child: _Tab(
                        label: label,
                        icon: icon,
                        selected: index == shell.currentIndex,
                        onTap: () => shell.goBranch(
                          index,
                          initialLocation: index == shell.currentIndex,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final color = selected ? c.accent : c.muted;
    return MergeSemantics(
      child: Semantics(
        selected: selected,
        child: Pressable(
          onTap: onTap,
          borderRadius: BorderRadius.circular(Radii.field),
          insetRing: true,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedContainer(
                  duration: context.reduceMotion
                      ? Duration.zero
                      : Motion.segment,
                  curve: Motion.curve,
                  width: 52,
                  height: 28,
                  decoration: BoxDecoration(
                    color: selected
                        ? c.accentSoft
                        : c.accentSoft.withValues(alpha: 0),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(icon, size: 21, color: color),
                ),
                const SizedBox(height: 3),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: Theme.of(context).textTheme.labelSmall!.copyWith(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: color,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
