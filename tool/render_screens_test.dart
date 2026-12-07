// ignore_for_file: invalid_use_of_visible_for_testing_member
// 화면 렌더 점검용(앱 코드 아님): 목업 데이터로 주요 화면을 PNG로 뽑아 눈으로 확인한다.
//   OUT=/절대/경로/폴더 flutter test tool/render_screens_test.dart
// 브라우저·시뮬레이터 없이 flutter test 만으로 렌더. 폰트는 주아체를 Roboto에도 매핑해 한글 두부글자를 막는다.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:math_for_adults/data/content_repository.dart';
import 'package:math_for_adults/l10n/app_localizations.dart';
import 'package:math_for_adults/models/math_problem.dart';
import 'package:math_for_adults/models/user_stats.dart';
import 'package:math_for_adults/screens/game/brain_puzzle_screen.dart';
import 'package:math_for_adults/screens/game/sokoban_screen.dart';
import 'package:math_for_adults/screens/main_shell.dart';
import 'package:math_for_adults/screens/quiz/quiz_screen.dart';
import 'package:math_for_adults/state/app_state.dart';
import 'package:math_for_adults/theme/app_theme.dart';

Future<void> _loadFonts() async {
  final bytes = File('assets/fonts/Jua-Regular.ttf').readAsBytesSync();
  for (final family in ['Jua', 'Roboto']) {
    final l = FontLoader(family)..addFont(Future.value(ByteData.sublistView(bytes)));
    await l.load();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final out = Platform.environment['OUT'] ?? '/tmp/render_out';
  final dark = Platform.environment['DARK'] == '1';
  final tag = dark ? '_dark' : '';

  Future<void> shoot(
    WidgetTester tester,
    String name,
    Widget screen, {
    double height = 844,
    Map<String, Object> extraPrefs = const {},
  }) async {
    final repo = ContentRepository();
    final s1 = await tester.runAsync(() => repo.loadSubject('수학Ⅰ')) ?? [];
    final now = DateTime.now();
    String key(DateTime d) => StatsNotifier.dateKey(d);
    final wrong = s1.where((p) => p.type == ProblemType.choice).take(5).toList();
    final stats = UserStats(
      totalSolved: 184,
      recent: const [],
      totalCorrect: 141,
      streakDays: 12,
      weeklySolved: 23,
      weeklyKey: key(now.subtract(Duration(days: now.weekday - 1))),
      wrongProblems: {for (final p in wrong) p.id: p},
      wrongAddedAt: {for (final p in wrong) p.id: now.millisecondsSinceEpoch},
      solvedByChapter: const {
        '수학Ⅰ|수열': 47,
        '수학Ⅰ|삼각함수': 31,
        '수학Ⅱ|미분': 28,
      },
      continueFrom: const ContinueInfo(
        subject: '수학Ⅰ',
        chapter: '수열',
        lesson: '등차수열',
        progress: 0.4,
      ),
      attendance: {
        for (var i = 0; i < 12; i++) key(now.subtract(Duration(days: i))),
      },
      solvedIds: {for (final p in s1.take(80)) p.id},
      lessonAnswered: const {'수학Ⅰ|수열|등차수열': 9, '수학Ⅰ|삼각함수|삼각함수의 그래프': 8},
      lessonCorrect: const {'수학Ⅰ|수열|등차수열': 4, '수학Ⅰ|삼각함수|삼각함수의 그래프': 3},
    );
    SharedPreferences.setMockInitialValues({
      'user_stats_v1': jsonEncode(stats.toJson()),
      'settings_v1': jsonEncode(const Settings().toJson()),
      'mfa_ads_removed': true,
      'brain_stars_v1': ['0:3', '1:2', '2:3', '3:1'],
      'sokoban_best_v1': ['0:12', '1:20', '2:25'],
      ...extraPrefs,
    });
    final prefs = await SharedPreferences.getInstance();

    tester.view.physicalSize = Size(390 * 2, height * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final boundary = GlobalKey();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        child: RepaintBoundary(
          key: boundary,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            themeMode: dark ? ThemeMode.dark : ThemeMode.light,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: screen,
          ),
        ),
      ),
    );
    for (var i = 0; i < 30; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
      await tester.pump(const Duration(milliseconds: 120));
    }
    final ro = boundary.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final bytes = await tester.runAsync(() async {
      final img = await ro.toImage(pixelRatio: 1.5);
      return (await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
    });
    Directory(out).createSync(recursive: true);
    File('$out/$name$tag.png').writeAsBytesSync(bytes!);
  }

  setUpAll(() async {
    await _loadFonts();
    // 보안 저장소(로그인 토큰) 플러그인은 테스트 환경에 없으므로 빈 값을 돌려준다.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
      (_) async => null,
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/google_mobile_ads'),
      (_) async => null,
    );
  });

  testWidgets('home', (t) => shoot(t, 'home', const MainShell(), height: 1500));
  testWidgets('subjects', (t) => shoot(t, 'subjects', const MainShell(initialIndex: 1)));
  testWidgets('review', (t) => shoot(t, 'review', const MainShell(initialIndex: 2)));
  testWidgets('stats', (t) => shoot(t, 'stats', const MainShell(initialIndex: 3), height: 1500));
  testWidgets('settings', (t) => shoot(t, 'settings', const MainShell(initialIndex: 4), height: 1100));
  testWidgets('quiz', (t) async {
    final repo = ContentRepository();
    final ps = await t.runAsync(() => repo.loadSubject('수학Ⅱ')) ?? [];
    final p = ps.firstWhere((e) => e.type == ProblemType.choice && e.hints.isNotEmpty);
    await shoot(t, 'quiz', QuizScreen(problems: [p, ...ps.take(5)], sessionTitle: p.lesson));
  });
  testWidgets('quiz_answered', (t) async {
    final repo = ContentRepository();
    final ps = await t.runAsync(() => repo.loadSubject('수학Ⅱ')) ?? [];
    final p = ps.firstWhere((e) => e.type == ProblemType.choice && e.hints.isNotEmpty);
    await shoot(
      t,
      'quiz_answered',
      QuizScreen(problems: [p, ...ps.take(5)], sessionTitle: p.lesson, initialSelected: (p.answerIndex + 1) % 4),
      height: 1400,
    );
  });
  testWidgets('brain_menu', (t) => shoot(t, 'brain_menu', const BrainMenuScreen(), height: 1100));
  testWidgets('brain_play', (t) => shoot(t, 'brain_play', const BrainPlayScreen(level: 3)));
  testWidgets('sokoban_menu', (t) => shoot(t, 'sokoban_menu', const SokobanMenuScreen(), height: 1100));
}
