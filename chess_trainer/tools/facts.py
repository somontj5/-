"""Stockfish-факты по каждому ходу линий → tools/facts.txt (опора для объяснений).
Формат: N. ход [оценка после, + за белых] | best=X(оценка) если ход хуже лучшего на ≥0.5"""
import os, json, chess, chess.engine, re
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
__file__ = os.path.abspath('tools/masters.py'); exec(open(__file__).read().split('def fetch')[0])
e = chess.engine.SimpleEngine.popen_uci('/usr/games/stockfish'); e.configure({'Threads': 4, 'Hash': 512})
cache = {}
def ev(b):
    k = b.fen()
    if k not in cache:
        if b.is_checkmate(): cache[k] = (-10000 if b.turn else 10000, None)
        elif b.is_game_over(): cache[k] = (0, None)
        else:
            i = e.analyse(b, chess.engine.Limit(depth=15))
            cache[k] = (i['score'].white().score(mate_score=10000), b.san(i['pv'][0]))
    return cache[k]
def f(c): return ('#' if abs(c) > 9000 else '') + ('' if abs(c) > 9000 else '%+.1f' % (c / 100)) + ('w' if c > 9000 else 'b' if c < -9000 else '')
out = []
for id, paths in lines().items():
    for i, p in enumerate(paths):
        start = 0
        if i:
            while start < len(p) and start < len(paths[0]) and p[start] == paths[0][start]: start += 1
        b = chess.Board()
        for s in p[:start]: b.push_san(s)
        row = []
        for k in range(start, len(p)):
            c0, best = ev(b); white = b.turn
            b.push_san(p[k]); c1, _ = ev(b)
            t = f'{k//2+1}{"." if k%2==0 else "..."}{p[k]} {f(c1)}'
            loss = (c0 - c1) if white else (c1 - c0)
            if loss >= 50 and best and best.rstrip('+#') != p[k].rstrip('+#'): t += f' (best {best} {f(c0)})'
            row.append(t)
        out.append(f'== {id}#{i} from_ply={start} n={len(row)}\n' + '; '.join(row))
    open('tools/facts.txt', 'w').write('\n'.join(out) + '\n')
    print(id, flush=True)
e.quit(); print('ГОТОВО')
