import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../services/ads/ad_service.dart';
import '../../state/app_state.dart';
import '../../state/iap_state.dart';
import '../../theme/app_colors.dart';
import '../../widgets/ads/banner_ad_slot.dart';
import '../../widgets/app_card.dart';
import '../../widgets/mascot.dart';
import 'brain_puzzle.dart';

// ───────────────────────── 단계 선택 ─────────────────────────

/// 쉬어가는 두뇌 퍼즐 — 단계 선택 화면.
class BrainMenuScreen extends ConsumerStatefulWidget {
  const BrainMenuScreen({super.key});

  @override
  ConsumerState<BrainMenuScreen> createState() => _BrainMenuState();
}

class _BrainMenuState extends ConsumerState<BrainMenuScreen> {
  Future<void> _open(int i) async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => BrainPlayScreen(level: i)));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final set = ref.watch(brainSetProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('🧩 쉬어가는 두뇌 퍼즐')),
      body: set.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => const Center(child: Text('퍼즐을 불러오지 못했어요')),
        data: _buildList,
      ),
    );
  }

  Widget _buildList(BrainSet set) {
    final theme = Theme.of(context);
    final stars = BrainStore(ref.read(sharedPreferencesProvider)).stars();
    final unlocked = BrainStore.unlockedCount(stars, set.total);
    final got = stars.values.fold(0, (a, b) => a + b);

    final children = <Widget>[
      Row(
        children: [
          const Mascot(size: 84, bounce: true),
          const SizedBox(width: 12),
          Expanded(
            child: _Bubble(
              '머리 식힐 겸 한 문제씩! 정답은 하나뿐이에요 🤔\n'
              '⭐ 모은 별 $got / ${set.total * 3}',
              style: theme.textTheme.bodyMedium,
            ),
          ),
        ],
      ),
      const BannerAdSlot(
        placement: BannerPlacement.sokoban,
        margin: EdgeInsets.only(top: 14),
      ),
    ];

    var start = 0;
    for (final c in set.chapters) {
      final from = start;
      final end = from + c.puzzles.length;
      children
        ..add(const SizedBox(height: 22))
        ..add(
          Padding(
            padding: const EdgeInsets.only(bottom: 10, left: 2),
            child: Text(
              '${c.emoji} ${c.name}  ·  ${from + 1}~$end단계',
              style: theme.textTheme.titleMedium,
            ),
          ),
        )
        ..add(
          LayoutBuilder(
            builder: (_, box) {
              final w = (box.maxWidth - 10 * 4) / 5;
              return Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (var i = from; i < end; i++)
                    SizedBox(
                      width: w,
                      height: w * 1.08,
                      child: _LevelTile(
                        number: i + 1,
                        stars: stars[i] ?? 0,
                        locked: i >= unlocked,
                        onTap: () => _open(i),
                      ),
                    ),
                ],
              );
            },
          ),
        );
      start = end;
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
      children: children,
    );
  }
}

class _Bubble extends StatelessWidget {
  final String text;
  final TextStyle? style;
  const _Bubble(this.text, {this.style});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: scheme.outlineVariant, width: 2),
      ),
      child: Text(text, style: style),
    );
  }
}

class _LevelTile extends StatelessWidget {
  final int number;
  final int stars;
  final bool locked;
  final VoidCallback onTap;
  const _LevelTile({
    required this.number,
    required this.stars,
    required this.locked,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final done = stars > 0;
    final base = done ? AppColors.correct : AppColors.primary;
    return Opacity(
      opacity: locked ? 0.45 : 1,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(color: scheme.outlineVariant, offset: const Offset(0, 3)),
          ],
        ),
        child: Material(
          color: base.withValues(alpha: 0.12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: base.withValues(alpha: 0.45), width: 2),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: locked ? null : onTap,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                locked
                    ? const Text('🔒', style: TextStyle(fontSize: 18))
                    : Text('$number', style: theme.textTheme.titleMedium),
                const SizedBox(height: 2),
                Text(
                  locked ? '' : '⭐' * stars + '·' * (3 - stars),
                  style: const TextStyle(fontSize: 9, height: 1),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ───────────────────────── 풀이 화면 ─────────────────────────

class BrainPlayScreen extends ConsumerStatefulWidget {
  final int level; // 0부터
  const BrainPlayScreen({super.key, required this.level});

  @override
  ConsumerState<BrainPlayScreen> createState() => _BrainPlayState();
}

class _BrainPlayState extends ConsumerState<BrainPlayScreen> {
  final Set<int> _tried = {}; // 이미 눌러 틀린 보기
  bool _hintShown = false;
  bool _solved = false;
  int _earned = 0;

  void _pick(BrainPuzzle p, int i) {
    if (_solved || _tried.contains(i)) return;
    if (i == p.answerIndex) {
      HapticFeedback.mediumImpact();
      final stars = brainStars(wrongs: _tried.length, hintUsed: _hintShown);
      BrainStore(
        ref.read(sharedPreferencesProvider),
      ).record(widget.level, stars);
      setState(() {
        _solved = true;
        _earned = stars;
      });
    } else {
      HapticFeedback.selectionClick();
      setState(() => _tried.add(i));
    }
  }

  void _next(BrainSet set) {
    if (!ref.read(adsRemovedProvider)) {
      AdService.instance.maybeShowInterstitial(
        isMockExam: false,
        placement: 'next',
      );
    }
    final nav = Navigator.of(context);
    if (widget.level + 1 >= set.total) {
      nav.pop();
    } else {
      nav.pushReplacement(
        MaterialPageRoute(
          builder: (_) => BrainPlayScreen(level: widget.level + 1),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(brainSetProvider);
    return Scaffold(
      appBar: AppBar(title: Text('${widget.level + 1}단계')),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => const Center(child: Text('퍼즐을 불러오지 못했어요')),
        data: (set) => _body(set, set.at(widget.level)),
      ),
    );
  }

  Widget _body(BrainSet set, BrainPuzzle p) {
    final theme = Theme.of(context);
    final mood = _solved
        ? MascotMood.cheer
        : _tried.isNotEmpty
        ? MascotMood.think
        : MascotMood.happy;
    final isLast = widget.level + 1 >= set.total;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Mascot(size: 64, mood: mood, bounce: _solved),
            const SizedBox(width: 12),
            Expanded(
              child: AppCard(
                padding: const EdgeInsets.all(16),
                child: Text(
                  p.question,
                  style: theme.textTheme.bodyLarge?.copyWith(height: 1.55),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        for (var i = 0; i < p.choices.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _ChoiceButton(
              label: p.choices[i],
              state: _solved && i == p.answerIndex
                  ? _ChoiceState.correct
                  : _tried.contains(i)
                  ? _ChoiceState.wrong
                  : _ChoiceState.idle,
              onTap: () => _pick(p, i),
            ),
          ),
        const SizedBox(height: 4),
        if (!_solved) ...[
          if (_tried.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                '앗, 아니에요! 다시 생각해 볼까요? 🤔',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: AppColors.wrong,
                ),
              ),
            ),
          if (_hintShown)
            AppCard(
              color: AppColors.sunny.withValues(alpha: 0.18),
              padding: const EdgeInsets.all(14),
              child: Text('💡 ${p.hint}', style: theme.textTheme.bodyMedium),
            )
          else
            OutlinedButton.icon(
              onPressed: () => setState(() => _hintShown = true),
              icon: const Icon(Icons.lightbulb_outline_rounded),
              label: const Text('힌트 보기 (별 −1)'),
            ),
        ] else ...[
          AppCard(
            color: AppColors.correct.withValues(alpha: 0.12),
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '아하! ${'⭐' * _earned}',
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Text(
                  p.explanation,
                  style: theme.textTheme.bodyMedium?.copyWith(height: 1.55),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: () => _next(set),
            child: Text(isLast ? '모두 풀었어요! 🎉' : '다음 퍼즐 ▶'),
          ),
        ],
      ],
    );
  }
}

enum _ChoiceState { idle, correct, wrong }

class _ChoiceButton extends StatelessWidget {
  final String label;
  final _ChoiceState state;
  final VoidCallback onTap;
  const _ChoiceButton({
    required this.label,
    required this.state,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (Color base, double fill) = switch (state) {
      _ChoiceState.correct => (AppColors.correct, 0.16),
      _ChoiceState.wrong => (AppColors.wrong, 0.12),
      _ChoiceState.idle => (scheme.outlineVariant, 0.0),
    };
    return Opacity(
      opacity: state == _ChoiceState.wrong ? 0.6 : 1,
      child: Material(
        color: state == _ChoiceState.idle
            ? scheme.surface
            : base.withValues(alpha: fill),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: base, width: 2),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: state == _ChoiceState.idle ? onTap : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                ),
                if (state == _ChoiceState.correct)
                  const Icon(
                    Icons.check_circle_rounded,
                    color: AppColors.correct,
                  )
                else if (state == _ChoiceState.wrong)
                  const Icon(Icons.close_rounded, color: AppColors.wrong),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
