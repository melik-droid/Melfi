# Berrak temeli (Plan 1 / 8): uygulama planı

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build the base that every Melfi screen sits on, before any individual screen is rebuilt:
- Berrak tokens and the light/dark theme
- the Geist font and Phosphor icons
- shared components
- the 5-tab mobile shell and the web sidebar
- the base keyboard shortcuts

**Architecture:**
- **Tokens:** a `ThemeExtension<BerrakColors>`. Widgets read colours with `context.berrak`. Material `ColorScheme` is used only for compatibility.
- **Shared components:** live in `lib/design/`. They know nothing about feature code.
- **Router:** go_router with a 5-branch `StatefulShellRoute`. Settings and statement import are pushed outside the shell.
- **Web shortcuts:** handled in the shell with a `Focus` + `onKeyEvent` key-sequence handler.

**Tech Stack:** Flutter 3.50.1, `material_ui`, flutter_riverpod 3, go_router 18, Phosphor icon fonts and Geist TTF (bundled assets), flutter_test.

**Spec:** `docs/superpowers/specs/2026-11-26-melfi-urun-tasarimi-design.md` (sections 5, 6.1 and 6.11).

## Plan sequence

The spec covers more than one subsystem, so it is split into 8 plans. Each plan ends in working, testable software. This document is Plan 1. The others are written one at a time, after the previous plan is finished.

1. **Berrak temeli** (this plan): theme, components, shell, shortcuts.
2. **Özet + Harcama gir:**
   - the "serbest tutar" engine (cash-flow view, installment months);
   - the Özet page;
   - the mobile sheet and the web modal for Harcama gir;
   - Geri al.
3. **Para:**
   - flow bar, income, bills, subscriptions (including detail and İptal ettim), living budget;
   - Hareketler;
   - İncelenecekler, plus merchant rules;
   - Takvim.
4. **Borç:**
   - card face stack, card detail, Ödeme yaptım, the minimum-payment trap;
   - Çığ/Kartopu;
   - a single source shared with Plan for the monthly debt amount.
5. **Birikim + Plan:**
   - acil fon and Ayırdım; hedefler; varlıklar;
   - 50/30/20 and maaşı dağıt;
   - yol haritası, sağlık, dersler, alım sırası;
   - the deficit warning.
6. **Kurulum + Ayarlar + Bildirimler:**
   - the setup wizard and Ekstreden doldur;
   - unfinished setup items become to-dos;
   - the 8 settings sections;
   - mobile notifications.
7. **Canlı veri + eşitleme:**
   - EVDS/FX through a Supabase function;
   - the offline banner;
   - last-write-wins sync with 7-day retention of overwritten versions.
8. **Web ⌘K and the full keyboard model:**
   - palette groups;
   - quick-entry parser;
   - J/K list navigation, E, ⌫, [ ], the right panel.

## Global Constraints

**Colour tokens** (light / dark):

| Token | Light | Dark |
| --- | --- | --- |
| bg | #F5F5F7 | #101014 |
| surf | #FFFFFF | #1A1A20 |
| raised | #EFEFF3 | #24242B |
| line | #E6E6EC | #2A2A33 |
| text | #0E0E12 | #F3F3F6 |
| muted | #6C6C78 | #8F8F9B |
| accent | #4B3FF2 | #8E87FF |
| accentSoft | #ECEBFE | #25234A |
| onAccent | #FFFFFF | #0E0E12 |

**Meaning colours** (light / dark):

| Meaning | Light | Dark |
| --- | --- | --- |
| Gelir | #12A05E | #3DD68C |
| Borç | #E5484D | #FF6B6F |
| Abonelik | #D98300 | #FFB224 |
| Birikim | #0B8BD1 | #4CC2FF |

**Colour rules:**
- No teal anywhere. `MelfiColors.primary` (#0F766E) is removed.
- The default theme is light. Dark is fully supported.

**Type:**
- Font family `Geist`, weights 400, 500, 600 and 700.
- Amounts use tabular figures: `FontFeature.tabularFigures()`.

**Icons:**
- Use `Ph` / `PhFill` / `PhBold` from `lib/design/icons.dart` only (const `IconData` over the bundled Phosphor fonts). Regular weight by default; fill only for the active tab. Do not add `phosphor_flutter`: version 2.1.0 does not compile on Flutter 3.50.1 because `IconData` is a final class. To add an icon, copy its codepoint into `icons.dart` (instructions are in that file's header).
- No Material `Icons.*` in new code.
- No coloured icon badges on list rows.

**Motion:**

| What | Value |
| --- | --- |
| Press | scale 0.97, 120 ms, `Cubic(0.23, 1, 0.32, 1)` |
| Sheet | 380 ms, `Cubic(0.32, 0.72, 0, 1)` |
| Chart draw | 700 ms, once |
| Tab switch | no animation |
| Keyboard-opened UI | no animation |
| `MediaQuery.disableAnimationsOf(context) == true` | every animation is 0 ms |

**Money:**
- Values are `int` kuruş.
- Format through the existing `MoneyUtils.formatKurus`.

**Copy:**
- All UI copy is in Turkish.
- Labels used in this plan: Özet, Para, Borç, Birikim, Plan, Ayarlar, Harcama gir, Ara veya komut, Kısayollar.

**Breakpoints:**
- Web/wide layout at width ≥ 840.
- Sidebar width 232.

## Review Focus

These five cases are where breakage is most likely. Each one has a test in the task named after the arrow.

1. **Typing a letter in a text field must not trigger a shortcut.** For example, typing "gb" in a note field must not navigate to Borç. → Task 7
2. **Reduced motion.** With `disableAnimations` on, Pressable and MoneyText change instantly, with no in-between frames. → Task 4
3. **Dark mode.** Every component reads from `context.berrak`, with no hard-coded light colours. Light/dark token swap test. → Tasks 2 and 4
4. **Narrow web window.** Below 840 px the mobile tab bar shows. At exactly 840 px the sidebar shows. → Task 6
5. **Long and negative amounts.**
   - `MoneyText` with ₺1.234.567,89 or with −₺450 must not wrap.
   - The card face must not overflow at 150 px width (the payment-picker size).
   → Tasks 4 and 5

---

### Task 0: Baseline commit

The repository has no commits yet. Make one baseline commit of the existing project so that every later change shows up as a reviewable diff. **Ask the user before running it.**

- [ ] **Step 1:** `git status --short | head`. Confirm that `.gitignore` already excludes `build/`, `.dart_tool/` and `.env`.
- [ ] **Step 2:** `git add -A && git commit -m "chore: baseline before Berrak"`. Expected: one commit; `git log --oneline` shows 1 line.

### Task 1: Dependencies and Geist font

> **Done.** Commits `d09de83`, `5a800a7` and `20f4d15`. While executing we found that `phosphor_flutter` does not compile on Flutter 3.50.1, so we bundled its fonts instead and generated `lib/design/icons.dart` (`Ph`, `PhFill`, `PhBold`).

**Files:**
- Modify: `pubspec.yaml` (dependencies, `flutter.fonts`)
- Create: `assets/fonts/Geist-Regular.ttf`, `Geist-Medium.ttf`, `Geist-SemiBold.ttf`, `Geist-Bold.ttf`
- Create: `assets/fonts/OFL.txt` (the font licence)

- [ ] **Step 1:** `flutter pub add phosphor_flutter`. Expected: `pubspec.yaml` and `pubspec.lock` are updated.
- [ ] **Step 2:** Get the Geist TTFs.
  - Source: the latest release zip of the official repo `vercel/geist-font` on GitHub.
  - This is a download, so **ask the user first**. Say the file name and size.
  - Unpack it into its own empty folder inside the scratchpad.
  - Copy only the 4 static TTFs and `OFL.txt` into `assets/fonts/`.
- [ ] **Step 3:** Add to `pubspec.yaml` under `flutter:`:
```yaml
  fonts:
    - family: Geist
      fonts:
        - asset: assets/fonts/Geist-Regular.ttf
        - asset: assets/fonts/Geist-Medium.ttf
          weight: 500
        - asset: assets/fonts/Geist-SemiBold.ttf
          weight: 600
        - asset: assets/fonts/Geist-Bold.ttf
          weight: 700
```
- [ ] **Step 4:** `flutter pub get && flutter analyze`. Expected: `No issues found!`
- [ ] **Step 5:** `git add pubspec.yaml pubspec.lock assets/fonts && git commit -m "build: add phosphor_flutter and Geist font"`

### Task 2: Berrak tokens

**Files:**
- Create: `lib/design/tokens.dart`
- Test: `test/design/tokens_test.dart`

**Interfaces:**
- Produces:
  - `class BerrakColors extends ThemeExtension<BerrakColors>`
    - fields (all `Color`): `bg, surf, raised, line, text, muted, accent, accentSoft, onAccent, income, debt, subscription, saving`
    - `static const light`, `static const dark`
    - `copyWith`, `lerp`
  - `extension BerrakContext on BuildContext { BerrakColors get berrak; }`
  - `abstract final class BerrakMotion`:
    - `press = Duration(milliseconds: 120)`
    - `sheet = Duration(milliseconds: 380)`
    - `chart = Duration(milliseconds: 700)`
    - `easeOut = Cubic(0.23, 1, 0.32, 1)`
    - `drawer = Cubic(0.32, 0.72, 0, 1)`
    - `static Duration of(BuildContext c, Duration d)`: returns `Duration.zero` when `MediaQuery.disableAnimationsOf(c)` is true, otherwise `d`.
  - `abstract final class BerrakRadius`: `box = 20`, `button = 14`, `chip = 999`
  - `abstract final class BerrakBreakpoints`: `wide = 840.0`, `sidebar = 232.0`

- [ ] **Step 1: Write the failing test**
```dart
test('light and dark tokens match the spec', () {
  expect(BerrakColors.light.accent, const Color(0xFF4B3FF2));
  expect(BerrakColors.dark.accent, const Color(0xFF8E87FF));
  expect(BerrakColors.light.bg, const Color(0xFFF5F5F7));
  expect(BerrakColors.dark.bg, const Color(0xFF101014));
  expect(BerrakColors.light.income, const Color(0xFF12A05E));
  expect(BerrakColors.dark.debt, const Color(0xFFFF6B6F));
  expect(BerrakColors.light.subscription, const Color(0xFFD98300));
  expect(BerrakColors.dark.saving, const Color(0xFF4CC2FF));
});
test('lerp at 0 and 1 returns the endpoints', () {
  expect(BerrakColors.light.lerp(BerrakColors.dark, 0).bg, BerrakColors.light.bg);
  expect(BerrakColors.light.lerp(BerrakColors.dark, 1).bg, BerrakColors.dark.bg);
});
testWidgets('BerrakMotion.of is zero when animations are disabled', (t) async {
  late Duration d;
  await t.pumpWidget(MediaQuery(
    data: const MediaQueryData(disableAnimations: true),
    child: Builder(builder: (c) { d = BerrakMotion.of(c, BerrakMotion.press); return const SizedBox(); }),
  ));
  expect(d, Duration.zero);
});
```
- [ ] **Step 2:** `flutter test test/design/tokens_test.dart`. Expected: FAIL, because `lib/design/tokens.dart` does not exist.
- [ ] **Step 3:** Implement `lib/design/tokens.dart` with the interfaces above. Copy every hex value from Global Constraints.
- [ ] **Step 4:** `flutter test test/design/tokens_test.dart`. Expected: PASS.
- [ ] **Step 5:** `git add lib/design/tokens.dart test/design && git commit -m "feat(design): Berrak tokens"`

### Task 3: Theme

**Files:**
- Modify: `lib/app/theme.dart`:
  - remove `MelfiColors`;
  - rewrite `buildLightTheme` and `buildDarkTheme`;
  - `ThemeModeNotifier.build` returns `ThemeMode.light`.
- Modify: every file that references `MelfiColors`. Find them with `grep -rn MelfiColors lib`. Replace with `context.berrak.<token>`:
  - `primary` → `accent`
  - `income` → `income`
  - `expense` → `debt`
  - `warning` → `subscription`
- Test: `test/app/theme_test.dart`

**Interfaces:**
- Consumes: `BerrakColors`, `BerrakRadius` (Task 2).
- Produces:
  - `ThemeData buildLightTheme()`
  - `ThemeData buildDarkTheme()`
  - Both include `extensions: [BerrakColors.light | dark]`, `fontFamily: 'Geist'`, and `scaffoldBackgroundColor = bg`.
  - `ColorScheme`: `primary = accent`, `surface = surf`, `onSurface = text`, `outline = line`, `error = debt`.
  - Tab and page transitions: none. Use a `PageTransitionsTheme` whose builders return the child unchanged.

- [ ] **Step 1: Write the failing test**
```dart
test('light theme carries Berrak tokens and Geist', () {
  final th = buildLightTheme();
  expect(th.extension<BerrakColors>(), BerrakColors.light);
  expect(th.scaffoldBackgroundColor, const Color(0xFFF5F5F7));
  expect(th.colorScheme.primary, const Color(0xFF4B3FF2));
  expect(th.textTheme.bodyMedium?.fontFamily, 'Geist');
});
test('dark theme carries dark tokens', () {
  expect(buildDarkTheme().extension<BerrakColors>(), BerrakColors.dark);
  expect(buildDarkTheme().colorScheme.brightness, Brightness.dark);
});
test('default theme mode is light', () {
  final c = ProviderContainer(); addTearDown(c.dispose);
  expect(c.read(themeModeProvider), ThemeMode.light);
});
```
- [ ] **Step 2:** `flutter test test/app/theme_test.dart`. Expected: FAIL. The colour asserts fail (primary is currently teal), and the mode is `system`.
- [ ] **Step 3:** Implement as described in Interfaces. Then replace the `MelfiColors` uses in the feature screens.
- [ ] **Step 4:** `flutter test && flutter analyze`. Expected: all PASS, `No issues found!`, and `grep -rn "MelfiColors\|0xFF0F766E" lib` returns nothing.
- [ ] **Step 5:** `git commit -am "feat(theme): Berrak light/dark theme, remove teal"`

### Task 4: Shared components

**Files:**
- Create:
  - `lib/design/components/pressable.dart`
  - `lib/design/components/money_text.dart`
  - `lib/design/components/list_parts.dart`
  - `lib/design/components/bar.dart`
- Create: `lib/design/design.dart`. It re-exports `tokens.dart` and every component file.
- Test: `test/design/components_test.dart`

**Interfaces:**
- Consumes: Task 2.
- Produces:
  - `Pressable({required Widget child, VoidCallback? onTap, String? semanticLabel})`
    - While pressed it scales to 0.97 over `BerrakMotion.of(context, BerrakMotion.press)` with the `easeOut` curve.
    - It is a button for accessibility.
  - `MoneyText(int kurus, {double size = 15, FontWeight weight = FontWeight.w600, Color? color, bool showSign = false, bool split = false, bool wholeOnly = false})`
    - When `wholeOnly` is true it shows whole lira only, truncated toward zero: `4252528` → `₺42.525`. Format it with `MoneyUtils.formatKurus((kurus ~/ 100) * 100, compactDecimalsIfZero: true)`.
    - Uses tabular figures and `maxLines: 1` with `softWrap: false`.
    - When `split` is true, the `,00` decimals are drawn in `muted` at 58 % of `size` (the hero style).
    - When the value changes, it rolls from the old value to the new one with `TweenAnimationBuilder<double>`. Duration: `BerrakMotion.of(context, Duration(milliseconds: 450))`, curve `easeOut`.
  - `SurfaceBox({required Widget child, EdgeInsets padding = const EdgeInsets.symmetric(horizontal: 16)})`
    - Background `surf`, radius `BerrakRadius.box`, no border, no shadow.
  - `SectionHeader(String title, {Widget? trailing})`
    - Title 17/w600 on the left, trailing on the right, 8 px space below.
  - `RowTile({Widget? leading, required String title, String? subtitle, Widget? amount, Widget? trailing, bool divider = true, VoidCallback? onTap})`
    - Vertical padding 13.
    - Divider is 1 px `line`.
    - Title 15/w500. Subtitle 13 in `muted`.
  - `Monogram(String letter)`: a 36 px `raised` circle with the letter at 14/w600.
  - `DateCell(int day, String month)`: 36 px wide; day 17/w600 tabular, month 11 in `muted`.
  - `PhIcon(IconData icon, {double size = 22, Color? color})`: a thin wrapper over `Icon`. It defaults the colour to `context.berrak.text`.
  - `BerrakBar(List<(double flex, Color color)> parts, {double height = 6})`: a rounded segmented bar with 3 px gaps.

- [ ] **Step 1: Write the failing tests**
```dart
Widget host(Widget w, {bool reduce = false, BerrakColors c = BerrakColors.light}) => MaterialApp(
  theme: buildLightTheme().copyWith(extensions: [c]),
  home: MediaQuery(data: MediaQueryData(disableAnimations: reduce), child: Scaffold(body: Center(child: w))),
);

testWidgets('MoneyText formats kuruş, keeps one line for large and negative values', (t) async {
  await t.pumpWidget(host(const SizedBox(width: 120, child: MoneyText(123456789))));
  expect(find.text('₺1.234.567,89'), findsOneWidget);
  expect(t.widget<Text>(find.byType(Text)).maxLines, 1);
  await t.pumpWidget(host(const MoneyText(-45000)));
  expect(find.textContaining('-₺450'), findsOneWidget);
});
testWidgets('MoneyText rolls on change but jumps when animations are disabled', (t) async {
  await t.pumpWidget(host(const MoneyText(100000)));
  await t.pumpWidget(host(const MoneyText(50000)));
  await t.pump(const Duration(milliseconds: 100));
  expect(find.text('₺500,00'), findsNothing);          // mid-roll
  await t.pumpAndSettle();
  expect(find.text('₺500,00'), findsOneWidget);
  await t.pumpWidget(host(const MoneyText(100000), reduce: true));
  await t.pumpWidget(host(const MoneyText(50000), reduce: true));
  await t.pump();
  expect(find.text('₺500,00'), findsOneWidget);        // instant
});
testWidgets('Pressable scales to 0.97 while pressed and calls onTap', (t) async {
  var taps = 0;
  await t.pumpWidget(host(Pressable(onTap: () => taps++, child: const Text('x'))));
  final g = await t.startGesture(t.getCenter(find.text('x')));
  await t.pump(const Duration(milliseconds: 200));
  expect(t.widget<AnimatedScale>(find.byType(AnimatedScale)).scale, 0.97);
  await g.up(); await t.pumpAndSettle();
  expect(taps, 1);
});
testWidgets('components read dark tokens', (t) async {
  await t.pumpWidget(host(const SurfaceBox(child: SizedBox(height: 10)), c: BerrakColors.dark));
  final box = t.widget<DecoratedBox>(find.descendant(of: find.byType(SurfaceBox), matching: find.byType(DecoratedBox)));
  expect((box.decoration as BoxDecoration).color, BerrakColors.dark.surf);
});
testWidgets('RowTile shows title, subtitle and divider toggle', (t) async {
  await t.pumpWidget(host(const RowTile(title: 'Claude', subtitle: 'Abonelik', divider: false)));
  expect(find.text('Claude'), findsOneWidget);
  expect(find.text('Abonelik'), findsOneWidget);
});
```
- [ ] **Step 2:** `flutter test test/design/components_test.dart`. Expected: FAIL, because the files do not exist.
- [ ] **Step 3:** Implement each widget with the signatures above. `Pressable` uses `AnimatedScale` plus a `GestureDetector` with `onTapDown` / `onTapUp` / `onTapCancel`.
- [ ] **Step 4:** `flutter test test/design/components_test.dart`. Expected: PASS.
- [ ] **Step 5:** `git add lib/design test/design && git commit -m "feat(design): shared Berrak components"`

### Task 5: Card face

**Files:**
- Create: `lib/design/components/card_face.dart`, and export it from `design.dart`.
- Test: `test/design/card_face_test.dart`

**Interfaces:**
- Produces: `CardFace({required double width, required Color color, required String bank, required String name, required String last4, required int debtKurus, required DateTime dueDate, String? footer})`
  - Height: `width / 1.586`.
  - All internal sizes scale by `width / 350`.
  - Top left: bank (15/w600) and the card name (12, 70 % opacity).
  - Top right: a 38×28 chip with gradient `#E9D9A6` → `#B99B57`.
  - Bottom: the label "Borç", the debt (`MoneyText(debtKurus, wholeOnly: true, size: 28 * scale)`, w600), `•••• last4`, and `footer ?? 'Son ödeme ${d MMM}'` (tr_TR, e.g. "Son ödeme 20 Ara").
  - Text colour: white. If `color.computeLuminance() > 0.5`, use `#0E0E12` instead.
  - Corner radius `18 * scale`.
  - Shadow `0 10 24 -8 rgba(14,14,18,.35)`.

- [ ] **Step 1: Write the failing test**
```dart
testWidgets('card face keeps the 1.586 ratio and shows its fields', (t) async {
  await t.pumpWidget(host(CardFace(width: 350, color: const Color(0xFF1B1B22), bank: 'İş Bankası',
      name: 'Ana kart', last4: '5085', debtKurus: 4252528, dueDate: DateTime(2026, 12, 20))));
  final size = t.getSize(find.byType(CardFace));
  expect(size.width / size.height, closeTo(1.586, 0.01));
  expect(find.text('İş Bankası'), findsOneWidget);
  expect(find.text('•••• 5085'), findsOneWidget);
  expect(find.text('₺42.525'), findsOneWidget);
  expect(find.text('Son ödeme 20 Ara'), findsOneWidget);
});
testWidgets('card face does not overflow at picker size', (t) async {
  await t.pumpWidget(host(CardFace(width: 150, color: const Color(0xFFC9CCD3), bank: 'Garanti BBVA',
      name: 'Bonus Platinum', last4: '0000', debtKurus: 12345678900, dueDate: DateTime(2026, 12, 1))));
  expect(t.takeException(), isNull);
});
```
(`host` is copied from Task 4's test file. Put it in `test/design/_host.dart` and import it from both test files.)
- [ ] **Step 2:** `flutter test test/design/card_face_test.dart`. Expected: FAIL.
- [ ] **Step 3:** Implement as described. Every text has `maxLines: 1` and `overflow: TextOverflow.ellipsis`, except the amount: wrap the amount in `FittedBox(fit: BoxFit.scaleDown)`.
- [ ] **Step 4:** `flutter test test/design`. Expected: PASS.
- [ ] **Step 5:** `git add lib/design test/design && git commit -m "feat(design): real card face component"`

### Task 6: 5-section router and adaptive shell

**Files:**
- Modify: `lib/app/router.dart`. Replace the global `appRouter` with `GoRouter buildRouter({String initialLocation = '/'})` and keep `final appRouter = buildRouter();`. Branches in this order:
  1. `/` → `DashboardScreen`
  2. `/money` → `TransactionsScreen` (temporary until Plan 3)
  3. `/debt` → `DebtsScreen`, with child route `cards` → `CreditCardsScreen` (temporary until Plan 4)
  4. `/savings` → `SavingsScreen`
  5. `/plan` → `PlanScreen`
- Top-level routes outside the shell: `/settings` → `SettingsScreen` and `/import` → `ImportScreen`.
- Replace `NavDestination` and `allNavDestinations`. Each entry has `label`, `icon` and `selectedIcon` (Phosphor regular/fill) and a `goKey`:

| Label | Icon | goKey |
| --- | --- | --- |
| Özet | `house` | O |
| Para | `wallet` | P |
| Borç | `trendDown` | B |
| Birikim | `piggyBank` | İ |
| Plan | `compass` | L |

- Create: `lib/features/plan/plan_screen.dart`. Placeholder: a `Scaffold` with the title "Plan" and a muted line "Plan sekmesi Plan 5'te geliyor."
- Modify: `lib/app/app_shell.dart`. Rewrite it with these parts:

**Mobile** (width < 840):
- A custom bottom bar, not Material `NavigationBar`:
  - height 84;
  - `bg` at 90 % opacity with a 20 px `BackdropFilter` blur;
  - 1 px top border in `line`;
  - each tab is a Phosphor icon (24) with an 11 px label below it.
- Active tab: `text` colour, fill icon, w600. Inactive tabs: `muted`.
- No switch animation.
- Every branch root's app bar has the profile icon `userCircle` (30) top right. It pushes `/settings`. In this plan, put the icon in `DashboardScreen`'s app bar only; the other screens get it in their own plans.

**Wide** (width ≥ 840): a `Row` of `_Sidebar` (232 px, right border in `line`) and the page. `_Sidebar` contains, top to bottom:
- "melfi" at 18/w600;
- a search field button labelled "Ara veya komut" with a `⌘K` key chip. In this plan its `onTap` is a no-op; Plan 8 wires it up;
- an accent "Harcama gir" button with the key hint `N`. It opens the existing `AddTransactionSheet` until Plan 2;
- 5 nav rows. Each row has an icon (19), a label and a muted `G O`-style hint. The active row has a `surf` background and w600;
- a spacer;
- "Ayarlar" (gear icon), which pushes `/settings`;
- a "Kısayollar" row with a `?` chip.

- `pendingSyncCountProvider` badge: show it next to Ayarlar as a muted count when > 0.
- Test: `test/app/shell_test.dart`

**Interfaces:**
- Consumes:
  - `BerrakColors`, `PhIcon`, `Pressable` (Tasks 2 and 4).
  - `pendingSyncCountProvider` (existing, in `lib/core/database/database_provider.dart`).
- Produces:
  - `buildRouter`
  - `allNavDestinations` (`List<NavDestination>` with `label`, `icon`, `selectedIcon`, `path`, `goKey`)
  - `AppShell(navigationShell:)`
  - the widget key `Key('sidebar')` on `_Sidebar` and `Key('bottomBar')` on the mobile bar.

- [ ] **Step 1: Write the failing test.** Override the DB-backed providers with empty streams/values, so no database is opened.
```dart
Future<void> pumpApp(WidgetTester t, Size size) async {
  t.view.physicalSize = size; t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(ProviderScope(overrides: emptyDbOverrides, child: MaterialApp.router(
      theme: buildLightTheme(), routerConfig: buildRouter())));
  await t.pumpAndSettle();
}
testWidgets('phone width shows 5-tab bottom bar, no sidebar', (t) async {
  await pumpApp(t, const Size(390, 844));
  expect(find.byKey(const Key('bottomBar')), findsOneWidget);
  expect(find.byKey(const Key('sidebar')), findsNothing);
  for (final l in ['Özet', 'Para', 'Borç', 'Birikim', 'Plan']) {
    expect(find.descendant(of: find.byKey(const Key('bottomBar')), matching: find.text(l)), findsOneWidget);
  }
});
testWidgets('839 px is mobile, 840 px is web sidebar', (t) async {
  await pumpApp(t, const Size(839, 900));
  expect(find.byKey(const Key('sidebar')), findsNothing);
  await pumpApp(t, const Size(840, 900));
  expect(find.byKey(const Key('sidebar')), findsOneWidget);
  expect(find.text('Ara veya komut'), findsOneWidget);
  expect(find.text('Harcama gir'), findsOneWidget);
  expect(find.text('Ayarlar'), findsOneWidget);
});
testWidgets('tapping Borç goes to /debt; settings is outside the shell', (t) async {
  await pumpApp(t, const Size(390, 844));
  await t.tap(find.descendant(of: find.byKey(const Key('bottomBar')), matching: find.text('Borç')));
  await t.pumpAndSettle();
  expect(find.byType(DebtsScreen), findsOneWidget);
});
```
`emptyDbOverrides` goes in `test/support/overrides.dart`. It overrides `appDatabaseProvider` with `AppDatabase.forTesting(NativeDatabase.memory())`. If `forTesting` does not exist, add `AppDatabase.forTesting(QueryExecutor e) : super(e);` to `lib/core/database/app_database.dart`.
- [ ] **Step 2:** `flutter test test/app/shell_test.dart`. Expected: FAIL. `buildRouter` is undefined and the keys are missing.
- [ ] **Step 3:** Implement the router, `PlanScreen` and `AppShell` as described in Files.
- [ ] **Step 4:** `flutter test && flutter analyze`. Expected: all PASS, `No issues found!`
- [ ] **Step 5:** `git add lib/app lib/features/plan test && git commit -m "feat(shell): 5 sections, mobile tab bar, web sidebar"`

### Task 7: Base keyboard shortcuts (web)

**Files:**
- Create: `lib/app/shortcuts.dart`
- Modify: `lib/app/app_shell.dart`. Wrap the wide layout in `KeyboardShortcutsScope`. On mobile, wrap only if a hardware keyboard is present; in practice, always wrapping is fine.
- Test: `test/app/shortcuts_test.dart`

**Interfaces:**
- Consumes: `allNavDestinations` (`goKey`, `path`) from Task 6.
- Produces:
  - `KeyboardShortcutsScope({required Widget child, required void Function(String path) onGo, required VoidCallback onAddExpense, VoidCallback? onCommandPalette})`
  - `void showShortcutsDialog(BuildContext context)`: opens with **no animation** (`transitionDuration: Duration.zero`). Its rows are the spec table, verbatim:
    - `N` Harcama gir
    - `⌘K` Komut paleti
    - `G` sonra `O P B İ L` Bölüme git
    - `J / K` Listede gezin
    - `⏎` Detayı aç
    - `E` Düzenle
    - `⌫` Sil
    - `[ / ]` Önceki / sonraki ay
    - `Esc` Kapat
  - Plan 8 adds behaviour for rows that do nothing yet. Leave them as-is here.

**Behaviour:**
- Use a `Focus(autofocus: true, onKeyEvent:)`.
- Ignore the event when `FocusManager.instance.primaryFocus?.context` has an `EditableText` ancestor (or is one). This is the rule "single-key shortcuts only when no text field is focused".
- Keys:
  - `N` → `onAddExpense`.
  - `?` (shift + slash) → `showShortcutsDialog`.
  - `G` arms a 1500 ms sequence. The next letter, matched against `goKey` with Turkish `İ` accepted as `i` or `İ`, calls `onGo(path)`. Any other key disarms it.
  - Meta+K, or Ctrl+K on non-Apple platforms, → `onCommandPalette` when it is not null. This works even inside text fields.

- [ ] **Step 1: Write the failing tests**
```dart
testWidgets('G then B navigates to /debt', (t) async {
  String? went;
  await t.pumpWidget(MaterialApp(home: KeyboardShortcutsScope(onGo: (p) => went = p, onAddExpense: () {}, child: const SizedBox())));
  await t.sendKeyEvent(LogicalKeyboardKey.keyG);
  await t.sendKeyEvent(LogicalKeyboardKey.keyB);
  expect(went, '/debt');
});
testWidgets('typing g b inside a TextField does not navigate', (t) async {
  String? went;
  await t.pumpWidget(MaterialApp(home: Scaffold(body: KeyboardShortcutsScope(onGo: (p) => went = p, onAddExpense: () {},
      child: const TextField()))));
  await t.tap(find.byType(TextField));
  await t.enterText(find.byType(TextField), 'gb');
  await t.sendKeyEvent(LogicalKeyboardKey.keyG);
  await t.sendKeyEvent(LogicalKeyboardKey.keyB);
  expect(went, isNull);
});
testWidgets('N opens add expense; ? shows the shortcut list without animation', (t) async {
  var adds = 0;
  await t.pumpWidget(MaterialApp(home: KeyboardShortcutsScope(onGo: (_) {}, onAddExpense: () => adds++, child: const SizedBox())));
  await t.sendKeyEvent(LogicalKeyboardKey.keyN);
  expect(adds, 1);
  await t.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  await t.sendKeyEvent(LogicalKeyboardKey.slash);
  await t.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
  await t.pump();                       // one frame, no settle
  expect(find.text('Bölüme git'), findsOneWidget);
});
testWidgets('G sequence expires after 1500 ms', (t) async {
  String? went;
  await t.pumpWidget(MaterialApp(home: KeyboardShortcutsScope(onGo: (p) => went = p, onAddExpense: () {}, child: const SizedBox())));
  await t.sendKeyEvent(LogicalKeyboardKey.keyG);
  await t.pump(const Duration(milliseconds: 1600));
  await t.sendKeyEvent(LogicalKeyboardKey.keyB);
  expect(went, isNull);
});
```
- [ ] **Step 2:** `flutter test test/app/shortcuts_test.dart`. Expected: FAIL.
- [ ] **Step 3:** Implement `KeyboardShortcutsScope` and `showShortcutsDialog`. Wire them into `AppShell`:
  - `onGo` → `GoRouter.of(context).go(path)`
  - `onAddExpense` → the existing `AddTransactionSheet`
  - `onCommandPalette: null`
  - The sidebar "Kısayollar" row calls `showShortcutsDialog`.
- [ ] **Step 4:** `flutter test && flutter analyze`. Expected: all PASS, `No issues found!`
- [ ] **Step 5:** `git add lib/app test/app && git commit -m "feat(web): base keyboard shortcuts"`

### Task 8: Visual check

- [ ] **Step 1:** `flutter run -d chrome`. This needs `web/sqlite3.wasm`. If it is missing, ask the user before running `./tool/setup_web.sh`, because the script downloads files.
- [ ] **Step 2:** Check by eye and take screenshots at 1440×900 and 390×844, in light and dark (temporarily flip `ThemeMode`):
  - The background is #F5F5F7 (light) / #101014 (dark).
  - The sidebar matches the `W-Home` artboard: the ⌘K field, the accent "Harcama gir" button, and the "G O" hints.
  - The tab bar matches the `V-Home` artboard: Phosphor icons, and a fill icon on the active tab.
  - There is no teal anywhere.
  - `G` then `B` switches section instantly, with no transition.
- [ ] **Step 3:** If anything is off, fix it inside the task that owns it, re-run its tests, then commit.
