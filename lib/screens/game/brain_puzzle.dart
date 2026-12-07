import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 쉬어가는 두뇌 퍼즐 한 문제.
class BrainPuzzle {
  final String question;
  final List<String> choices;
  final int answerIndex;
  final String hint;
  final String explanation;

  const BrainPuzzle({
    required this.question,
    required this.choices,
    required this.answerIndex,
    required this.hint,
    required this.explanation,
  });

  factory BrainPuzzle.fromJson(Map<String, dynamic> j) => BrainPuzzle(
    question: j['question'] as String,
    choices: [for (final c in j['choices'] as List) c as String],
    answerIndex: j['answerIndex'] as int,
    hint: j['hint'] as String,
    explanation: j['explanation'] as String,
  );
}

/// 테마 묶음(챕터).
class BrainChapter {
  final String name;
  final String emoji;
  final List<BrainPuzzle> puzzles;
  const BrainChapter(this.name, this.emoji, this.puzzles);
}

class BrainSet {
  final List<BrainChapter> chapters;
  const BrainSet(this.chapters);

  int get total => chapters.fold(0, (n, c) => n + c.puzzles.length);

  /// 전체 단계 번호(0부터)가 속한 챕터.
  BrainChapter chapterAt(int index) {
    var i = index;
    for (final c in chapters) {
      if (i < c.puzzles.length) return c;
      i -= c.puzzles.length;
    }
    throw RangeError.index(index, this, 'index', null, total);
  }

  /// 전체 단계 번호(0부터) → 퍼즐. 챕터 순서대로 이어 붙인 번호다.
  BrainPuzzle at(int index) {
    var i = index;
    for (final c in chapters) {
      if (i < c.puzzles.length) return c.puzzles[i];
      i -= c.puzzles.length;
    }
    throw RangeError.index(index, this, 'index', null, total);
  }
}

BrainSet parseBrainSet(String raw) {
  final j = jsonDecode(raw) as Map<String, dynamic>;
  return BrainSet([
    for (final c in j['chapters'] as List)
      BrainChapter(c['name'] as String, c['emoji'] as String, [
        for (final p in c['puzzles'] as List)
          BrainPuzzle.fromJson(p as Map<String, dynamic>),
      ]),
  ]);
}

final brainSetProvider = FutureProvider<BrainSet>((ref) async {
  return parseBrainSet(
    await rootBundle.loadString('assets/puzzles/brain.json'),
  );
});

/// 별 개수: 한 번에 맞히면 3개, 틀리거나 힌트를 볼 때마다 1개씩 줄고 최소 1개.
int brainStars({required int wrongs, required bool hintUsed}) =>
    (3 - wrongs - (hintUsed ? 1 : 0)).clamp(1, 3);

/// 단계별 최고 별 개수를 기기에 저장한다.
class BrainStore {
  static const _key = 'brain_stars_v1'; // "단계:별" 목록
  final SharedPreferences _prefs;
  const BrainStore(this._prefs);

  Map<int, int> stars() {
    final out = <int, int>{};
    for (final e in _prefs.getStringList(_key) ?? const <String>[]) {
      final p = e.split(':');
      final k = p.length == 2 ? int.tryParse(p[0]) : null;
      final v = p.length == 2 ? int.tryParse(p[1]) : null;
      if (k != null && v != null) out[k] = v;
    }
    return out;
  }

  Future<void> record(int level, int earned) {
    final all = stars();
    if ((all[level] ?? 0) >= earned) return Future.value();
    all[level] = earned;
    return _prefs.setStringList(_key, [
      for (final e in all.entries) '${e.key}:${e.value}',
    ]);
  }

  /// 앞에서부터 이어서 깬 단계 바로 다음 한 단계까지 열린다.
  static int unlockedCount(Map<int, int> stars, int total) {
    var prefix = 0;
    while (prefix < total && stars.containsKey(prefix)) {
      prefix++;
    }
    return (prefix + 1).clamp(1, total);
  }
}
