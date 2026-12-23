import '../../app/account.dart';
import '../../app/sync_service.dart';
import '../../core/format/dates.dart';
import '../../l10n/l10n.dart';

/// How a state of sync is marked. What fixes itself is [resting], not a
/// warning.
enum StatusTone { good, resting, attention }

/// What this device is called in a text that chooses by `device`.
String deviceWord({required bool phone}) => phone ? 'phone' : 'browser';

/// Whether only signing in again helps: the session ended, or the server
/// refuses the one this device still has.
bool needsSignIn(AccountState account, SyncStatus sync) =>
    account == AccountState.ended ||
    (account == AccountState.on && sync.phase == SyncPhase.signedOut);

/// How long a sync counts as just now.
const justNow = Duration(minutes: 1);

/// `Son eşitleme az önce`, `Son eşitleme bugün 09.14`, `Son eşitleme 21 Aralık
/// 09.14`.
String lastSyncText(
  AppLocalizations l10n,
  DateTime last, {
  required DateTime now,
}) {
  // A clock that was set back a little must not name a time to come.
  if (now.difference(last).abs() < justNow) return l10n.syncLastNow;
  final time = l10n.timeOfDay(last);
  if (dateOnly(last) == dateOnly(now)) return l10n.syncLastToday(time);
  return l10n.syncLastOn(
    last.year == now.year ? l10n.dayAndMonth(last) : l10n.longDate(last),
    time,
  );
}

/// How sync stands, in a word or two for its row in the settings.
String syncRowValue(
  AppLocalizations l10n,
  AccountState account,
  SyncStatus sync,
) {
  if (account == AccountState.off) return l10n.syncOff;
  if (needsSignIn(account, sync)) return l10n.syncAttention;
  return switch (sync.phase) {
    // Off for the moment until the service has heard of the account.
    SyncPhase.off || SyncPhase.upToDate => l10n.syncUpToDate,
    SyncPhase.waiting => l10n.syncWaiting,
    SyncPhase.offline => l10n.syncOffline,
    SyncPhase.signedOut ||
    SyncPhase.updateRequired ||
    SyncPhase.full ||
    SyncPhase.failed => l10n.syncAttention,
  };
}

/// How sync stands, for its page.
({String title, String detail, StatusTone tone}) syncStatusText(
  AppLocalizations l10n,
  AccountState account,
  SyncStatus sync, {
  required DateTime now,
  required bool phone,
}) {
  final device = deviceWord(phone: phone);
  final signIn = (
    title: l10n.syncSignInAgain,
    detail: l10n.syncSignInAgainDetail,
    tone: StatusTone.attention,
  );
  if (account == AccountState.off) {
    return (
      title: l10n.syncOff,
      detail: l10n.syncOffDetail(device),
      tone: StatusTone.resting,
    );
  }
  if (needsSignIn(account, sync)) return signIn;
  return switch (sync.phase) {
    SyncPhase.off || SyncPhase.upToDate => (
      title: l10n.syncUpToDate,
      detail: switch (sync.lastSync) {
        null => l10n.syncStarting,
        final last => lastSyncText(l10n, last, now: now),
      },
      tone: StatusTone.good,
    ),
    SyncPhase.waiting => (
      title: l10n.syncSending,
      detail: l10n.syncSendingDetail(sync.waiting),
      tone: StatusTone.resting,
    ),
    SyncPhase.offline => (
      title: l10n.syncOffline,
      detail: sync.waiting == 0
          ? l10n.syncOfflineNothing
          : l10n.syncOfflineDetail(sync.waiting),
      tone: StatusTone.resting,
    ),
    SyncPhase.signedOut => signIn,
    SyncPhase.updateRequired => (
      title: l10n.syncUpdate,
      detail: l10n.syncUpdateDetail,
      tone: StatusTone.attention,
    ),
    SyncPhase.full => (
      title: l10n.syncFull,
      detail: l10n.syncFullDetail(device),
      tone: StatusTone.attention,
    ),
    SyncPhase.failed => (
      title: l10n.syncFailed,
      detail: l10n.syncFailedDetail,
      tone: StatusTone.resting,
    ),
  };
}
