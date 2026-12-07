import 'package:flutter_test/flutter_test.dart';
import 'package:math_for_adults/models/achievement.dart';
import 'package:math_for_adults/models/user_stats.dart';

void main() {
  test('weakLessons: 최소 풀이 수·정답률 기준과 정렬', () {
    final s = UserStats.empty().copyWith(
      lessonAnswered: {'a|b|c': 10, 'a|b|d': 10, 'a|b|e': 3, 'a|b|f': 10},
      lessonCorrect: {'a|b|c': 3, 'a|b|d': 9, 'a|b|e': 0, 'a|b|f': 5},
    );
    final w = s.weakLessons();
    expect(w.map((x) => x.lesson), ['c', 'f']);
  });

  test('통계 JSON 왕복과 병합은 단원별 집계를 보존', () {
    final a = UserStats.empty().copyWith(
      lessonAnswered: {'x|y|z': 4},
      lessonCorrect: {'x|y|z': 1},
    );
    final b = UserStats.empty().copyWith(
      lessonAnswered: {'x|y|z': 6},
      lessonCorrect: {'x|y|z': 2},
    );
    final back = UserStats.fromJson(a.toJson());
    expect(back.lessonAnswered['x|y|z'], 4);
    final m = a.mergedWith(b);
    expect(m.lessonAnswered['x|y|z'], 6);
    expect(m.lessonCorrect['x|y|z'], 2);
  });

  test('배지: 첫 문제를 풀면 첫걸음 해금', () {
    final none = achievementsFor(UserStats.empty());
    expect(none.where((x) => x.unlocked), isEmpty);
    final one = achievementsFor(UserStats.empty().copyWith(totalSolved: 1));
    expect(one.firstWhere((x) => x.id == 'solve_1').unlocked, isTrue);
  });
}
