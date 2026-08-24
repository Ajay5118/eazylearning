enum StreakChangeKind { gain, loss, same }

/// Diff between the streak count last stored locally and what a fresh fetch
/// just returned — purely client-side (no backend support needed), since
/// the API already tells us the current count on every check; a drop is
/// just "the new number is lower than what we had".
class StreakChange {
  const StreakChange({required this.previous, required this.current});

  final int previous;
  final int current;

  int get delta => current - previous;

  StreakChangeKind get kind {
    if (current > previous) return StreakChangeKind.gain;
    if (current < previous) return StreakChangeKind.loss;
    return StreakChangeKind.same;
  }
}

/// One entry in the milestone ladder (e.g. 3/7/14/30-day streaks).
class StreakMilestone {
  const StreakMilestone({
    required this.days,
    required this.bonusPoints,
    required this.reached,
  });

  final int days;
  final int bonusPoints;
  final bool reached;

  factory StreakMilestone.fromJson(Map<String, dynamic> json) {
    return StreakMilestone(
      days: (json['days'] as num?)?.toInt() ?? 0,
      bonusPoints: (json['bonus_points'] as num?)?.toInt() ?? 0,
      reached: json['reached'] == true,
    );
  }

  Map<String, dynamic> toJson() => {
        'days': days,
        'bonus_points': bonusPoints,
        'reached': reached,
      };
}

/// One day in the current week's activity calendar.
class StreakDay {
  const StreakDay({required this.date, required this.day, required this.active});

  final String date;
  final String day;
  final bool active;

  factory StreakDay.fromJson(Map<String, dynamic> json) {
    return StreakDay(
      date: (json['date'] as String?) ?? '',
      day: (json['day'] as String?) ?? '',
      active: json['active'] == true,
    );
  }

  Map<String, dynamic> toJson() => {'date': date, 'day': day, 'active': active};
}

/// The `streak` object embedded in `POST /api/progress/`'s response when a
/// step completes — reflects exactly what changed from finishing that step
/// (as opposed to [StreakSummary], the full standalone snapshot).
class StreakUpdate {
  const StreakUpdate({
    required this.currentStreak,
    required this.longestStreak,
    required this.totalActiveDays,
    required this.bonusPointsAwarded,
    this.milestoneReached,
  });

  final int currentStreak;
  final int longestStreak;
  final int totalActiveDays;
  final int bonusPointsAwarded;

  /// Days-count of the milestone just reached (e.g. 3, 7, 14, 30), or null
  /// if this update didn't cross one.
  final int? milestoneReached;

  factory StreakUpdate.fromJson(Map<String, dynamic> json) {
    return StreakUpdate(
      currentStreak: (json['current_streak'] as num?)?.toInt() ?? 0,
      longestStreak: (json['longest_streak'] as num?)?.toInt() ?? 0,
      totalActiveDays: (json['total_active_days'] as num?)?.toInt() ?? 0,
      bonusPointsAwarded: (json['bonus_points_awarded'] as num?)?.toInt() ?? 0,
      milestoneReached: (json['milestone_reached'] as num?)?.toInt(),
    );
  }
}

/// Full snapshot from `GET /api/streak/me/`.
class StreakSummary {
  const StreakSummary({
    required this.currentStreak,
    required this.longestStreak,
    required this.totalActiveDays,
    required this.streakBonusPoints,
    this.nextMilestone,
    this.nextMilestoneBonus,
    this.daysUntilNextMilestone,
    this.milestones = const [],
    this.daysActiveThisWeek = 0,
    this.thisWeek = const [],
  });

  final int currentStreak;
  final int longestStreak;
  final int totalActiveDays;
  final int streakBonusPoints;
  final int? nextMilestone;
  final int? nextMilestoneBonus;
  final int? daysUntilNextMilestone;
  final List<StreakMilestone> milestones;
  final int daysActiveThisWeek;
  final List<StreakDay> thisWeek;

  factory StreakSummary.fromJson(Map<String, dynamic> json) {
    return StreakSummary(
      currentStreak: (json['current_streak'] as num?)?.toInt() ?? 0,
      longestStreak: (json['longest_streak'] as num?)?.toInt() ?? 0,
      totalActiveDays: (json['total_active_days'] as num?)?.toInt() ?? 0,
      streakBonusPoints: (json['streak_bonus_points'] as num?)?.toInt() ?? 0,
      nextMilestone: (json['next_milestone'] as num?)?.toInt(),
      nextMilestoneBonus: (json['next_milestone_bonus'] as num?)?.toInt(),
      daysUntilNextMilestone:
          (json['days_until_next_milestone'] as num?)?.toInt(),
      milestones: ((json['milestones'] as List?) ?? const [])
          .whereType<Map>()
          .map((e) => StreakMilestone.fromJson(e.cast<String, dynamic>()))
          .toList(),
      daysActiveThisWeek: (json['days_active_this_week'] as num?)?.toInt() ?? 0,
      thisWeek: ((json['this_week'] as List?) ?? const [])
          .whereType<Map>()
          .map((e) => StreakDay.fromJson(e.cast<String, dynamic>()))
          .toList(),
    );
  }

  Map<String, dynamic> toJson() => {
        'current_streak': currentStreak,
        'longest_streak': longestStreak,
        'total_active_days': totalActiveDays,
        'streak_bonus_points': streakBonusPoints,
        'next_milestone': nextMilestone,
        'next_milestone_bonus': nextMilestoneBonus,
        'days_until_next_milestone': daysUntilNextMilestone,
        'milestones': milestones.map((m) => m.toJson()).toList(),
        'days_active_this_week': daysActiveThisWeek,
        'this_week': thisWeek.map((d) => d.toJson()).toList(),
      };
}
