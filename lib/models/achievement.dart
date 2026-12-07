import 'user_stats.dart';

/// 업적 배지. 별도 저장 없이 [UserStats]에서 매번 계산한다(기기 간 동기화도 자동).
class Achievement {
  final String id;
  final String emoji;
  final String title;
  final String description;
  final int current;
  final int goal;

  const Achievement({
    required this.id,
    required this.emoji,
    required this.title,
    required this.description,
    required this.current,
    required this.goal,
  });

  bool get unlocked => current >= goal;
  double get progress => goal == 0 ? 1 : (current / goal).clamp(0.0, 1.0);
}

List<Achievement> achievementsFor(UserStats s, [DateTime? now]) {
  final streak = s.currentStreak(now);
  final bestStreak = streak > s.streakDays ? streak : s.streakDays;
  final subjects = <String>{
    for (final k in s.solvedByChapter.keys) k.split('|').first,
  };

  Achievement a(
    String id,
    String emoji,
    String title,
    String description,
    int current,
    int goal,
  ) => Achievement(
    id: id,
    emoji: emoji,
    title: title,
    description: description,
    current: current,
    goal: goal,
  );

  return [
    a('solve_1', '🌱', '첫걸음', '첫 문제 풀기', s.totalSolved, 1),
    a('solve_50', '📘', '꾸준한 학습자', '50문제 풀기', s.totalSolved, 50),
    a('solve_200', '📚', '문제 수집가', '200문제 풀기', s.totalSolved, 200),
    a('solve_1000', '🏆', '수학 마스터', '1,000문제 풀기', s.totalSolved, 1000),
    a('streak_3', '🔥', '불붙은 3일', '3일 연속 출석', bestStreak, 3),
    a('streak_7', '⚡', '일주일 개근', '7일 연속 출석', bestStreak, 7),
    a('streak_30', '🌟', '한 달의 습관', '30일 연속 출석', bestStreak, 30),
    a(
      'accuracy_80',
      '🎯',
      '명사수',
      '50문제 이상 풀고 정답률 80% 달성',
      s.totalSolved >= 50 && s.accuracy >= 0.8 ? 1 : 0,
      1,
    ),
    a('explorer', '🧭', '탐험가', '3개 과목 이상 도전', subjects.length, 3),
    a(
      'comeback',
      '💪',
      '오답 정복',
      '다시 풀 문제를 모두 비우기 (10문제 이상 푼 뒤)',
      s.totalSolved >= 10 && s.wrongProblems.isEmpty ? 1 : 0,
      1,
    ),
    a('weekly_test', '📝', '주간시험 단골', '주간시험 3주 연속 응시', s.weeklyTestStreak, 3),
  ];
}
