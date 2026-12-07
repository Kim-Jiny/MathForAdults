import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/achievement.dart';
import '../state/app_state.dart';
import 'mascot.dart';
import 'math_symbols.dart';

const _kSeenBadgesKey = 'seen_badges_v1';

/// 새 배지가 해금되면 축하 팝업을 띄운다. 첫 실행(기록 없음)에는 이미 달성한 배지를
/// 조용히 '본 것'으로 처리해 업데이트 직후 한꺼번에 뜨지 않게 한다.
class AchievementCelebrator extends ConsumerStatefulWidget {
  final Widget child;
  const AchievementCelebrator({super.key, required this.child});

  @override
  ConsumerState<AchievementCelebrator> createState() =>
      _AchievementCelebratorState();
}

class _AchievementCelebratorState extends ConsumerState<AchievementCelebrator> {
  @override
  void initState() {
    super.initState();
    final prefs = ref.read(sharedPreferencesProvider);
    if (prefs.getStringList(_kSeenBadgesKey) == null) {
      prefs.setStringList(_kSeenBadgesKey, _unlockedIds());
    }
  }

  List<String> _unlockedIds() => [
    for (final a in achievementsFor(ref.read(statsProvider)))
      if (a.unlocked) a.id,
  ];

  void _check() {
    final prefs = ref.read(sharedPreferencesProvider);
    final seen = (prefs.getStringList(_kSeenBadgesKey) ?? const []).toSet();
    final fresh = [
      for (final a in achievementsFor(ref.read(statsProvider)))
        if (a.unlocked && !seen.contains(a.id)) a,
    ];
    if (fresh.isEmpty) return;
    prefs.setStringList(_kSeenBadgesKey, [...seen, ...fresh.map((a) => a.id)]);
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SymbolConfetti(
              child: Mascot(size: 90, mood: MascotMood.happy, bounce: true),
            ),
            const SizedBox(height: 12),
            Text('새 배지를 얻었어요!', style: Theme.of(ctx).textTheme.titleMedium),
            const SizedBox(height: 12),
            for (final a in fresh)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Text(
                  '${a.emoji} ${a.title}\n${a.description}',
                  textAlign: TextAlign.center,
                ),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('좋아요'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(statsProvider, (prev, next) {
      if (prev?.totalSolved == next.totalSolved &&
          prev?.streakDays == next.streakDays &&
          prev?.weeklyTestStreak == next.weeklyTestStreak) {
        return;
      }
      // 풀이 화면이 닫힌 뒤 보이도록 한 프레임 미룬다.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _check();
      });
    });
    return widget.child;
  }
}
