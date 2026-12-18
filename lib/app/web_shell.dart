import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../design/design.dart';
import '../features/ledger/ledger_model.dart';
import '../features/ledger/month_picker.dart';
import '../features/ledger/month_switcher.dart';
import '../features/palette/command_palette.dart';
import '../features/quick_add/quick_add.dart';
import '../features/tab_reselect.dart';
import '../features/wallet/wallet_model.dart';
import '../features/wallet/wallet_ui.dart';
import 'prefs.dart';
import 'shortcuts.dart';
import '../l10n/l10n.dart';

/// The web layout's pages, in branch order; the number keys follow it.
final List<
  (String path, String Function(AppLocalizations) label, IconData icon)
>
webPages = [
  ('/', (l10n) => l10n.navHome, Lu.house),
  ('/hareketler', (l10n) => l10n.navMoves, Lu.arrowLeftRight),
  ('/cuzdan', (l10n) => l10n.navWallet, Lu.wallet),
  ('/birikim', (l10n) => l10n.navSavings, Lu.piggyBank),
  ('/butce', (l10n) => l10n.navBudget, Lu.chartPie),
  ('/tekrarlayanlar', (l10n) => l10n.navRecurring, Lu.repeat),
  ('/ayarlar', (l10n) => l10n.navSettings, Lu.slidersHorizontal),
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
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 0, 12),
      child: Container(
        key: const Key('sidebar'),
        width: 220,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 18),
        decoration: BoxDecoration(
          color: c.tray,
          borderRadius: BorderRadius.circular(Radii.tile),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 18),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Image.asset(
                  'assets/brand/lockup-${dark ? 'dark' : 'light'}.png',
                  height: 24,
                  semanticLabel: context.l10n.appName,
                ),
              ),
            ),
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  _SidePages(
                    selected: shell.currentIndex,
                    items: [
                      for (final (index, (_, label, icon)) in webPages.indexed)
                        _SideItem(
                          key: ValueKey('sideItem$index'),
                          label: label(context.l10n),
                          icon: icon,
                          selected: index == shell.currentIndex,
                          dot: index == _walletPage && urgent,
                          onTap: () => selectTab(ref, shell, index),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            // The theme lives in Ayarlar > Görünüm, with Sistem.
            _SideItem(
              key: const Key('sideShortcuts'),
              label: context.l10n.shortcutsLabel,
              icon: Lu.keyboard,
              selected: false,
              dot: false,
              onTap: () => showMelfiSheet<void>(context, shortcutsPage()),
            ),
          ],
        ),
      ),
    );
  }
}

/// The page list, with one pill behind the selected page that slides to the
/// next one chosen.
class _SidePages extends StatefulWidget {
  const _SidePages({required this.selected, required this.items});

  final int selected;
  final List<Widget> items;

  @override
  State<_SidePages> createState() => _SidePagesState();
}

class _SidePagesState extends State<_SidePages> {
  final _stack = GlobalKey();
  List<GlobalKey> _keys = const [];

  /// Each item's place in the list, measured after layout.
  List<Rect> _rects = const [];

  /// The text size the items were last laid out at. When it changes the
  /// pill jumps to the new measure instead of sliding from the old one.
  TextScaler? _scale;
  bool _jump = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scale = MediaQuery.textScalerOf(context);
    if (_scale != null && scale != _scale) _jump = true;
    _scale = scale;
  }

  void _measure(Duration _) {
    if (!mounted) return;
    final stack = _stack.currentContext?.findRenderObject() as RenderBox?;
    if (stack == null) return;
    final rects = [
      for (final key in _keys)
        if (key.currentContext?.findRenderObject() case final RenderBox box)
          box.localToGlobal(Offset.zero, ancestor: stack) & box.size,
    ];
    if (!listEquals(rects, _rects)) {
      setState(() => _rects = rects);
    } else {
      // The jump has landed: later moves slide again.
      _jump = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_keys.length != widget.items.length) {
      _keys = [for (final _ in widget.items) GlobalKey()];
    }
    WidgetsBinding.instance.addPostFrameCallback(_measure);
    final c = context.colors;
    final light = Theme.of(context).brightness == Brightness.light;
    final rect = widget.selected < _rects.length
        ? _rects[widget.selected]
        : null;
    return Stack(
      key: _stack,
      children: [
        if (rect != null)
          AnimatedPositioned(
            key: const Key('sidePill'),
            duration: context.reduceMotion || _jump
                ? Duration.zero
                : Motion.segment,
            curve: Motion.curve,
            left: rect.left,
            top: rect.top,
            width: rect.width,
            height: rect.height,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: c.inner,
                borderRadius: BorderRadius.circular(10),
                boxShadow: light
                    ? const [
                        BoxShadow(
                          color: Color(0x0F16171B),
                          offset: Offset(0, 1),
                          blurRadius: 2,
                        ),
                      ]
                    : null,
                border: light ? null : Border.all(color: c.tileLine),
              ),
            ),
          ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, item) in widget.items.indexed)
              // The gap sits outside the measured box, so the pill is as
              // tall as the item.
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: KeyedSubtree(key: _keys[i], child: item),
              ),
          ],
        ),
      ],
    );
  }
}

class _SideItem extends StatelessWidget {
  const _SideItem({
    super.key,
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
    required this.dot,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  /// Marks a payment warning behind this page.
  final bool dot;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final color = selected ? c.accent : c.text;
    return MergeSemantics(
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
              borderRadius: BorderRadius.circular(Radii.field),
            ),
            child: Row(
              children: [
                Icon(icon, size: 19, color: color),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    label,
                    semanticsLabel: dot
                        ? context.l10n.tabPaymentWarning(label)
                        : null,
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
              ],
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
    final (path, labelOf, _) = webPages[index];
    final label = labelOf(context.l10n);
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
                    title: viewed.title(context.l10n),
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
                label: hidden
                    ? context.l10n.showAmounts
                    : context.l10n.hideAmounts,
                onPressed: () =>
                    ref.read(prefsProvider.notifier).setHideAmounts(!hidden),
              ),
              _AddExpense(onTap: () => openQuickAdd(context)),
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
        label: context.l10n.searchCommands,
        onPressed: onTap,
      );
    }
    final c = context.colors;
    const radius = BorderRadius.all(Radius.circular(Radii.field));
    return Pressable(
      semanticLabel: context.l10n.searchCommands,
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
              context.l10n.searchCommands,
              maxLines: 1,
              style: walletText(context, 13, color: c.muted),
            ),
            const SizedBox(width: 24),
            KeyCaps(paletteKeys),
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
      semanticLabel: context.l10n.addExpense,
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
              context.l10n.addExpense,
              maxLines: 1,
              style: walletText(
                context,
                14,
                weight: FontWeight.w600,
                color: c.onAccent,
              ),
            ),
            const SizedBox(width: 8),
            const KeyCap('N', onAccent: true),
          ],
        ),
      ),
    );
  }
}
