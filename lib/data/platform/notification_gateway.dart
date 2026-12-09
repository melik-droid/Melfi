import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../../app/platform.dart';
import '../../features/notices/notice_plan.dart';

/// The phone's notifications; tests swap it for a fake.
abstract class NotificationGateway {
  /// False where there are none, as on the web.
  bool get supported;

  /// Whether the user lets the app show notifications.
  Future<bool> allowed();

  /// Asks for that permission; true when it is there afterwards.
  Future<bool> requestPermission();

  /// Schedules [planned] and drops what else is scheduled, except [overdue]:
  /// notices whose time has come, still true, that the phone has not delivered
  /// yet. Ones already on screen stay.
  Future<void> replace(List<Notice> planned, {List<Notice> overdue});

  /// Shows [notice] now.
  Future<void> show(Notice notice);

  /// The route of each notification tapped while the app runs.
  Stream<String> get taps;

  /// The route of the notification that started the app, if one did.
  Future<String?> launchRoute();
}

/// The scheduled ids to cancel: those neither [planned] again nor [overdue].
Set<int> staleIds(
  Iterable<int> scheduled,
  List<Notice> planned,
  List<Notice> overdue,
) => scheduled.toSet().difference({
  for (final notice in planned) notice.id,
  for (final notice in overdue) notice.id,
});

/// Where there are no notifications.
class NoNotifications implements NotificationGateway {
  const NoNotifications();

  @override
  bool get supported => false;

  @override
  Future<bool> allowed() async => false;

  @override
  Future<bool> requestPermission() async => false;

  @override
  Future<void> replace(
    List<Notice> planned, {
    List<Notice> overdue = const [],
  }) async {}

  @override
  Future<void> show(Notice notice) async {}

  @override
  Stream<String> get taps => const Stream.empty();

  @override
  Future<String?> launchRoute() async => null;
}

/// The channel a notice goes to, by what it is about: the user can mute each
/// in the phone's settings.
(String, String) _channel(Notice notice) {
  final id = switch (notice.key.split(':').first) {
    'evening' => 'evening',
    'statement' || 'due' => 'cards',
    'budget' => 'budget',
    _ => 'recurring',
  };
  return (id, notice.channel.isEmpty ? id : notice.channel);
}

NotificationDetails _details(Notice notice) {
  final (id, name) = _channel(notice);
  return NotificationDetails(
    android: AndroidNotificationDetails(id, name),
    iOS: const DarwinNotificationDetails(),
  );
}

class PluginNotificationGateway implements NotificationGateway {
  final _plugin = FlutterLocalNotificationsPlugin();
  final _taps = StreamController<String>.broadcast();
  Future<void>? _ready;

  /// Sets the plugin up once; a failure is tried again next time.
  Future<void> _init() => _ready ??= _setUp().catchError((Object error) {
    _ready = null;
    throw error;
  });

  Future<void> _setUp() async {
    tz_data.initializeTimeZones();
    try {
      final zone = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(zone.identifier));
    } catch (_) {
      // An unknown zone name: fall back to Istanbul, where most users are.
      tz.setLocalLocation(tz.getLocation('Europe/Istanbul'));
    }
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_stat_melfi'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (response) {
        final route = response.payload;
        if (route != null) _taps.add(route);
      },
    );
  }

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  IOSFlutterLocalNotificationsPlugin? get _ios => _plugin
      .resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin
      >();

  @override
  bool get supported => true;

  @override
  Future<bool> allowed() async {
    await _init();
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      return (await _ios?.checkPermissions())?.isEnabled ?? false;
    }
    return await _android?.areNotificationsEnabled() ?? false;
  }

  @override
  Future<bool> requestPermission() async {
    await _init();
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      return await _ios?.requestPermissions(
            alert: true,
            badge: true,
            sound: true,
          ) ??
          false;
    }
    return await _android?.requestNotificationsPermission() ?? false;
  }

  @override
  Future<void> replace(
    List<Notice> planned, {
    List<Notice> overdue = const [],
  }) async {
    await _init();
    final waiting = await _plugin.pendingNotificationRequests();
    final ids = [for (final request in waiting) request.id];
    for (final id in staleIds(ids, planned, overdue)) {
      await _plugin.cancel(id: id);
    }
    // Scheduling an id again replaces it.
    for (final notice in planned) {
      final at = notice.at!;
      // The same wall clock time in the phone's zone.
      final when = tz.TZDateTime(
        tz.local,
        at.year,
        at.month,
        at.day,
        at.hour,
        at.minute,
      );
      if (!when.isAfter(tz.TZDateTime.now(tz.local))) continue;
      await _plugin.zonedSchedule(
        id: notice.id,
        title: notice.title,
        body: notice.body,
        scheduledDate: when,
        notificationDetails: _details(notice),
        // Exact alarms need a permission the app does not ask for.
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        payload: notice.route,
      );
    }
  }

  @override
  Future<void> show(Notice notice) async {
    await _init();
    await _plugin.show(
      id: notice.id,
      title: notice.title,
      body: notice.body,
      notificationDetails: _details(notice),
      payload: notice.route,
    );
  }

  @override
  Stream<String> get taps => _taps.stream;

  @override
  Future<String?> launchRoute() async {
    await _init();
    final details = await _plugin.getNotificationAppLaunchDetails();
    if (details == null || !details.didNotificationLaunchApp) return null;
    return details.notificationResponse?.payload;
  }
}

final notificationGatewayProvider = Provider<NotificationGateway>(
  (ref) => ref.watch(phoneProvider)
      ? PluginNotificationGateway()
      : const NoNotifications(),
);
