import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/user_stats.dart';
import '../screens/quiz/quiz_launcher.dart';
import '../state/app_state.dart';
import 'app_card.dart';
import 'cute.dart';

/// 간격 복습 시기가 된 '복습 확인' 문제 카드. 없으면 아무것도 그리지 않는다.
class DueReviewCard extends ConsumerWidget {
  const DueReviewCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final due = ref.watch(dueReviewsProvider);
    if (due.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: AppCard(
        color: theme.colorScheme.secondary.withValues(alpha: 0.10),
        child: Row(
          children: [
            const EmojiBadge('⏰', color: Color(0xFFFFB74D), size: 44),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '복습 확인 ${due.length}문제',
                    style: theme.textTheme.titleSmall,
                  ),
                  Text(
                    '예전에 고친 문제, 아직 기억나는지 확인해요',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            FilledButton(
              // 테마의 버튼 최소 너비가 무한(Size.fromHeight)이라 Row 안에서는 풀어줘야 한다.
              style: FilledButton.styleFrom(minimumSize: const Size(0, 42)),
              onPressed: () => QuizLauncher.startWith(
                context,
                due.take(5).map((r) => r.problem).toList(),
                title: '복습 확인',
              ),
              child: const Text('시작'),
            ),
          ],
        ),
      ),
    );
  }
}

/// 정답률이 가장 낮은 세부단원 하나를 홈에서 바로 연습하도록 제안하는 카드.
class WeakLessonCard extends ConsumerWidget {
  const WeakLessonCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final weak = ref.watch(
      statsProvider.select((s) => s.weakLessons(limit: 1)),
    );
    if (weak.isEmpty) return const SizedBox.shrink();
    final w = weak.first;
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: AppCard(
        child: Row(
          children: [
            const EmojiBadge('🎯', color: Color(0xFFEF6F6C), size: 44),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${w.lesson}, 조금 약해요',
                    style: theme.textTheme.titleSmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    '정답률 ${(w.accuracy * 100).round()}% · 한 번 더 연습해 볼까요?',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            FilledButton.tonal(
              style: FilledButton.styleFrom(minimumSize: const Size(0, 42)),
              onPressed: () => QuizLauncher.startLesson(
                context,
                ref,
                subject: w.subject,
                chapter: w.chapter,
                lesson: w.lesson,
              ),
              child: const Text('연습'),
            ),
          ],
        ),
      ),
    );
  }
}

/// 약한 단원 판단을 한 곳에서 쓰기 위한 별칭.
typedef WeakLessonInfo = WeakLesson;
