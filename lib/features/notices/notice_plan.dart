import 'package:flutter/foundation.dart';

import '../../app/prefs.dart';
import '../../core/format/dates.dart';
import '../../data/db/database.dart';
import '../../domain/budget.dart';
import '../../domain/card_cycle.dart';
import '../../domain/recurrence.dart';
import '../../domain/year_month.dart';
import '../recurring/recurring_model.dart';
import '../wallet/wallet_model.dart';
import '../../l10n/l10n.dart';

/// One notification to be.
@immutable
class Notice {
  const Notice({
    required this.key,
    this.at,
    required this.title,
    required this.body,
    required this.route,
    this.channel = '',
  });

  /// Names what it is about and when, such as `due:<card>:<date>:0`.
  final String key;

  /// When it fires; null means at once.
  final DateTime? at;
  final String title;
  final String body;

  /// Where a tap leads: `add`, `card:<id>`, `budget` or `home`.
  final String route;

  /// The name of the channel it goes to, in the language of the app: the
  /// phone lists it in its notification settings.
  final String channel;

  /// A 31-bit number that is the same for [key] on every run (FNV-1a), so a
  /// scheduled notice can be replaced.
  int get id {
    var hash = 0x811c9dc5;
    for (final unit in key.codeUnits) {
      hash = ((hash ^ unit) * 0x01000193) & 0xffffffff;
    }
    return hash & 0x7fffffff;
  }

  @override
  String toString() => 'Notice($key at $at: $title / $body)';
}

/// The channel a notice goes to, by what it is about: the user can mute each
/// in the phone's settings.
String noticeChannel(AppLocalizations l10n, String key) =>
    switch (key.split(':').first) {
      'evening' => l10n.noticesEvening,
      'statement' || 'due' => l10n.cardWarningsTitle,
      'budget' => l10n.noticesBudget,
      _ => l10n.rulesTitle,
    };

/// How far ahead notices are scheduled, in days.
const _horizonDays = 35;
const _eveningDays = 14;

/// The hour of card and recurring notices.
const _morning = 10;

String _day(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

/// Everything to schedule from [now] on, soonest first and at most [limit].
/// [written] counts the records each rule has written.
List<Notice> planNotices({
  required AppLocalizations l10n,
  required DateTime now,
  required AppPrefs prefs,
  required Wallet wallet,
  required List<RuleView> rules,
  Map<String, int> written = const {},
  required List<Movement> moves,
  int limit = 60,
}) {
  final today = dateOnly(now);
  DateTime later(int days, [DateTime? from]) {
    final d = from ?? today;
    return DateTime(d.year, d.month, d.day + days);
  }

  final until = later(_horizonDays);
  final out = <Notice>[];
  void add(
    String key,
    DateTime day,
    String title,
    String body,
    String route, {
    int hour = _morning,
  }) {
    final at = DateTime(day.year, day.month, day.day, hour);
    if (!at.isAfter(now) || day.isAfter(until)) return;
    out.add(
      Notice(
        key: key,
        at: at,
        title: title,
        body: body,
        route: route,
        channel: noticeChannel(l10n, key),
      ),
    );
  }

  final choice = prefs.notices;
  if (choice.evening) {
    // Rules write on their own; only what the user entered counts.
    final enteredToday = moves.any(
      (m) =>
          m.deletedAt == null &&
          m.ruleId == null &&
          dateOnly(m.createdAt) == today,
    );
    for (var i = enteredToday ? 1 : 0; i < _eveningDays; i++) {
      final day = later(i);
      add(
        'evening:${_day(day)}',
        day,
        l10n.noticeEveningTitle,
        l10n.noticeEveningBody,
        'add',
        hour: choice.eveningHour,
      );
    }
  }

  for (final v in wallet.cards) {
    final card = v.card;
    final route = 'card:${card.id}';
    final owes = v.debtKurus > 0;
    // The first cut after today, and the one after it.
    final upcoming = nextCutOnOrAfter(card.statementDay, later(1));
    final following = nextCutOnOrAfter(card.statementDay, later(1, upcoming));
    final entered = v.due.statementKurus != null;

    if (choice.statement && owes) {
      for (final cut in [
        if (v.due.cut == today && !entered) today,
        upcoming,
        following,
      ]) {
        add(
          'statement:${card.id}:${_day(cut)}',
          cut,
          l10n.noticeStatementTitle(card.name),
          l10n.noticeStatementBody,
          route,
        );
      }
    }

    if (!choice.due) continue;
    void payment(DateTime cut, DateTime due, String body) {
      for (final before in {wallet.warnDays, 0}) {
        final day = later(-before, due);
        // The statement it speaks of must be there already.
        if (day.isBefore(cut)) continue;
        add(
          'due:${card.id}:${_day(due)}:$before',
          day,
          before == 0
              ? l10n.noticeDueToday(card.name)
              : l10n.noticeDueIn(card.name, before),
          body,
          route,
        );
      }
    }

    final unknown = l10n.noticeNoStatement;
    final left = v.due.remainingKurus;
    if (left == null ? owes : left > 0) {
      payment(
        v.due.cut,
        v.due.due,
        left == null ? unknown : l10n.noticeStatementLeft(prefs.money(left)),
      );
    }
    if (owes) {
      payment(upcoming, dueAfter(upcoming, card.dueDay), unknown);
    }
  }

  for (final v in rules) {
    if (!v.running) continue;
    final rule = v.rule;
    if (!choice.written && !rule.remind) continue;
    final amount = prefs.money(rule.amountKurus);
    final dates = nextDates(
      rule,
      today: today,
      written: written[rule.id] ?? 0,
      count: _horizonDays + 2,
    );
    for (final date in dates) {
      if (choice.written) {
        add(
          'written:${rule.id}:${_day(date)}',
          date,
          l10n.noticeRuleToday(rule.name),
          rule.autoPost && !rule.isVariable
              ? l10n.noticeRulePosts(amount)
              : l10n.noticeRuleWaits,
          'home',
        );
      }
      if (rule.remind) {
        add(
          'remind:${rule.id}:${_day(date)}',
          later(-1, date),
          l10n.noticeRuleTomorrow(rule.name),
          amount,
          'home',
        );
      }
    }
  }

  out.sort((a, b) {
    final byTime = a.at!.compareTo(b.at!);
    return byTime != 0 ? byTime : a.key.compareTo(b.key);
  });
  return out.length > limit ? out.sublist(0, limit) : out;
}

/// How every budget notice key of [month] starts.
String budgetKeyPrefix(YearMonth month) =>
    'budget:${month.year}-${month.month.toString().padLeft(2, '0')}:';

/// Budget notices not in [sent] yet, one per category, month and level.
List<Notice> budgetNotices(
  AppLocalizations l10n,
  Budget budget,
  YearMonth month,
  Set<String> sent,
  AppPrefs prefs,
) {
  if (!prefs.notices.budget) return const [];
  final prefix = budgetKeyPrefix(month);
  return [
    for (final line in budget.lines)
      if (line.state != BudgetState.within)
        if ('$prefix${line.category.id}:${line.state.name}' case final key
            when !sent.contains(key))
          Notice(
            key: key,
            title: line.state == BudgetState.over
                ? l10n.noticeBudgetOver(line.category.name)
                : l10n.noticeBudgetNear(line.category.name),
            body:
                '${prefs.money(line.spentKurus)} / '
                '${prefs.money(line.limitKurus)}',
            route: 'budget',
            channel: noticeChannel(l10n, key),
          ),
  ];
}
