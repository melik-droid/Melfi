import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/prefs.dart';
import '../../design/design.dart';
import '../../l10n/l10n.dart';

/// The first launch: what a new user sees before the app. The router shows it
/// until [PrefsNotifier.endOnboarding].
class OnboardingScreen extends ConsumerWidget {
  const OnboardingScreen({super.key});

  static const double _maxWidth = 420;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _maxWidth),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      child: Semantics(
                        header: true,
                        child: Text(
                          context.l10n.welcomeTitle,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.headlineMedium!
                              .copyWith(
                                fontSize: 26,
                                fontWeight: FontWeight.w600,
                                height: 1.2,
                              ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                MButton(
                  label: context.l10n.welcomeStart,
                  onPressed: ref.read(prefsProvider.notifier).endOnboarding,
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
