import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../models/achievement.dart';
import '../state/app_state.dart';
import '../theme/app_colors.dart';
import 'mascot.dart';

/// 학습 기록을 이미지 카드로 만들어 공유한다.
Future<void> showShareCardDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (_) => const _ShareCardDialog(),
  );
}

class _ShareCardDialog extends ConsumerStatefulWidget {
  const _ShareCardDialog();

  @override
  ConsumerState<_ShareCardDialog> createState() => _ShareCardDialogState();
}

class _ShareCardDialogState extends ConsumerState<_ShareCardDialog> {
  final _boundary = GlobalKey();
  bool _busy = false;

  Future<void> _share() async {
    setState(() => _busy = true);
    try {
      final obj =
          _boundary.currentContext!.findRenderObject()!
              as RenderRepaintBoundary;
      final image = await obj.toImage(pixelRatio: 3);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) return;
      await SharePlus.instance.share(
        ShareParams(
          text: '어른의 수학으로 오늘도 한 걸음! 🧮',
          files: [
            XFile.fromData(
              data.buffer.asUint8List(),
              mimeType: 'image/png',
              name: 'math_for_adults.png',
            ),
          ],
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('공유하지 못했어요. 잠시 후 다시 시도해 주세요')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(statsProvider);
    final badges = achievementsFor(s).where((a) => a.unlocked).toList();
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          RepaintBoundary(
            key: _boundary,
            child: Container(
              width: 300,
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(28),
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF8E7CF3), Color(0xFFB69CFF)],
                ),
              ),
              child: DefaultTextStyle(
                style: const TextStyle(color: Colors.white),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Mascot(size: 84, mood: MascotMood.happy),
                    const SizedBox(height: 8),
                    const Text(
                      '어른의 수학',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        _stat('${s.totalSolved}', '푼 문제'),
                        _stat('${(s.accuracy * 100).round()}%', '정답률'),
                        _stat('${s.currentStreak()}일', '연속'),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      badges.isEmpty
                          ? '이제 막 시작했어요 🌱'
                          : badges.take(6).map((a) => a.emoji).join(' '),
                      style: const TextStyle(fontSize: 24),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '배지 ${badges.length}개 획득',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: AppColors.accent),
            onPressed: _busy ? null : _share,
            icon: const Icon(Icons.ios_share_rounded),
            label: const Text('공유하기'),
          ),
        ],
      ),
    );
  }

  Widget _stat(String value, String label) => Expanded(
    child: Column(
      children: [
        Text(
          value,
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
        ),
        Text(label, style: const TextStyle(fontSize: 12)),
      ],
    ),
  );
}
