import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../design/design.dart';
import '../features/ledger/entry_sheet.dart';
import '../features/ledger/ledger_model.dart';
import '../features/ledger/month_picker.dart';
import '../features/ledger/month_switcher.dart';
import '../features/palette/command_palette.dart';
import '../features/wallet/wallet_model.dart';
import '../features/wallet/wallet_ui.dart';
import 'prefs.dart';

/// The web layout's pages, in branch order, with the key that follows `G`.
const List<(String path, String label, IconData icon, String key)> webPages = [
  ('/', 'Özet', Lu.house, 'O'),
  ('/hareketler', 'Hareketler', Lu.arrowLeftRight, 'H'),
  ('/cuzdan', 'Cüzdan', Lu.wallet, 'C'),
  ('/butce', 'Bütçe', Lu.chartPie, 'B'),
  ('/tekrarlayanlar', 'Tekrarlayanlar', Lu.repeat, 'T'),
  ('/ayarlar', 'Ayarlar', Lu.slidersHorizontal, 'A'),
];

const int _walletPage = 2;

/// The pages that show one month.
const Set<String> _monthPages = {'/', '/hareketler', '/butce'};

/// The sidebar beside the top bar and the page.
class MelfiWebShell extends StatelessWidget {
  const MelfiWebShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          WebSidebar(shell: shell),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                WebTopBar(index: shell.currentIndex),
                Expanded(child: shell),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class WebSidebar extends ConsumerWidget {
  const WebSidebar({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final urgent = ref.watch(
      walletProvider.select((w) => w.value?.hasUrgent ?? false),
    );
    return Container(
      key: const Key('sidebar'),
      width: 220,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 18),
      decoration: BoxDecoration(
        color: c.card,
        border: Border(right: BorderSide(color: c.line)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 0, 10, 18),
            child: Row(
              children: [
                Image.asset(
                  'assets/brand/mark-${dark ? 'dark' : 'light'}.png',
                  width: 28,
                  height: 28,
                  excludeFromSemantics: true,
                ),
                const SizedBox(width: 9),
                Flexible(
                  child: Text(
                    'Melfi',
                    maxLines: 1,
                    style: walletText(context, 18, weight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                for (final (index, (_, label, icon, key)) in webPages.indexed)
                  _SideItem(
                    label: label,
                    icon: icon,
                    shortcut: 'G $key',
                    selected: index == shell.currentIndex,
                    dot: index == _walletPage && urgent,
                    onTap: () => shell.goBranch(
                      index,
                      initialLocation: index == shell.currentIndex,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          MSegmented<Brightness>(
            semanticLabel: 'Tema',
            segments: const [
              MSegment(Brightness.light, 'Açık'),
              MSegment(Brightness.dark, 'Koyu'),
            ],
            value: Theme.of(context).brightness,
            onChanged: (next) => ref
                .read(prefsProvider.notifier)
                .setThemeMode(
                  next == Brightness.dark ? ThemeMode.dark : ThemeMode.light,
                ),
          ),
        ],
      ),
    );
  }
}

class _SideItem extends StatelessWidget {
  const _SideItem({
    required this.label,
    required this.icon,
    required this.shortcut,
    required this.selected,
    required this.onTap,
    required this.dot,
  });

  final String label;
  final IconData icon;
  final String shortcut;
  final bool selected;
  final VoidCallback onTap;

  /// Marks a payment warning behind this page.
  final bool dot;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final color = selected ? c.accent : c.text;
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: MergeSemantics(
        child: Semantics(
          selected: selected,
          child: Pressable(
            onTap: onTap,
            haptic: selected ? null : Haptic.select,
            borderRadius: BorderRadius.circular(Radii.field),
            insetRing: true,
            child: Container(
              constraints: const BoxConstraints(minHeight: 44),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: selected ? c.accentSoft : null,
                borderRadius: BorderRadius.circular(Radii.field),
              ),
              child: Row(
                children: [
                  Icon(icon, size: 19, color: color),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      label,
                      semanticsLabel: dot ? '$label, ödeme uyarısı' : null,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: walletText(
                        context,
                        14,
                        weight: FontWeight.w500,
                        color: color,
                      ),
                    ),
                  ),
                  if (dot)
                    Container(
                      key: const Key('walletDot'),
                      width: 8,
                      height: 8,
                      margin: const EdgeInsets.only(right: 8),
                      decoration: BoxDecoration(
                        color: c.dangerBar,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ExcludeSemantics(
                    child: Text(
                      shortcut,
                      maxLines: 1,
                      style: walletText(context, 11, color: c.muted),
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

/// The page's title and month on the left, the actions on the right.
class WebTopBar extends ConsumerWidget {
  const WebTopBar({super.key, required this.index});

  final int index;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (path, label, _, _) = webPages[index];
    final hidden = ref.watch(prefsProvider.select((p) => p.hideAmounts));
    final viewed = ref.watch(viewedMonthProvider);
    final (:first, :last) = ref.watch(monthRangeProvider);
    final month = ref.read(selectedMonthProvider.notifier);

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 4),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 16,
        runSpacing: 8,
        children: [
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 16,
            runSpacing: 8,
            children: [
              Semantics(
                header: true,
                child: Text(
                  label,
                  key: const Key('pageTitle'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: walletText(
                    context,
                    22,
                    weight: FontWeight.w600,
                  ).copyWith(letterSpacing: -0.5),
                ),
              ),
              if (_monthPages.contains(path))
                // The switcher fills what it is given; here it shares a row.
                IntrinsicWidth(
                  child: MonthSwitcher(
                    title: viewed.title,
                    onPrev: viewed > first ? () => month.step(-1) : null,
                    onNext: viewed < last ? () => month.step(1) : null,
                    onPick: () => openMonthPicker(context),
                  ),
                ),
            ],
          ),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              _PaletteField(onTap: () => openPalette(context)),
              MIconButton(
                icon: hidden ? Lu.eyeOff : Lu.eye,
                label: hidden ? 'Tutarları göster' : 'Tutarları gizle',
                onPressed: () =>
                    ref.read(prefsProvider.notifier).setHideAmounts(!hidden),
              ),
              _AddExpense(onTap: () => openEntry(context)),
            ],
          ),
        ],
      ),
    );
  }
}

/// Looks like a search field and opens the command palette; only its icon on
/// a narrower window.
class _PaletteField extends StatelessWidget {
  const _PaletteField({required this.onTap});

  final VoidCallback onTap;

  /// The narrowest window that shows the whole field.
  static const _full = 960.0;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.sizeOf(context).width < _full) {
      return MIconButton(
        icon: Lu.search,
        label: 'Ara veya yaz',
        onPressed: onTap,
      );
    }
    final c = context.colors;
    const radius = BorderRadius.all(Radius.circular(Radii.field));
    return Pressable(
      semanticLabel: 'Ara veya yaz',
      borderRadius: radius,
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 44, minWidth: 280),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: radius,
          border: Border.all(color: c.line),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Lu.search, size: 16, color: c.muted),
            const SizedBox(width: 8),
            Text(
              'Ara veya yaz: 450 migros',
              maxLines: 1,
              style: walletText(context, 13, color: c.muted),
            ),
            const SizedBox(width: 24),
            Text('⌘K', style: walletText(context, 11, color: c.muted)),
          ],
        ),
      ),
    );
  }
}

/// "Gider ekle" with its key beside it.
class _AddExpense extends StatelessWidget {
  const _AddExpense({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    const radius = BorderRadius.all(Radius.circular(Radii.field));
    return Pressable(
      semanticLabel: 'Gider ekle',
      borderRadius: radius,
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(color: c.accent, borderRadius: radius),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Lu.plus, size: 18, color: c.onAccent),
            const SizedBox(width: 6),
            Text(
              'Gider ekle',
              maxLines: 1,
              style: walletText(
                context,
                14,
                weight: FontWeight.w600,
                color: c.onAccent,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              'N',
              style: walletText(
                context,
                11,
                color: c.onAccent.withValues(alpha: 0.75),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
