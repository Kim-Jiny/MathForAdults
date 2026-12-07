import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:math_for_adults/screens/game/brain_puzzle.dart';

void main() {
  group('두뇌 퍼즐 데이터', () {
    final set = parseBrainSet(
      File('assets/puzzles/brain.json').readAsStringSync(),
    );

    test('모든 퍼즐: 보기 4개 · 중복 없음 · 정답 범위 · 힌트/해설 존재', () {
      expect(set.chapters, isNotEmpty);
      for (final c in set.chapters) {
        for (final p in c.puzzles) {
          expect(p.choices.length, 4, reason: p.question);
          expect(p.choices.toSet().length, 4, reason: p.question);
          expect(p.answerIndex, inInclusiveRange(0, 3), reason: p.question);
          expect(p.hint.trim(), isNotEmpty);
          expect(p.explanation.trim(), isNotEmpty);
        }
      }
    });

    test('질문 중복 없음 · at()이 챕터를 이어 붙인 순서로 돌려준다', () {
      final qs = [
        for (final c in set.chapters)
          for (final p in c.puzzles) p.question,
      ];
      expect(qs.toSet().length, qs.length);
      expect(set.total, qs.length);
      for (var i = 0; i < set.total; i++) {
        expect(set.at(i).question, qs[i]);
      }
    });
  });

  test('brainStars: 한 번에 3개, 틀림·힌트마다 −1, 최소 1개', () {
    expect(brainStars(wrongs: 0, hintUsed: false), 3);
    expect(brainStars(wrongs: 1, hintUsed: false), 2);
    expect(brainStars(wrongs: 0, hintUsed: true), 2);
    expect(brainStars(wrongs: 1, hintUsed: true), 1);
    expect(brainStars(wrongs: 5, hintUsed: true), 1);
  });

  test('BrainStore: 최고 별만 저장, 잠금은 앞에서부터 이어서 깬 다음 한 단계까지', () async {
    SharedPreferences.setMockInitialValues({});
    final store = BrainStore(await SharedPreferences.getInstance());
    expect(BrainStore.unlockedCount(store.stars(), 50), 1);
    await store.record(0, 2);
    await store.record(0, 1); // 더 낮은 점수로는 덮어쓰지 않음
    await store.record(1, 3);
    expect(store.stars(), {0: 2, 1: 3});
    expect(BrainStore.unlockedCount(store.stars(), 50), 3);
    await store.record(5, 3); // 건너뛴 단계는 잠금 계산에 영향 없음
    expect(BrainStore.unlockedCount(store.stars(), 50), 3);
    expect(
      BrainStore.unlockedCount({for (var i = 0; i < 50; i++) i: 1}, 50),
      50,
    );
  });
}
