import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/prefs.dart';
import '../../data/platform/notification_gateway.dart';
import '../../design/design.dart';
import '../wallet/wallet_ui.dart';
import 'setting_row.dart';

/// Which notifications the phone shows.
SheetPage noticesPage() =>
    SheetPage(title: 'Bildirimler', builder: (_) => const _Notices());

class _Notices extends ConsumerStatefulWidget {
  const _Notices();

  @override
  ConsumerState<_Notices> createState() => _NoticesState();
}

class _NoticesState extends ConsumerState<_Notices> {
  /// Null until the phone has answered.
  bool? _allowed;
  late final AppLifecycleListener _resumed;

  @override
  void initState() {
    super.initState();
    // The user may come back from the phone's settings.
    _resumed = AppLifecycleListener(onResume: () => unawaited(_check()));
    unawaited(_check());
  }

  @override
  void dispose() {
    _resumed.dispose();
    super.dispose();
  }

  Future<void> _check() async {
    final gateway = ref.read(notificationGatewayProvider);
    try {
      final allowed = await gateway.allowed();
      if (mounted) setState(() => _allowed = allowed);
    } catch (_) {
      // Without an answer nothing is claimed.
    }
  }

  Future<void> _ask() async {
    final gateway = ref.read(notificationGatewayProvider);
    final toast = ref.read(toastProvider.notifier);
    var granted = false;
    try {
      granted = await gateway.requestPermission();
    } catch (_) {
      // Told below.
    }
    // A phone that was refused once does not ask again.
    if (!granted) {
      toast.show(
        'İzni telefonun ayarlarından açabilirsin.',
        haptic: Haptic.warning,
      );
    }
    if (mounted) setState(() => _allowed = granted);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final notices = ref.watch(prefsProvider.select((p) => p.notices));
    final save = ref.read(prefsProvider.notifier).setNotices;

    List<Widget> group(String title, List<Widget> rows, [String? note]) => [
      const SizedBox(height: 18),
      SettingTitle(title),
      SettingCard(rows),
      if (note != null) ...[const SizedBox(height: 6), FormNote(note)],
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_allowed == false)
          MCard(
            padding: const EdgeInsets.all(14),
            color: c.warnSoft,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Telefon bildirimlere izin vermiyor.',
                  style: walletText(context, 14, weight: FontWeight.w500),
                ),
                const SizedBox(height: 10),
                MButton(
                  label: 'İzin ver',
                  kind: MButtonKind.outline,
                  onPressed: _ask,
                ),
              ],
            ),
          ),
        ...group('Ekstre', [
          MSwitchRow(
            label: 'Kesim gününde tutarı sor',
            value: notices.statement,
            onChanged: (v) => save(notices.copyWith(statement: v)),
          ),
        ]),
        ...group('Kart son ödemesi', [
          MSwitchRow(
            label: 'Yaklaşınca uyar',
            value: notices.due,
            onChanged: (v) => save(notices.copyWith(due: v)),
          ),
        ], 'Kaç gün kala uyarılacağı Kart uyarıları’nda.'),
        ...group('Akşam hatırlatması', [
          MSwitchRow(
            label: 'Hatırlat',
            sub: 'Yalnızca o gün hiç kayıt girmediysen.',
            value: notices.evening,
            onChanged: (v) => save(notices.copyWith(evening: v)),
          ),
          if (notices.evening)
            Padding(
              padding: const EdgeInsets.all(10),
              child: MSegmented<int>(
                semanticLabel: 'Hatırlatma saati',
                segments: [
                  for (final hour in eveningHours) MSegment(hour, '$hour:00'),
                ],
                value: notices.eveningHour,
                onChanged: (v) => save(notices.copyWith(eveningHour: v)),
              ),
            ),
        ]),
        ...group('Diğer bildirimler', [
          MSwitchRow(
            label: 'Tekrarlayan yazıldığında',
            value: notices.written,
            onChanged: (v) => save(notices.copyWith(written: v)),
          ),
          MSwitchRow(
            label: 'Bütçe uyarısı',
            value: notices.budget,
            onChanged: (v) => save(notices.copyWith(budget: v)),
          ),
        ]),
      ],
    );
  }
}
