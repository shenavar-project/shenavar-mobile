/// The desktop's DTOs (`crates/dto`), read from the JSON the core answers with. Field names and
/// tags are the serde ones; an unknown tag reads as `unknown`, as `#[serde(other)]` does in Rust.
/// Nothing here calculates: every number is the core's (`rules`), the screens only draw it.
library;

import '../core/fa.dart';

typedef Json = Map<String, dynamic>;

int _i(Object? v) => (v as num?)?.toInt() ?? 0;
int? _oi(Object? v) => (v as num?)?.toInt();
List<T> _list<T>(Object? v, T Function(Json) f) => (v as List<dynamic>? ?? const []).map((e) => f(e as Json)).toList();

/// A Jalali date as the core sends it.
class JDate implements Comparable<JDate> {
  const JDate(this.year, this.month, this.day);
  factory JDate.fromJson(Json j) => JDate(_i(j['year']), _i(j['month']), _i(j['day']));

  final int year, month, day;

  /// `1405/07/19`, as dev-api's routes take it.
  String get path => '$year/${month.toString().padLeft(2, '0')}/${day.toString().padLeft(2, '0')}';

  /// `1405-07-19`, as the demo's file names have it.
  String get key => path.replaceAll('/', '-');

  @override
  int compareTo(JDate o) => year != o.year
      ? year - o.year
      : month != o.month
      ? month - o.month
      : day - o.day;

  @override
  bool operator ==(Object other) => other is JDate && compareTo(other) == 0;
  @override
  int get hashCode => Object.hash(year, month, day);
}

/// Every term of the day formula: `worked = presence + leave − late − early`.
class Breakdown {
  const Breakdown({
    this.presence = 0,
    this.leave = 0,
    this.late = 0,
    this.early = 0,
    this.worked = 0,
    this.result = 0,
    this.outside = 0,
    this.bridged = 0,
    this.doubled = 0,
    this.deficit = 0,
  });
  factory Breakdown.fromJson(Json j) => Breakdown(
    presence: _i(j['presence']),
    leave: _i(j['leave']),
    late: _i(j['late']),
    early: _i(j['early']),
    worked: _i(j['worked']),
    result: _i(j['result']),
    outside: _i(j['outside']),
    bridged: _i(j['bridged']),
    doubled: _i(j['doubled']),
    deficit: _i(j['deficit']),
  );
  final int presence, leave, late, early, worked, result, outside, bridged, doubled, deficit;

  /// Lateness or early leaving in the core hours (counted double), or a fixed day's shortage
  /// doubled (policy `fixed_shortage_double`).
  bool get core => late > 0 || early > 0 || doubled > 0;
}

enum Approval { pending, approved, rejected, unknown }

Approval approvalOf(Object? s) => switch (s) {
  'pending' => Approval.pending,
  'approved' => Approval.approved,
  'rejected' => Approval.rejected,
  _ => Approval.unknown,
};

enum DayKind { work, telework, weekend, holiday, unknown }

DayKind dayKindOf(Object? s) => switch (s) {
  'work' => DayKind.work,
  'telework' => DayKind.telework,
  'weekend' => DayKind.weekend,
  'holiday' => DayKind.holiday,
  _ => DayKind.unknown,
};

class Punch {
  const Punch({required this.at, required this.isIn, required this.status, this.source = 'device'});
  factory Punch.fromJson(Json j) => Punch(
    at: _i(j['at']),
    isIn: j['kind'] == 'in',
    status: approvalOf(j['status']),
    source: (j['source'] as String?) ?? 'device',
  );
  final int at;
  final bool isIn;
  final Approval status;

  /// device, manual, unlisted, mission.
  final String source;
}

/// hourly (with times), daily, sick, women, unpaid, unknown.
class LeaveKind {
  const LeaveKind(this.type, [this.start, this.end]);
  factory LeaveKind.fromJson(Json j) => LeaveKind((j['type'] as String?) ?? 'unknown', _oi(j['start']), _oi(j['end']));
  final String type;
  final int? start, end;
  bool get hourly => type == 'hourly';

  String get name => switch (type) {
    'hourly' => 'مرخصی ساعتی',
    'daily' => 'مرخصی روزانه',
    'sick' => 'استعلاجی',
    'women' => 'استعلاجی خانم‌ها',
    'unpaid' => 'مرخصی بدون حقوق',
    _ => 'مرخصی',
  };
}

class Leave {
  const Leave({required this.id, required this.date, required this.jalali, required this.kind, required this.status});
  factory Leave.fromJson(Json j) => Leave(
    id: (j['id'] as String?) ?? '',
    date: (j['date'] as String?) ?? '',
    jalali: JDate.fromJson(j['jalali'] as Json),
    kind: LeaveKind.fromJson(j['kind'] as Json),
    status: approvalOf(j['status']),
  );
  final String id;
  final String date;
  final JDate jalali;
  final LeaveKind kind;
  final Approval status;
}

/// future, in_progress, off, daily_leave, complete (with its breakdown), incomplete (with a
/// reason: no_punches, unpaired_punch, invalid_leave), unknown. On a past problem day, [counted]
/// is what the balance counts for it.
class DayState {
  const DayState(this.state, {this.breakdown, this.reason, this.counted});
  factory DayState.fromJson(Json j) => DayState(
    (j['state'] as String?) ?? 'unknown',
    breakdown: j['breakdown'] == null ? null : Breakdown.fromJson(j['breakdown'] as Json),
    reason: j['reason'] as String?,
    counted: j['counted'] is Json ? Breakdown.fromJson(j['counted'] as Json) : null,
  );
  final String state;
  final Breakdown? breakdown;
  final String? reason;

  /// What the balance counts for a past problem day in place of its own figure (asked
  /// 1405/09/25): an incomplete day's whole pairs, or the day without the leave that doesn't fit;
  /// a day entered after the core start, the whole day until a leave ([DaySummary.lateAbsent]).
  final Breakdown? counted;

  /// The figure the balance counts for the day: [counted], else a complete day's own.
  Breakdown? get figure => counted ?? breakdown;

  bool get complete => state == 'complete';
  bool get incomplete => state == 'incomplete';
  bool get off => state == 'off';
  bool get future => state == 'future';
  bool get dailyLeave => state == 'daily_leave';
  bool get inProgress => state == 'in_progress';
}

class DaySummary {
  const DaySummary({
    required this.date,
    required this.jalali,
    required this.weekday,
    required this.kind,
    required this.state,
    required this.isToday,
    required this.provisional,
    required this.issues,
    required this.noted,
    this.firstIn,
    this.lastOut,
    this.unpaired = const [],
    this.holiday,
    this.leave,
    this.lateAbsent = false,
  });
  factory DaySummary.fromJson(Json j) => DaySummary(
    date: (j['date'] as String?) ?? '',
    jalali: JDate.fromJson(j['jalali'] as Json),
    weekday: (j['weekday'] as String?) ?? 'saturday',
    kind: dayKindOf(j['kind']),
    state: DayState.fromJson(j['state'] as Json),
    isToday: j['is_today'] == true,
    provisional: j['provisional'] == true,
    issues: (j['issues'] as List<dynamic>? ?? const []).cast<String>(),
    noted: j['noted'] == true,
    firstIn: _oi(j['first_in']),
    lastOut: _oi(j['last_out']),
    unpaired: _list(j['unpaired'], Punch.fromJson),
    holiday: j['holiday'] as String?,
    leave: j['leave'] is Json ? LeaveKind.fromJson(j['leave'] as Json) : null,
    lateAbsent: j['late_absent'] == true,
  );
  final String date;
  final JDate jalali;
  final String weekday;
  final DayKind kind;
  final DayState state;
  final bool isToday, provisional, noted;
  final List<String> issues;
  final int? firstIn, lastOut;

  /// The punches without a pair, oldest first: an entry here lacks its exit, an exit its entry.
  final List<Punch> unpaired;
  final String? holiday;

  /// The kind of a whole-day leave (`daily_leave`): daily, sick, women or unpaid, so it is named
  /// rather than always «روزانه»; null on other days and from an older core.
  final LeaveKind? leave;

  /// Entered after the core start with no leave reaching the entry, a past day: the balance counts
  /// it whole ([DayState.counted]) until a leave is filed (1405/09/25).
  final bool lateAbsent;

  /// The day needs a leave: its entry came after the core start with none reaching it.
  bool get lateEntry => issues.contains('late_entry');

  /// [DayState.counted] is a problem day's partial count (its whole pairs, or without the leave
  /// that doesn't fit), not the whole day for a late entry.
  bool get countedPartly => state.incomplete && state.counted != null && !lateAbsent;

  bool get workday => kind == DayKind.work || kind == DayKind.telework;
}

class Totals {
  const Totals({
    this.balance = 0,
    this.leaveUsed = 0,
    this.countedDays = 0,
    this.incompleteDays = 0,
    this.deficitDays = 0,
    this.overtimeDays = 0,
    this.grossDeficit = 0,
    this.grossOvertime = 0,
    this.corePenalty = 0,
  });
  factory Totals.fromJson(Json j) => Totals(
    balance: _i(j['balance']),
    leaveUsed: _i(j['leave_used']),
    countedDays: _i(j['counted_days']),
    incompleteDays: _i(j['incomplete_days']),
    deficitDays: _i(j['deficit_days']),
    overtimeDays: _i(j['overtime_days']),
    grossDeficit: _i(j['gross_deficit']),
    grossOvertime: _i(j['gross_overtime']),
    corePenalty: _i(j['core_penalty']),
  );
  final int balance, leaveUsed, countedDays, incompleteDays, deficitDays, overtimeDays;
  final int grossDeficit, grossOvertime, corePenalty;
}

class CatchUp {
  const CatchUp(this.daysLeft, this.perDay, {this.reachable = true});
  final int daysLeft, perDay;

  /// Whether a work day can hold the required day and [perDay] more (the core's); an older core
  /// sends none.
  final bool reachable;
}

class Month {
  const Month({
    required this.start,
    required this.end,
    required this.month,
    required this.days,
    required this.totals,
    this.catchUp,
  });
  factory Month.fromJson(Json j) {
    final days = _list(j['days'], DaySummary.fromJson);
    final c = j['catch_up'] as Json?;
    return Month(
      start: days.isEmpty ? const JDate(0, 0, 0) : days.first.jalali,
      end: days.isEmpty ? const JDate(0, 0, 0) : days.last.jalali,
      month: JDate.fromJson(j['month'] as Json),
      days: days,
      totals: Totals.fromJson(j['totals'] as Json? ?? const {}),
      catchUp: c == null
          ? null
          : CatchUp(_i(c['days_left']), _i(c['per_day']), reachable: c['reachable'] as bool? ?? true),
    );
  }

  /// The first and last day shown.
  final JDate start, end;

  /// The period, named by its month (`day` is 1).
  final JDate month;
  final List<DaySummary> days;
  final Totals totals;
  final CatchUp? catchUp;
}

class Policy {
  const Policy({
    this.required = 540,
    this.floatStart = 480,
    this.coreStart = 600,
    this.coreEnd = 960,
    this.floatEnd = 1020,
    this.countFrom = 450,
    this.countUntil = 1200,
    this.dailyLeave = 540,
    this.coreDouble = true,
    this.eveningLeave = true,
    this.gapFree = 5,
    this.hourlyLeaveMax = 240,
    this.lateEntryAbsent = true,
    this.gapNeedsLeave = true,
  });
  factory Policy.fromJson(Json? j) => j == null
      ? const Policy()
      : Policy(
          required: _i(j['required']),
          floatStart: _i(j['float_start']),
          coreStart: _i(j['core_start']),
          coreEnd: _i(j['core_end']),
          floatEnd: _i(j['float_end']),
          countFrom: _i(j['count_from']),
          countUntil: _i(j['count_until']),
          dailyLeave: _i(j['daily_leave']),
          coreDouble: j['core_double'] != false,
          eveningLeave: j['evening_leave_enabled'] != false,
          gapFree: _i(j['gap_free']),
          hourlyLeaveMax: j['hourly_leave_max'] == null ? 240 : _i(j['hourly_leave_max']),
          lateEntryAbsent: j['late_entry_absent'] != false,
          gapNeedsLeave: j['gap_needs_leave'] != false,
        );
  final int required, floatStart, coreStart, coreEnd, floatEnd, countFrom, countUntil;
  final int dailyLeave, gapFree;

  /// The longest hourly leave (0 = no cap): a longer one is only warned of.
  final int hourlyLeaveMax;
  final bool coreDouble, eveningLeave;

  /// A past day entered after the core start counts whole until a leave is filed.
  final bool lateEntryAbsent;

  /// A break longer than [gapFree] in the floating hours, with no hourly leave over it, is a
  /// `long_gap` problem (asked 1405/09/25); the day's figure doesn't change.
  final bool gapNeedsLeave;

  /// Whether a leave of [minutes] fits the hourly cap.
  bool hourlyFits(int minutes) => hourlyLeaveMax == 0 || minutes <= hourlyLeaveMax;
}

/// The system's own figures for a day (gross, never netted).
class SystemDay {
  const SystemDay(this.presence, this.leave, this.overtime, this.deficit);
  factory SystemDay.fromJson(Json j) =>
      SystemDay(_i(j['presence']), _i(j['leave']), _i(j['overtime']), _i(j['deficit']));
  final int presence, leave, overtime, deficit;

  /// In the core's sign: positive = deficit.
  int get net => deficit - overtime;
}

class DayDetail {
  const DayDetail({
    required this.day,
    required this.punches,
    required this.leaves,
    required this.policy,
    required this.noted,
    required this.canNote,
    required this.noteReadonly,
    this.system,
  });
  factory DayDetail.fromJson(Json j) => DayDetail(
    day: DaySummary.fromJson(j['day'] as Json),
    punches: _list(j['punches'], Punch.fromJson),
    leaves: _list(j['leaves'], Leave.fromJson),
    policy: Policy.fromJson(j['policy'] as Json?),
    system: j['system'] == null ? null : SystemDay.fromJson(j['system'] as Json),
    noted: _list(j['noted'], Punch.fromJson),
    canNote: j['can_note'] == true,
    noteReadonly: j['note_readonly'] == true,
  );
  final DaySummary day;
  final List<Punch> punches;
  final List<Leave> leaves;
  final Policy policy;
  final SystemDay? system;
  final List<Punch> noted;
  final bool canNote, noteReadonly;
}

/// day_off, daily_leave, no_punch_yet, leave_at, evening_leave_booked, out_of_reach, done,
/// incomplete, unknown.
class ExitState {
  const ExitState(this.state, {this.at, this.inMinutes, this.until, this.left, this.breakdown, this.reason});
  factory ExitState.fromJson(Json j) => ExitState(
    (j['state'] as String?) ?? 'unknown',
    at: _oi(j['at']),
    inMinutes: _oi(j['in_minutes']),
    until: _oi(j['until']),
    left: _oi(j['left']),
    breakdown: j['breakdown'] == null ? null : Breakdown.fromJson(j['breakdown'] as Json),
    reason: j['reason'] as String?,
  );
  final String state;
  final int? at, inMinutes, until, left;
  final Breakdown? breakdown;
  final String? reason;
}

class Today {
  const Today({
    required this.date,
    required this.jalali,
    required this.weekday,
    required this.kind,
    required this.now,
    required this.punches,
    required this.leaves,
    required this.exit,
    required this.monthBalance,
    this.firstIn,
    this.ifOutNow,
    this.assumedIn,
    this.assumedOut,
    this.provisional = false,
    this.notes = const [],
    this.unpaired = const [],
  });
  factory Today.fromJson(Json j) => Today(
    date: (j['date'] as String?) ?? '',
    jalali: JDate.fromJson(j['jalali'] as Json),
    weekday: (j['weekday'] as String?) ?? 'saturday',
    kind: dayKindOf(j['kind']),
    now: _i(j['now']),
    firstIn: _oi(j['first_in']),
    punches: _list(j['punches'], Punch.fromJson),
    leaves: _list(j['leaves'], Leave.fromJson),
    exit: ExitState.fromJson(j['exit'] as Json),
    ifOutNow: j['if_out_now'] == null ? null : Breakdown.fromJson(j['if_out_now'] as Json),
    monthBalance: _i(j['month_balance']),
    assumedIn: _oi(j['assumed_in']),
    assumedOut: _oi(j['assumed_out']),
    provisional: j['provisional'] == true,
    notes: (j['notes'] as List<dynamic>? ?? const []).map((e) => e as Json).toList(),
    unpaired: _list(j['unpaired'], Punch.fromJson),
  );
  final String date;
  final JDate jalali;
  final String weekday;
  final DayKind kind;
  final int now;
  final int? firstIn, assumedIn, assumedOut;
  final List<Punch> punches;
  final List<Leave> leaves;
  final ExitState exit;
  final Breakdown? ifOutNow;
  final int monthBalance;

  /// Today's figures count a noted time (the system has none yet).
  final bool provisional;

  /// What today's times mean (`dto::TimeNote`, tagged): before_float, late_in_core, …
  final List<Json> notes;

  /// While today is incomplete for a punch without a pair: those punches, so the missing side is named.
  final List<Punch> unpaired;

  bool get workday => kind == DayKind.work || kind == DayKind.telework;
}

class Issue {
  const Issue({
    required this.jalali,
    required this.kind,
    this.firstIn,
    this.lastOut,
    this.leaveStart,
    this.leaveEnd,
    this.unpaired = const [],
    this.gaps = const [],
    this.critical = false,
  });
  factory Issue.fromJson(Json j) => Issue(
    jalali: JDate.fromJson(j['jalali'] as Json),
    kind: (j['kind'] as String?) ?? 'unknown',
    firstIn: _oi(j['first_in']),
    lastOut: _oi(j['last_out']),
    leaveStart: _oi(j['leave_start']),
    leaveEnd: _oi(j['leave_end']),
    unpaired: _list(j['unpaired'], Punch.fromJson),
    gaps: _list(j['gaps'], Span.fromJson),
    critical: j['critical'] == true,
  );
  final JDate jalali;

  /// unpaired_punch, no_punches, invalid_leave, work_on_day_off, pending_request,
  /// rejected_request, remote_not_entered, duplicate_leave, late_entry, long_gap, unknown.
  final String kind;
  final int? firstIn, lastOut, leaveStart, leaveEnd;

  /// For unpaired_punch: the punches without a pair, oldest first (an entry here lacks its exit).
  final List<Punch> unpaired;

  /// For long_gap: the breaks with no leave over them, in the floating hours.
  final List<Span> gaps;

  /// A figure stays wrong until it is fixed (the core's `IssueKind::critical`): the badge is red
  /// while one of these is open, else yellow (1405/09/25).
  final bool critical;

  /// About punches (the filter's «ترددها»), else about requests.
  bool get aboutPunches => const {
    'unpaired_punch',
    'no_punches',
    'invalid_leave',
    'work_on_day_off',
    'remote_not_entered',
    'late_entry',
    'long_gap',
  }.contains(kind);
}

/// A stretch of a day, minutes since midnight (`dto::SpanDto`).
class Span {
  const Span(this.start, this.end);
  factory Span.fromJson(Json j) => Span(_i(j['start']), _i(j['end']));
  final int start, end;
  int get length => end - start;
  Json toJson() => {'start': start, 'end': end};
}

class PunchRequest {
  const PunchRequest(this.jalali, this.date, this.at, this.isIn, this.status);
  factory PunchRequest.fromJson(Json j) => PunchRequest(
    JDate.fromJson(j['jalali'] as Json),
    (j['date'] as String?) ?? '',
    _i(j['at']),
    j['kind'] == 'in',
    approvalOf(j['status']),
  );
  final JDate jalali;
  final String date;
  final int at;
  final bool isIn;
  final Approval status;
}

class Mission {
  const Mission(this.date, this.jalali, this.start, this.end, this.status);
  factory Mission.fromJson(Json j) => Mission(
    (j['date'] as String?) ?? '',
    JDate.fromJson(j['jalali'] as Json),
    _i(j['start']),
    _i(j['end']),
    approvalOf(j['status']),
  );
  final String date;
  final JDate jalali;
  final int start, end;
  final Approval status;
}

class Overtime {
  const Overtime(this.id, this.date, this.jalali, this.start, this.end, this.status);
  factory Overtime.fromJson(Json j) => Overtime(
    (j['id'] as String?) ?? '',
    (j['date'] as String?) ?? '',
    JDate.fromJson(j['jalali'] as Json),
    _i(j['start']),
    _i(j['end']),
    approvalOf(j['status']),
  );
  final String id, date;
  final JDate jalali;
  final int start, end;
  final Approval status;
}

class Leaves {
  const Leaves({
    required this.leaves,
    required this.used,
    required this.punchRequests,
    this.missions = const [],
    this.overtime = const [],
    this.dailyLeave = 540,
    this.toEndOfYear,
    this.toEndOfLastPeriod,
    this.womenUsed,
    this.womenAllowed,
    this.sickUsed,
    this.sickAllowed,
  });
  factory Leaves.fromJson(Json j) {
    final b = j['balance'] as Json?;
    final l = j['limits'] as Json?;
    return Leaves(
      leaves: _list(j['leaves'], Leave.fromJson),
      used: _i(j['used']),
      punchRequests: _list(j['punch_requests'], PunchRequest.fromJson),
      missions: _list(j['missions'], Mission.fromJson),
      overtime: _list(j['overtime'], Overtime.fromJson),
      dailyLeave: _oi(j['daily_leave']) ?? 540,
      toEndOfYear: _oi(b?['to_end_of_year']),
      toEndOfLastPeriod: _oi(b?['to_end_of_last_period']),
      womenUsed: _oi(l?['women_used']),
      womenAllowed: _oi(l?['women_allowed']),
      sickUsed: _oi(l?['sick_used']),
      sickAllowed: _oi(l?['sick_allowed']),
    );
  }
  final List<Leave> leaves;
  final int used, dailyLeave;
  final List<PunchRequest> punchRequests;
  final List<Mission> missions;
  final List<Overtime> overtime;
  final int? toEndOfYear, toEndOfLastPeriod, womenUsed, womenAllowed, sickUsed, sickAllowed;
}

/// A leave kind the connected system files (`StatusDto::leave_types`): `hourly`, `daily`, `sick`,
/// `women`, `unpaid_sick` or `unpaid`.
class LeaveType {
  const LeaveType(this.kind, this.name);
  final String kind, name;

  bool get wholeDay => kind != 'hourly';

  /// Its name in the menus, in the words of the system it goes to (the desktop's
  /// `leaves::Kind::label`): the new system says «بانوان» and tells paid sick leave from unpaid.
  String label(bool es) => switch ((kind, es)) {
    ('hourly', true) => 'استحقاقی ساعتی',
    ('hourly', false) => 'ساعتی',
    ('daily', true) => 'استحقاقی روزانه',
    ('sick', true) => 'استعلاجی با حقوق',
    ('sick', false) => 'استعلاجی',
    ('women', true) => 'بانوان',
    ('women', false) => 'استعلاجی خانم‌ها',
    ('unpaid_sick', _) => 'استعلاجی بدون حقوق',
    ('unpaid', _) => 'بدون حقوق',
    _ => 'استحقاقی',
  };

  /// What it costs, under its name.
  String get hint => switch (kind) {
    'hourly' => 'ساعت‌هایش از سهمیه کم می‌شود',
    'sick' => 'سهمیه را کم نمی‌کند؛ سقف سالانه دارد',
    'women' => 'سهمیه را کم نمی‌کند؛ دوره‌ای یک روز',
    'unpaid_sick' || 'unpaid' => 'سهمیه را کم نمی‌کند؛ این روزها حقوق ندارند',
    _ => 'از سهمیه مرخصی کم می‌شود',
  };

  static const order = ['hourly', 'daily', 'sick', 'women', 'unpaid_sick', 'unpaid'];
}

class Status {
  const Status({
    this.username = '',
    this.fullName = '',
    this.loggedIn = false,
    this.baseUrl = '',
    this.system = 'auto',
    this.appVersion = '',
    this.policy = const Policy(),
    this.remoteWeekdays = const [],
    this.remoteDates = const [],
    this.notifyRemote = true,
    this.leaveTypes = const [],
    this.leaveTypesListed = false,
    this.periodStartDay = 1,
    this.period,
    this.pollMinutes = 15,
    this.canSubmit = true,
    this.canWithdraw = true,
    this.canModify = false,
    this.canOvertime = true,
    this.canMission = false,
    this.remoteAsMission = false,
    this.quickEntry = 480,
    this.quickExit = 1020,
    this.requestReason = '',
    this.closeOtherSession = true,
    this.notifications = true,
    this.notifyBeforeMinutes = 10,
    this.notifySound = true,
    this.sound = 'punch',
    this.notifyDecisions = true,
    this.notifyBirthdays = true,
    this.notifyOwnBirthday = true,
    this.birthdayPopup = true,
    this.birthdayDaysBefore = 7,
    this.womenDay = false,
    this.disclaimerAccepted = false,
    this.notifyWomenDay = true,
    this.womenDayRemindDays = 3,
    this.acceptInvalidCerts = false,
    this.utcOffsetMinutes,
    this.lastSync,
    this.lastError,
    this.reachable,
    this.doNotDisturb = false,
  });
  factory Status.fromJson(Json j) => Status(
    username: (j['username'] as String?) ?? '',
    fullName: (j['full_name'] as String?) ?? '',
    loggedIn: j['logged_in'] == true,
    baseUrl: (j['base_url'] as String?) ?? '',
    system: (j['system'] as String?) ?? 'auto',
    appVersion: (j['app_version'] as String?) ?? '',
    lastSync: _oi(j['last_sync']),
    lastError: j['last_error'] as String?,
    policy: Policy.fromJson(j['policy'] as Json?),
    remoteWeekdays: (j['remote_weekdays'] as List<dynamic>? ?? const []).cast<String>(),
    remoteDates: (j['remote_dates'] as List<dynamic>? ?? const []).cast<String>(),
    notifyRemote: j['notify_remote'] != false,
    leaveTypes: (j['leave_types'] as List<dynamic>? ?? const [])
        .map((e) => LeaveType((e as Json)['kind'] as String, (e['name'] as String?) ?? ''))
        .toList(),
    leaveTypesListed: j['leave_types_listed'] == true,
    periodStartDay: _oi(j['period_start_day']) ?? 1,
    period: j['period'] is Map ? JDate.fromJson((j['period'] as Map).cast<String, dynamic>()) : null,
    pollMinutes: _oi(j['poll_minutes']) ?? 15,
    canSubmit: j['can_submit'] != false,
    canWithdraw: j['can_withdraw'] != false,
    canModify: j['can_modify'] == true,
    canOvertime: j['can_overtime'] != false,
    canMission: j['can_mission'] == true,
    remoteAsMission: j['remote_as_mission'] == true,
    quickEntry: _oi(j['quick_entry']) ?? 480,
    quickExit: _oi(j['quick_exit']) ?? 1020,
    requestReason: (j['request_reason'] as String?) ?? '',
    closeOtherSession: j['close_other_session'] != false,
    notifications: j['notifications'] != false,
    notifyBeforeMinutes: _oi(j['notify_before_minutes']) ?? 10,
    notifySound: j['notify_sound'] != false,
    sound: (j['sound'] as String?) ?? 'punch',
    notifyDecisions: j['notify_decisions'] != false,
    notifyBirthdays: j['notify_birthdays'] != false,
    notifyOwnBirthday: j['notify_own_birthday'] != false,
    birthdayPopup: j['birthday_popup'] != false,
    birthdayDaysBefore: _oi(j['birthday_days_before']) ?? 7,
    womenDay: j['women_day'] == true,
    disclaimerAccepted: j['disclaimer_accepted'] == true,
    notifyWomenDay: j['notify_women_day'] != false,
    womenDayRemindDays: _oi(j['women_day_remind_days']) ?? 3,
    acceptInvalidCerts: j['accept_invalid_certs'] == true,
    utcOffsetMinutes: _oi(j['utc_offset_minutes']),
    reachable: j['reachable'] as bool?,
    doNotDisturb: j['do_not_disturb'] == true,
  );
  final String username, fullName, baseUrl, system, appVersion, requestReason;

  /// The leave-time notification's sound (the desktop's «صدای اعلان»): one of [sounds]' ids,
  /// unless [notifySound] is off (silent). A desktop user's own file (`custom`) plays the default
  /// here.
  final String sound;
  final bool notifySound;
  final bool loggedIn, canSubmit, canWithdraw, canModify, canOvertime, canMission, remoteAsMission;
  final bool acceptInvalidCerts, closeOtherSession, leaveTypesListed, notifyRemote;
  final bool notifications, notifyDecisions, notifyBirthdays, notifyOwnBirthday, birthdayPopup;
  final bool womenDay, notifyWomenDay;

  /// The core's config has the disclaimer in force accepted (`accept_disclaimer`).
  final bool disclaimerAccepted;

  /// The system answered the last call that went to it (sign-in, sync, sending, `ping`); false
  /// when it failed for the network; null before the first try. The profile's dot.
  final bool? reachable;

  /// «مزاحم نشو» (config `do_not_disturb`): no reminders, and the profile's dot is red.
  final bool doNotDisturb;
  final int? lastSync, utcOffsetMinutes;
  final String? lastError;
  final Policy policy;
  final List<String> remoteWeekdays;

  /// One-off remote days, Gregorian ISO (`2026-10-11`).
  final List<String> remoteDates;
  final List<LeaveType> leaveTypes;
  final int periodStartDay, pollMinutes, quickEntry, quickExit, birthdayDaysBefore, notifyBeforeMinutes;
  final int womenDayRemindDays;

  /// The period today is in, by the Jalali month it ends in (`day` 1): with periods from the 21st,
  /// 21 Azar is already in Dey's. Absent from an older core: today's Jalali month.
  final JDate? period;

  /// The new system (`es.…`).
  bool get es => system == 'es';

  /// The leave kinds the request form offers, in the menus' order (the desktop's
  /// `leaves::offered`): what the system lists; the old system's four from an older core; the
  /// women's day only while it is on.
  List<LeaveType> get offeredLeaves {
    final listed = {for (final t in leaveTypes) t.kind: t};
    final known = listed.isEmpty && !leaveTypesListed;
    return [
      for (final k in LeaveType.order)
        if ((known ? const ['hourly', 'daily', 'sick', 'women'].contains(k) : listed.containsKey(k)) &&
            (k != 'women' || womenDay))
          listed[k] ?? LeaveType(k, ''),
    ];
  }

  /// «ع‌ر» from «علی رضایی»: the account button's letters.
  String get initials {
    final parts = fullName.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return username.isEmpty ? '؟' : username.substring(0, 1).toUpperCase();
    final a = parts.first.substring(0, 1);
    return parts.length > 1 ? '$a‌${parts.last.substring(0, 1)}' : a;
  }
}

class Profile {
  const Profile({
    this.loaded = false,
    this.fullName = '',
    this.personnelNo = '',
    this.workGroup,
    this.part,
    this.jobTitle,
    this.phone,
    this.email,
    this.birthDate,
    this.turns,
    this.birthdaysToday = const [],
    this.upcoming = const [],
    this.occasionsToday = const [],
    this.daysToBirthday,
  });
  factory Profile.fromJson(Json j) => Profile(
    loaded: j['loaded'] == true,
    fullName: (j['full_name'] as String?) ?? '',
    personnelNo: (j['personnel_no'] as String?) ?? '',
    workGroup: _text(j['work_group']),
    part: _text(j['part']),
    jobTitle: _text(j['job_title']),
    phone: _text(j['phone']),
    email: _text(j['email']),
    birthDate: j['birth_date'] == null ? null : JDate.fromJson(j['birth_date'] as Json),
    turns: _oi(j['turns']),
    birthdaysToday: (j['birthdays_today'] as List<dynamic>? ?? const []).cast<String>(),
    upcoming: _list(
      j['upcoming_birthdays'],
      (e) => (name: (e['name'] as String?) ?? '', days: _i(e['days']), jalali: JDate.fromJson(e['jalali'] as Json)),
    ),
    occasionsToday: (j['occasions_today'] as List<dynamic>? ?? const [])
        .cast<String>()
        .where((o) => o.trim().isNotEmpty)
        .toList(),
    daysToBirthday: _oi(j['days_to_birthday']),
  );
  final bool loaded;
  final String fullName, personnelNo;
  final String? workGroup, part, jobTitle, phone, email;
  final JDate? birthDate;

  /// The age the user turns on their next birthday.
  final int? turns;
  final List<String> birthdaysToday;
  final List<({String name, int days, JDate jalali})> upcoming;
  final List<String> occasionsToday;
  final int? daysToBirthday;

  bool get birthdayToday => daysToBirthday == 0;
}

String? _text(Object? v) {
  final s = (v as String?)?.trim();
  return s == null || s.isEmpty ? null : s;
}

/// One request, in the shape the desktop's confirm dialog sends (`dto::RequestDto`): every kind,
/// withdrawals and edits included. Built only by forms and the confirm sheet; sent only from it.
class Request {
  const Request._(
    this.type,
    this.date, {
    this.until,
    this.at,
    this.kind,
    this.start,
    this.end,
    this.note = '',
    this.id,
    this.sick = false,
    this.old,
    this.edited,
  });
  const Request.punch(String date, int at, bool isIn, {String note = ''})
    : this._('manual_punch', date, at: at, kind: isIn ? 'in' : 'out', note: note);
  const Request.hourly(String date, int start, int end, {String note = ''})
    : this._('hourly_leave', date, start: start, end: end, note: note);
  const Request.overtime(String date, int start, int end, {String note = ''})
    : this._('overtime_permit', date, start: start, end: end, note: note);
  const Request.mission(String date, int start, int end, {String note = ''})
    : this._('mission', date, start: start, end: end, note: note);

  /// A whole-day leave of a leave type's kind (`daily`, `sick`, `women`, `unpaid_sick`, `unpaid`),
  /// from `date` to `until` (null = one day).
  factory Request.wholeDay(String kind, String date, {String? until, String note = ''}) => switch (kind) {
    'sick' => Request._('sick_leave', date, until: until, note: note),
    'women' => Request._('women_leave', date, until: until, note: note),
    'unpaid_sick' => Request._('unpaid_leave', date, until: until, note: note, sick: true),
    'unpaid' => Request._('unpaid_leave', date, until: until, note: note),
    _ => Request._('daily_leave', date, until: until, note: note),
  };
  const Request.daily(String date, {String note = ''}) : this._('daily_leave', date, note: note);

  /// A request already in the system (a pending one to edit or withdraw), as the archive has it.
  const Request.existing(
    String type,
    String date, {
    String? id,
    String? until,
    int? at,
    String? kind,
    int? start,
    int? end,
    bool sick = false,
  }) : this._(type, date, id: id, until: until, at: at, kind: kind, start: start, end: end, sick: sick);

  /// Takes back a manual punch still waiting.
  const Request.withdrawPunch(String date, int at, bool isIn)
    : this._('withdraw_punch', date, at: at, kind: isIn ? 'in' : 'out');

  /// Takes back a leave still waiting (the archive's number).
  const Request.withdrawLeave(String id, String date, {String? until})
    : this._('withdraw_leave', date, id: id, until: until);
  const Request.withdrawMission(String date, int start, int end)
    : this._('withdraw_mission', date, start: start, end: end);

  /// The new system's own edit (leaves and missions): `old` names the request (a withdrawal,
  /// without withdrawing it), `edited` is what it should ask for.
  Request.edit(Request old, Request edited) : this._('edit', edited.date, old: old, edited: edited);

  factory Request.fromJson(Json j) => j['type'] == 'edit'
      ? Request.edit(
          Request.fromJson({...(j['old'] as Json), 'type': 'withdraw_${(j['old'] as Json)['type']}'}),
          Request.fromJson(j['new'] as Json),
        )
      : Request._(
          (j['type'] as String?) ?? 'unknown',
          (j['date'] as String?) ?? '',
          until: j['until'] as String?,
          at: _oi(j['at']),
          kind: j['kind'] as String?,
          start: _oi(j['start']),
          end: _oi(j['end']),
          note: (j['note'] as String?) ?? '',
          id: j['id'] as String?,
          sick: j['sick'] == true,
        );

  /// `manual_punch`, `hourly_leave`, `daily_leave`, `sick_leave`, `women_leave`, `unpaid_leave`,
  /// `overtime_permit`, `mission`, `withdraw_punch`, `withdraw_leave`, `withdraw_mission`, `edit`.
  final String type;

  /// The Gregorian ISO date, as the DTOs carry it.
  final String date;
  final String? until, kind, id;
  final int? at, start, end;
  final String note;
  final bool sick;
  final Request? old, edited;

  bool get isIn => kind == 'in';
  bool get isPunch => type == 'manual_punch';
  bool get isWithdrawal => type.startsWith('withdraw_');
  bool get wholeDay => const {'daily_leave', 'sick_leave', 'women_leave', 'unpaid_leave'}.contains(type);
  bool get timed => const {'hourly_leave', 'overtime_permit', 'mission'}.contains(type);

  Request _copy({String? date, int? at, int? start, int? end, String? note}) => Request._(
    type,
    date ?? this.date,
    until: until,
    at: at ?? this.at,
    kind: kind,
    start: start ?? this.start,
    end: end ?? this.end,
    note: note ?? this.note,
    id: id,
    sick: sick,
    old: old,
    edited: edited,
  );
  Request withNote(String n) =>
      type == 'edit' ? Request.edit(old!, edited!.withNote(n)) : (isWithdrawal ? this : _copy(note: n));
  Request withAt(int m) => _copy(at: m);
  Request withSpan(int s, int e) => _copy(start: s, end: e);

  Json toJson() {
    if (type == 'edit') {
      final o = old!.toJson()..remove('note');
      o['type'] = (o['type'] as String).replaceFirst('withdraw_', '');
      o.remove('until');
      return {'type': 'edit', 'old': o, 'new': edited!.toJson()};
    }
    return {
      'type': type,
      'date': date,
      'until': ?until,
      'at': ?at,
      'kind': ?kind,
      'start': ?start,
      'end': ?end,
      'id': ?id,
      if (type == 'unpaid_leave') 'sick': sick,
      if (!isWithdrawal) 'note': note,
    };
  }

  String get title => switch (type) {
    'manual_punch' => kind == 'in' ? 'ورود دستی' : 'خروج دستی',
    'hourly_leave' => 'مرخصی ساعتی',
    'sick_leave' => 'استعلاجی',
    'women_leave' => 'استعلاجی خانم‌ها',
    'unpaid_leave' => sick ? 'استعلاجی بدون حقوق' : 'مرخصی بدون حقوق',
    'overtime_permit' => 'مجوز اضافه‌کار',
    'mission' => 'ماموریت دورکاری',
    'withdraw_punch' => kind == 'in' ? 'پس گرفتن ورود' : 'پس گرفتن خروج',
    'withdraw_leave' => 'پس گرفتن مرخصی',
    'withdraw_mission' => 'پس گرفتن ماموریت',
    'edit' => 'ویرایش ${edited!.title}',
    _ => 'مرخصی روزانه',
  };

  /// What the row's other side says: a time, a span, or «کل روز».
  String get when => switch (type) {
    'manual_punch' || 'withdraw_punch' => clock(at!),
    'hourly_leave' || 'overtime_permit' || 'mission' || 'withdraw_mission' => '${clock(start!)} تا ${clock(end!)}',
    'edit' => edited!.when,
    _ => 'کل روز',
  };
}

/// What a batch would do once in the system (`dto::RequestPreviewDto`): each request's check, each
/// day's result after, each period's balance before → after.
class Preview {
  const Preview({required this.checks, required this.days, required this.periods});
  factory Preview.fromJson(Json j) => Preview(
    checks: (j['checks'] as List<dynamic>? ?? const []).map((e) => e as String).toList(),
    days: {
      for (final d in (j['days'] as List<dynamic>? ?? const []))
        (d as Json)['date'] as String: DayState.fromJson(d['state'] as Json),
    },
    periods: _list(
      j['periods'],
      (p) => (month: JDate.fromJson(p['month'] as Json), before: _i(p['before']), after: _i(p['after'])),
    ),
  );
  final List<String> checks;
  final Map<String, DayState> days;
  final List<({JDate month, int before, int after})> periods;

  static const warn = {'women_day_taken', 'sick_days_used', 'hourly_leave_too_long'};

  /// Why a request can't go, in the desktop's words (`ui/src/send.rs::check_text`); empty = it can.
  static String text(String check) => switch (check) {
    'approved' => 'این ساعت در سامانه تأیید شده است',
    'in_system' => 'سامانه برای این روز تردد یا ماموریت دارد',
    'pending_same' => 'همین درخواست در انتظار تأیید است',
    'pending_other' => 'درخواستی با ساعت دیگر در انتظار است',
    'day_off' => 'روز تعطیل است',
    'women_day_taken' => 'استعلاجی خانم‌های این دوره پیش‌تر گرفته شده؛ سامانه شاید نپذیرد',
    'sick_days_used' => 'استعلاجی امسال از سقفش می‌گذرد؛ سامانه شاید نپذیرد',
    'hourly_leave_too_long' => 'مرخصی ساعتی از سقفش بیشتر است؛ سامانه شاید نپذیرد',
    'future' => 'این روز هنوز نرسیده',
    'later_than_now' => 'این ساعت هنوز نرسیده',
    'not_synced' => 'این روز هنوز از سامانه گرفته نشده',
    'duplicate' => 'این روز دو بار آمده',
    'departure_before_arrival' => 'خروج باید بعد از ورود باشد',
    _ => '',
  };
}

/// One day of «ثبت سریع»: why it gets a proposal, the proposed times and what it keeps.
class QuickDay {
  const QuickDay({
    required this.date,
    required this.jalali,
    required this.why,
    this.arrival,
    this.departure,
    this.keptIn,
    this.keptOut,
  });
  factory QuickDay.fromJson(Json j) => QuickDay(
    date: (j['date'] as String?) ?? '',
    jalali: JDate.fromJson(j['jalali'] as Json),
    why: (j['why'] as String?) ?? 'unknown',
    arrival: _oi(j['arrival']),
    departure: _oi(j['departure']),
    keptIn: _oi(j['kept_in']),
    keptOut: _oi(j['kept_out']),
  );
  final String date, why;
  final JDate jalali;
  final int? arrival, departure, keptIn, keptOut;

  String get whyText => switch (why) {
    'no_punches' => 'بدون تردد',
    'no_exit' => 'خروج ثبت نشده',
    'no_entry' => 'ورود ثبت نشده',
    'remote' => 'دورکاری از یادداشتت',
    _ => 'نیاز به تکمیل',
  };
}

/// The core's «ثبت سریع» for a period (`dto::QuickFillDto`): proposals only, nothing sent.
class QuickFill {
  const QuickFill({
    required this.balanceBefore,
    required this.balanceAfter,
    required this.shortfall,
    required this.requests,
    required this.days,
    required this.skipped,
  });
  factory QuickFill.fromJson(Json j) => QuickFill(
    balanceBefore: _i(j['balance_before']),
    balanceAfter: _i(j['balance_after']),
    shortfall: _i(j['shortfall']),
    requests: _list(j['requests'], Request.fromJson),
    days: _list(j['days'], QuickDay.fromJson),
    skipped: _list(j['skipped'], QuickSkip.fromJson),
  );
  final int balanceBefore, balanceAfter, shortfall;
  final List<Request> requests;
  final List<QuickDay> days;
  final List<QuickSkip> skipped;
}

/// A day «ثبت سریع» leaves alone, and why (`dto::QuickSkipDto`).
class QuickSkip {
  const QuickSkip({required this.jalali, required this.why});
  factory QuickSkip.fromJson(Json j) =>
      QuickSkip(jalali: JDate.fromJson(j['jalali'] as Json), why: (j['why'] as String?) ?? 'unknown');
  final JDate jalali;
  final String why;

  /// The desktop's words (`quick::skip_text`).
  String get whyText => switch (why) {
    'may_arrive' => 'آخرین روز حضوری؛ تردد دستگاه شاید هنوز در راه باشد',
    'mixed' => 'چند ورود و خروج دارد؛ کمبودش را خودت ثبت کن',
    'invalid_leave' => 'مرخصی ساعتی‌اش با ترددها جور نیست؛ اول آن را درست کن',
    'not_synced' => 'هنوز از سامانه گرفته نشده',
    _ => '',
  };
}

/// The built-in notification sounds (the desktop's `sound` crate, `scripts/make-punch-sound.py`
/// and `make-retro-sounds.py`), with the desktop's names and lines. The phone carries copies:
/// Android in `res/raw`, iOS from `assets/sounds` into Library/Sounds.
const sounds = <(String, String, String)>[
  ('punch', 'کارت‌زنی', 'ساعت کارت‌زنی قدیمی؛ صدای همیشگی شناور'),
  ('coin', 'سکه', 'سه نت تند و روشن، مثل جمع کردن سکه در بازی‌های قدیمی'),
  ('alert', 'هشدار!', 'یک ضربه تیز و ناگهانی؛ انگار کسی پیدایت کرد'),
  ('secret', 'کشف راز', 'نت‌هایی که بالا می‌روند؛ انگار دری مخفی باز شد'),
  ('powerup', 'پاورآپ', 'صدایی که بالا می‌رود و می‌لرزد؛ قدرت گرفتی'),
  ('lotus', 'نیلوفر', 'زنگی نرم و آرام، مثل کالیمبا'),
];

/// The sound the phone plays for [s]: `silent`, or a built-in id (a desktop's own file → punch).
String soundOf(Status s) => !s.notifySound ? 'silent' : (sounds.any((e) => e.$1 == s.sound) ? s.sound : 'punch');

/// One imagined day today, through the rules in effect (`dto::SimulationDto`, the core's
/// `simulate_day`; named apart from Flutter's physics `Simulation`): judged as a work day that is
/// over, so it says what Problems would raise and what the balance would take. Nothing is stored
/// or sent.
class SimDay {
  const SimDay({
    required this.state,
    required this.policy,
    this.arrival = 0,
    this.departure = 0,
    this.earliestExit,
    this.balanceBefore = 0,
    this.balanceAfter,
    this.catchUpAfter,
    this.issues = const [],
    this.gaps = const [],
    this.leaveUsed = 0,
    this.leaveOverCap = false,
  });
  factory SimDay.fromJson(Json j) {
    final c = j['catch_up_after'] as Json?;
    return SimDay(
      state: DayState.fromJson(j['state'] as Json),
      policy: Policy.fromJson(j['policy'] as Json?),
      arrival: _i(j['arrival']),
      departure: _i(j['departure']),
      earliestExit: _oi(j['earliest_exit']),
      balanceBefore: _i(j['balance_before']),
      balanceAfter: _oi(j['balance_after']),
      catchUpAfter: c == null
          ? null
          : CatchUp(_i(c['days_left']), _i(c['per_day']), reachable: c['reachable'] as bool? ?? true),
      issues: (j['issues'] as List<dynamic>? ?? const []).cast<String>(),
      gaps: _list(j['gaps'], Span.fromJson),
      leaveUsed: _i(j['leave_used']),
      leaveOverCap: j['leave_over_cap'] == true,
    );
  }
  final DayState state;
  final Policy policy;
  final int arrival, departure, balanceBefore, leaveUsed;
  final int? earliestExit, balanceAfter;
  final CatchUp? catchUpAfter;

  /// What Problems would list for the day (`late_entry`, `long_gap`, `invalid_leave`, …).
  final List<String> issues;

  /// For `long_gap`: the breaks with no leave over them.
  final List<Span> gaps;

  /// An hourly leave longer than `hourly_leave_max`: warned of before sending.
  final bool leaveOverCap;

  /// Counted whole until a leave is filed: an entry after the core start.
  bool get lateAbsent => state.complete && state.counted != null;

  /// What the balance would take for the day: 0 for a whole-day leave.
  int? get taken => state.dailyLeave ? 0 : state.figure?.result;
}
