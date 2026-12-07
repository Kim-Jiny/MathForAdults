import 'math_problem.dart';

/// 이어서 풀 위치
class ContinueInfo {
  final String subject;
  final String chapter;
  final String lesson;
  final double progress; // 0..1

  const ContinueInfo({
    required this.subject,
    required this.chapter,
    required this.lesson,
    required this.progress,
  });

  factory ContinueInfo.fromJson(Map<String, dynamic> j) => ContinueInfo(
    subject: j['subject'] as String,
    chapter: j['chapter'] as String,
    lesson: j['lesson'] as String,
    progress: (j['progress'] as num?)?.toDouble() ?? 0,
  );

  Map<String, dynamic> toJson() => {
    'subject': subject,
    'chapter': chapter,
    'lesson': lesson,
    'progress': progress,
  };
}

/// 최근 풀이 기록 한 줄
class RecentRecord {
  final String problemId;
  final String subject;
  final String lesson;
  final bool correct;
  final String dateLabel;
  final String? dateKey; // yyyy-MM-dd. 없으면 기존 dateLabel을 그대로 쓴다.

  const RecentRecord({
    required this.problemId,
    required this.subject,
    required this.lesson,
    required this.correct,
    required this.dateLabel,
    this.dateKey,
  });

  factory RecentRecord.fromJson(Map<String, dynamic> j) => RecentRecord(
    problemId: j['problemId'] as String,
    subject: j['subject'] as String,
    lesson: j['lesson'] as String,
    correct: j['correct'] as bool? ?? false,
    dateLabel: j['dateLabel'] as String? ?? '',
    dateKey: j['dateKey'] as String?,
  );

  Map<String, dynamic> toJson() => {
    'problemId': problemId,
    'subject': subject,
    'lesson': lesson,
    'correct': correct,
    'dateLabel': dateLabel,
    'dateKey': dateKey,
  };
}

/// 주간시험 응시 결과 한 주치.
class WeeklyTestRecord {
  final String weekKey; // 해당 주 월요일 'yyyy-MM-dd'
  final int correct;
  final int total;
  final String dateKey; // 응시일 'yyyy-MM-dd'

  const WeeklyTestRecord({
    required this.weekKey,
    required this.correct,
    required this.total,
    required this.dateKey,
  });

  factory WeeklyTestRecord.fromJson(Map<String, dynamic> j) => WeeklyTestRecord(
    weekKey: j['weekKey'] as String,
    correct: j['correct'] as int? ?? 0,
    total: j['total'] as int? ?? 0,
    dateKey: j['dateKey'] as String? ?? '',
  );

  Map<String, dynamic> toJson() => {
    'weekKey': weekKey,
    'correct': correct,
    'total': total,
    'dateKey': dateKey,
  };
}

/// 사용자 학습 상태. 로컬에 영속화된다.
class UserStats {
  final int totalSolved;
  final int totalCorrect;
  final int streakDays;
  final int weeklySolved;
  final String? weeklyKey; // ISO week key. 주가 바뀌면 weeklySolved 리셋.
  final Map<String, MathProblem> wrongProblems; // 다시 풀 문제 (객체 보관)
  final Map<String, int> solvedByChapter; // "과목|단원" → 푼 문제 수(고유)
  final ContinueInfo? continueFrom;
  final List<RecentRecord> recent;
  final Set<String> attendance; // 출석한 날짜 'yyyy-MM-dd'
  final Set<String> solvedIds; // 한 번이라도 푼 문제 id (모의수능 '안 푼 문제 우선'용)
  final Set<String> weeklyLessonKeys; // 이번 주 학습한 레슨 "과목|단원|세부단원". 주가 바뀌면 리셋.
  final List<WeeklyTestRecord>
  weeklyTestHistory; // 주간시험 응시 기록 (weekKey당 1건, 최신 12건)
  final int weeklyTestStreak; // 주간시험 연속 응시 주차 수
  /// 오답 목록 변경 시각(ms) — 기기 간 병합 때 "다른 기기에서 이미 맞혀 지운 문제"가
  /// 되살아나지 않게 한다. [wrongAddedAt]: 오답에 담은 시각, [wrongRemovedAt]: 지운 시각.
  final Map<String, int> wrongAddedAt;
  final Map<String, int> wrongRemovedAt;
  final Map<String, MathProblem>
  weeklyTestWrong; // 주간시험에서 틀려 다음 주로 이월된 문제(정답 맞히면 제거, 주가 바뀌어도 유지)
  /// 세부단원별 풀이 횟수/정답 횟수 ("과목|단원|세부단원") — 약한 단원 진단용.
  final Map<String, int> lessonAnswered;
  final Map<String, int> lessonCorrect;

  /// 간격 복습: 오답을 맞혀 지운 문제가 3일 → 7일 뒤 '복습 확인'으로 다시 나온다.
  final Map<String, ReviewSchedule> reviewSchedule;

  const UserStats({
    required this.totalSolved,
    required this.totalCorrect,
    required this.streakDays,
    required this.weeklySolved,
    this.weeklyKey,
    required this.wrongProblems,
    required this.solvedByChapter,
    required this.continueFrom,
    required this.recent,
    this.attendance = const {},
    this.solvedIds = const {},
    this.weeklyLessonKeys = const {},
    this.weeklyTestHistory = const [],
    this.weeklyTestStreak = 0,
    this.weeklyTestWrong = const {},
    this.wrongAddedAt = const {},
    this.wrongRemovedAt = const {},
    this.lessonAnswered = const {},
    this.lessonCorrect = const {},
    this.reviewSchedule = const {},
  });

  /// 첫 실행/초기화 상태 (전부 0).
  factory UserStats.empty() => const UserStats(
    totalSolved: 0,
    totalCorrect: 0,
    streakDays: 0,
    weeklySolved: 0,
    weeklyKey: null,
    wrongProblems: {},
    solvedByChapter: {},
    continueFrom: null,
    recent: [],
    attendance: {},
    solvedIds: {},
    weeklyLessonKeys: {},
    weeklyTestHistory: [],
    weeklyTestStreak: 0,
    weeklyTestWrong: {},
    wrongAddedAt: {},
    wrongRemovedAt: {},
    lessonAnswered: {},
    lessonCorrect: {},
    reviewSchedule: {},
  );

  /// 오늘(또는 오늘 미출석이면 어제)부터 거슬러 센 현재 연속 출석일. 저장된 [streakDays]는
  /// 마지막 출석 시점 값이라 며칠 쉬어도 그대로 남으므로, 화면 표시는 이 값을 쓴다.
  int currentStreak([DateTime? now]) {
    String key(DateTime d) =>
        '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    var cursor = now ?? DateTime.now();
    if (!attendance.contains(key(cursor))) {
      cursor = cursor.subtract(const Duration(days: 1));
    }
    var n = 0;
    while (attendance.contains(key(cursor))) {
      n++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return n;
  }

  /// 약한 세부단원: [minAnswered]회 이상 풀었고 정답률이 [maxAccuracy] 미만인 곳을
  /// 정답률 낮은 순(같으면 많이 푼 순)으로 최대 [limit]개.
  List<WeakLesson> weakLessons({
    int minAnswered = 5,
    double maxAccuracy = 0.7,
    int limit = 5,
  }) {
    final out = <WeakLesson>[];
    lessonAnswered.forEach((key, n) {
      if (n < minAnswered) return;
      final c = lessonCorrect[key] ?? 0;
      final acc = c / n;
      if (acc >= maxAccuracy) return;
      final parts = key.split('|');
      if (parts.length != 3) return;
      out.add(WeakLesson(parts[0], parts[1], parts[2], n, c));
    });
    out.sort((a, b) {
      final d = a.accuracy.compareTo(b.accuracy);
      return d != 0 ? d : b.answered.compareTo(a.answered);
    });
    return out.take(limit).toList();
  }

  /// [now] 시점에 복습 시기가 된 문제들(오래 기다린 순).
  List<ReviewSchedule> dueReviews([DateTime? now]) {
    final ms = (now ?? DateTime.now()).millisecondsSinceEpoch;
    return reviewSchedule.values.where((r) => r.dueMs <= ms).toList()
      ..sort((a, b) => a.dueMs.compareTo(b.dueMs));
  }

  double get accuracy => totalSolved == 0 ? 0 : totalCorrect / totalSolved;

  /// 특정 단원에서 고유하게 푼 문제 수.
  int solvedInChapter(String subject, String chapter) =>
      solvedByChapter['$subject|$chapter'] ?? 0;

  /// 특정 과목에서 고유하게 푼 문제 수(모든 단원 합).
  int solvedInSubject(String subject) {
    var n = 0;
    final prefix = '$subject|';
    solvedByChapter.forEach((k, v) {
      if (k.startsWith(prefix)) n += v;
    });
    return n;
  }

  UserStats copyWith({
    int? totalSolved,
    int? totalCorrect,
    int? streakDays,
    int? weeklySolved,
    String? weeklyKey,
    Map<String, MathProblem>? wrongProblems,
    Map<String, int>? solvedByChapter,
    ContinueInfo? continueFrom,
    List<RecentRecord>? recent,
    Set<String>? attendance,
    Set<String>? solvedIds,
    Set<String>? weeklyLessonKeys,
    List<WeeklyTestRecord>? weeklyTestHistory,
    int? weeklyTestStreak,
    Map<String, MathProblem>? weeklyTestWrong,
    Map<String, int>? wrongAddedAt,
    Map<String, int>? wrongRemovedAt,
    Map<String, int>? lessonAnswered,
    Map<String, int>? lessonCorrect,
    Map<String, ReviewSchedule>? reviewSchedule,
  }) {
    return UserStats(
      totalSolved: totalSolved ?? this.totalSolved,
      totalCorrect: totalCorrect ?? this.totalCorrect,
      streakDays: streakDays ?? this.streakDays,
      weeklySolved: weeklySolved ?? this.weeklySolved,
      weeklyKey: weeklyKey ?? this.weeklyKey,
      wrongProblems: wrongProblems ?? this.wrongProblems,
      solvedByChapter: solvedByChapter ?? this.solvedByChapter,
      continueFrom: continueFrom ?? this.continueFrom,
      recent: recent ?? this.recent,
      attendance: attendance ?? this.attendance,
      solvedIds: solvedIds ?? this.solvedIds,
      weeklyLessonKeys: weeklyLessonKeys ?? this.weeklyLessonKeys,
      weeklyTestHistory: weeklyTestHistory ?? this.weeklyTestHistory,
      weeklyTestStreak: weeklyTestStreak ?? this.weeklyTestStreak,
      weeklyTestWrong: weeklyTestWrong ?? this.weeklyTestWrong,
      wrongAddedAt: wrongAddedAt ?? this.wrongAddedAt,
      wrongRemovedAt: wrongRemovedAt ?? this.wrongRemovedAt,
      lessonAnswered: lessonAnswered ?? this.lessonAnswered,
      lessonCorrect: lessonCorrect ?? this.lessonCorrect,
      reviewSchedule: reviewSchedule ?? this.reviewSchedule,
    );
  }

  static Map<String, int> _maxMerge(Map<String, int> a, Map<String, int> b) {
    final out = <String, int>{...b};
    a.forEach((k, v) {
      if (v > (out[k] ?? 0)) out[k] = v;
    });
    return out;
  }

  static Map<String, int> _intMap(Object? raw) => {
    for (final e in (raw as Map<String, dynamic>? ?? {}).entries)
      e.key: (e.value as num).toInt(),
  };

  /// 삭제 기록은 최신 [max]건만 유지(무한 증가 방지).
  static Map<String, int> trimRemoved(Map<String, int> m, [int max = 500]) {
    if (m.length <= max) return m;
    final entries = m.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return {for (final e in entries.take(max)) e.key: e.value};
  }

  /// 로컬과 클라우드 상태를 합친다(기기 간 동기화).
  /// 누적값은 큰 쪽, 집합/맵은 합집합(진행률은 과목별 최댓값)으로 보수적 병합.
  UserStats mergedWith(UserStats other) {
    // 오답 병합: 문제별로 "담은 시각"과 "지운 시각" 중 더 늦은 쪽이 이긴다.
    // (시각 기록이 없는 예전 데이터는 담은 시각 0 → 삭제 기록이 없으면 유지)
    final removed = <String, int>{...other.wrongRemovedAt};
    wrongRemovedAt.forEach((k, v) {
      if (v > (removed[k] ?? -1)) removed[k] = v;
    });
    final wrong = <String, MathProblem>{};
    for (final id in {...other.wrongProblems.keys, ...wrongProblems.keys}) {
      final problem = wrongProblems[id] ?? other.wrongProblems[id]!;
      var addedAt = 0;
      if (wrongProblems.containsKey(id)) {
        addedAt = wrongAddedAt[id] ?? 0;
      }
      if (other.wrongProblems.containsKey(id)) {
        final t = other.wrongAddedAt[id] ?? 0;
        if (t > addedAt) addedAt = t;
      }
      if (addedAt > (removed[id] ?? -1)) wrong[id] = problem;
    }
    final addedMerged = <String, int>{
      for (final id in wrong.keys)
        id: [
          wrongAddedAt[id] ?? 0,
          other.wrongAddedAt[id] ?? 0,
        ].reduce((a, b) => a > b ? a : b),
    };
    final prog = <String, int>{...other.solvedByChapter};
    solvedByChapter.forEach((k, v) {
      prog[k] = v > (prog[k] ?? 0) ? v : (prog[k] ?? 0);
    });
    final attend = {...attendance, ...other.attendance};
    final solved = {...solvedIds, ...other.solvedIds};
    // 최근 기록: 둘을 합쳐 problemId 중복 제거(현재 것 우선), 20개까지
    final seen = <String>{};
    final mergedRecent = <RecentRecord>[];
    for (final r in [...recent, ...other.recent]) {
      if (seen.add('${r.problemId}|${r.dateKey ?? r.dateLabel}')) {
        mergedRecent.add(r);
      }
      if (mergedRecent.length >= 20) break;
    }
    final mergedWeeklyKey = _latestKey(weeklyKey, other.weeklyKey);
    final mergedWeeklySolved = weeklyKey == other.weeklyKey
        ? (weeklySolved > other.weeklySolved
              ? weeklySolved
              : other.weeklySolved)
        : mergedWeeklyKey == weeklyKey
        ? weeklySolved
        : other.weeklySolved;
    final mergedLessonKeys = weeklyKey == other.weeklyKey
        ? {...weeklyLessonKeys, ...other.weeklyLessonKeys}
        : mergedWeeklyKey == weeklyKey
        ? weeklyLessonKeys
        : other.weeklyLessonKeys;
    final testHistoryByWeek = <String, WeeklyTestRecord>{};
    for (final r in [...weeklyTestHistory, ...other.weeklyTestHistory]) {
      final existing = testHistoryByWeek[r.weekKey];
      if (existing == null || r.dateKey.compareTo(existing.dateKey) >= 0) {
        testHistoryByWeek[r.weekKey] = r;
      }
    }
    final mergedTestHistory = testHistoryByWeek.values.toList()
      ..sort((a, b) => a.weekKey.compareTo(b.weekKey));
    final trimmedTestHistory = mergedTestHistory.length > 12
        ? mergedTestHistory.sublist(mergedTestHistory.length - 12)
        : mergedTestHistory;
    return UserStats(
      totalSolved: totalSolved > other.totalSolved
          ? totalSolved
          : other.totalSolved,
      totalCorrect: totalCorrect > other.totalCorrect
          ? totalCorrect
          : other.totalCorrect,
      streakDays: streakDays > other.streakDays ? streakDays : other.streakDays,
      weeklyKey: mergedWeeklyKey,
      weeklySolved: mergedWeeklySolved,
      wrongProblems: wrong,
      solvedByChapter: prog,
      continueFrom: continueFrom ?? other.continueFrom,
      recent: mergedRecent,
      attendance: attend,
      solvedIds: solved,
      weeklyLessonKeys: mergedLessonKeys,
      weeklyTestHistory: trimmedTestHistory,
      weeklyTestStreak: weeklyTestStreak > other.weeklyTestStreak
          ? weeklyTestStreak
          : other.weeklyTestStreak,
      weeklyTestWrong: {...other.weeklyTestWrong, ...weeklyTestWrong},
      wrongAddedAt: addedMerged,
      wrongRemovedAt: trimRemoved(removed),
      lessonAnswered: _maxMerge(lessonAnswered, other.lessonAnswered),
      lessonCorrect: _maxMerge(lessonCorrect, other.lessonCorrect),
      // 이미 오답으로 되돌아간 문제는 복습 예약에서 제외한다.
      reviewSchedule: {
        for (final id in {...reviewSchedule.keys, ...other.reviewSchedule.keys})
          if (!wrong.containsKey(id))
            id: ReviewSchedule.later(
              reviewSchedule[id],
              other.reviewSchedule[id],
            ),
      },
    );
  }

  static String? _latestKey(String? a, String? b) {
    if (a == null) return b;
    if (b == null) return a;
    return a.compareTo(b) >= 0 ? a : b;
  }

  factory UserStats.fromJson(Map<String, dynamic> j) {
    final wrong = <String, MathProblem>{};
    (j['wrongProblems'] as Map<String, dynamic>? ?? {}).forEach((k, v) {
      wrong[k] = MathProblem.fromJson(v as Map<String, dynamic>);
    });
    final prog = <String, int>{};
    (j['solvedByChapter'] as Map<String, dynamic>? ?? {}).forEach((k, v) {
      prog[k] = (v as num).toInt();
    });
    return UserStats(
      lessonAnswered: _intMap(j['lessonAnswered']),
      lessonCorrect: _intMap(j['lessonCorrect']),
      reviewSchedule: {
        for (final e
            in (j['reviewSchedule'] as Map<String, dynamic>? ?? {}).entries)
          e.key: ReviewSchedule.fromJson(e.value as Map<String, dynamic>),
      },
      totalSolved: j['totalSolved'] as int? ?? 0,
      totalCorrect: j['totalCorrect'] as int? ?? 0,
      streakDays: j['streakDays'] as int? ?? 0,
      weeklySolved: j['weeklySolved'] as int? ?? 0,
      weeklyKey: j['weeklyKey'] as String?,
      wrongProblems: wrong,
      solvedByChapter: prog,
      continueFrom: j['continueFrom'] == null
          ? null
          : ContinueInfo.fromJson(j['continueFrom'] as Map<String, dynamic>),
      recent: (j['recent'] as List<dynamic>? ?? [])
          .map((e) => RecentRecord.fromJson(e as Map<String, dynamic>))
          .toList(),
      attendance: (j['attendance'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toSet(),
      solvedIds: (j['solvedIds'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toSet(),
      weeklyLessonKeys: (j['weeklyLessonKeys'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toSet(),
      weeklyTestHistory: (j['weeklyTestHistory'] as List<dynamic>? ?? [])
          .map((e) => WeeklyTestRecord.fromJson(e as Map<String, dynamic>))
          .toList(),
      weeklyTestStreak: j['weeklyTestStreak'] as int? ?? 0,
      wrongAddedAt: {
        for (final e
            in (j['wrongAddedAt'] as Map<String, dynamic>? ?? {}).entries)
          e.key: (e.value as num).toInt(),
      },
      wrongRemovedAt: {
        for (final e
            in (j['wrongRemovedAt'] as Map<String, dynamic>? ?? {}).entries)
          e.key: (e.value as num).toInt(),
      },
      weeklyTestWrong: {
        for (final e
            in (j['weeklyTestWrong'] as Map<String, dynamic>? ?? {}).entries)
          e.key: MathProblem.fromJson(e.value as Map<String, dynamic>),
      },
    );
  }

  Map<String, dynamic> toJson() => {
    'totalSolved': totalSolved,
    'totalCorrect': totalCorrect,
    'streakDays': streakDays,
    'weeklySolved': weeklySolved,
    'weeklyKey': weeklyKey,
    'wrongProblems': {
      for (final e in wrongProblems.entries) e.key: e.value.toJson(),
    },
    'solvedByChapter': solvedByChapter,
    'continueFrom': continueFrom?.toJson(),
    'recent': recent.map((r) => r.toJson()).toList(),
    'attendance': attendance.toList(),
    'solvedIds': solvedIds.toList(),
    'weeklyLessonKeys': weeklyLessonKeys.toList(),
    'weeklyTestHistory': weeklyTestHistory.map((r) => r.toJson()).toList(),
    'weeklyTestStreak': weeklyTestStreak,
    'weeklyTestWrong': {
      for (final e in weeklyTestWrong.entries) e.key: e.value.toJson(),
    },
    'wrongAddedAt': wrongAddedAt,
    'wrongRemovedAt': wrongRemovedAt,
    'lessonAnswered': lessonAnswered,
    'lessonCorrect': lessonCorrect,
    'reviewSchedule': {
      for (final e in reviewSchedule.entries) e.key: e.value.toJson(),
    },
  };
}

/// 정답률이 낮은 세부단원 한 곳.
class WeakLesson {
  final String subject;
  final String chapter;
  final String lesson;
  final int answered;
  final int correct;

  const WeakLesson(
    this.subject,
    this.chapter,
    this.lesson,
    this.answered,
    this.correct,
  );

  double get accuracy => answered == 0 ? 0 : correct / answered;
}

/// 간격 복습 예약 한 건. [stage] 0: 3일 뒤 확인 예정, 1: 7일 뒤 확인 예정.
class ReviewSchedule {
  final MathProblem problem;
  final int stage;
  final int dueMs;

  const ReviewSchedule(this.problem, this.stage, this.dueMs);

  factory ReviewSchedule.fromJson(Map<String, dynamic> j) => ReviewSchedule(
    MathProblem.fromJson(j['problem'] as Map<String, dynamic>),
    (j['stage'] as num?)?.toInt() ?? 0,
    (j['dueMs'] as num?)?.toInt() ?? 0,
  );

  Map<String, dynamic> toJson() => {
    'problem': problem.toJson(),
    'stage': stage,
    'dueMs': dueMs,
  };

  /// 병합: 더 진행된(stage 큰) 쪽, 같으면 나중 일정 쪽.
  static ReviewSchedule later(ReviewSchedule? a, ReviewSchedule? b) {
    if (a == null) return b!;
    if (b == null) return a;
    if (a.stage != b.stage) return a.stage > b.stage ? a : b;
    return a.dueMs >= b.dueMs ? a : b;
  }
}
