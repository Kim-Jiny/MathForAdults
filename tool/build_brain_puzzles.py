#!/usr/bin/env python3
"""쉬어가는 두뇌 퍼즐 병합: <dir>/<slug>.json(챕터별 10문제) → assets/puzzles/brain.json.

사용: python3 tool/build_brain_puzzles.py <퍼즐_디렉터리>
챕터 순서는 아래 CHAPTERS 순서(쉬운 테마부터). 구조 검증(보기 4개·중복 없음·정답 범위·금지 문자)을 통과해야 쓴다.
"""
import json, sys, os, re

CHAPTERS = [
    ('shopping', '장바구니 센스', '🛒'),
    ('pattern', '이상한 규칙', '🔢'),
    ('trap', '함정 문제', '🪤'),
    ('scale', '저울·물통·자르기', '⚖️'),
    ('detective', '거짓말쟁이 탐정', '🕵️'),
]
KEYS = ('question', 'choices', 'answerIndex', 'hint', 'explanation')


def check(slug, i, p):
    tag = f'{slug}#{i + 1}'
    assert all(k in p for k in KEYS), f'{tag}: 필드 누락'
    assert len(p['choices']) == 4 and len(set(p['choices'])) == 4, f'{tag}: 보기 4개·중복 없음'
    assert 0 <= p['answerIndex'] < 4, f'{tag}: answerIndex 범위'
    for k in ('question', 'hint', 'explanation'):
        assert p[k].strip(), f'{tag}: {k} 비어 있음'
    blob = json.dumps(p, ensure_ascii=False)
    assert '&amp;' not in blob and '&lt;' not in blob, f'{tag}: HTML 엔티티'
    assert not re.search(r'(?<![\w])-\d', blob), f'{tag}: ASCII 하이픈 음수(−U+2212 사용)'


def main(src):
    chapters = []
    for slug, name, emoji in CHAPTERS:
        path = os.path.join(src, f'{slug}.json')
        if not os.path.exists(path):
            print(f'건너뜀(없음): {slug}')
            continue
        puzzles = json.load(open(path))
        for i, p in enumerate(puzzles):
            check(slug, i, p)
            puzzles[i] = {k: p[k] for k in KEYS}
        chapters.append({'name': name, 'emoji': emoji, 'puzzles': puzzles})
    out = os.path.join(os.path.dirname(__file__), '..', 'assets', 'puzzles', 'brain.json')
    os.makedirs(os.path.dirname(out), exist_ok=True)
    json.dump({'chapters': chapters}, open(out, 'w'), ensure_ascii=False, indent=1)
    print('저장:', sum(len(c['puzzles']) for c in chapters), '문제 /', len(chapters), '챕터')


if __name__ == '__main__':
    main(sys.argv[1])
