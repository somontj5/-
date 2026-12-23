"""Статистика базы мастеров Lichess по каждой позиции всех линий.
Запуск: python3 tools/masters.py  → tools/masters.json (можно прерывать: уже скачанное не качается заново)."""
import json, os, re, sys, time, urllib.request, urllib.error
import chess
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
OUT = os.path.join(ROOT, 'tools', 'masters.json')

def pgn(p): return [t for t in (re.sub(r'^\d+\.(\.\.)?', '', x) for x in p.split()) if t]

def lines():
    s = open(os.path.join(ROOT, 'lib/data/lines.dart')).read()
    main = {m[1]: pgn(m[2]) for m in re.finditer(
        r"OpeningLine\(\s*'([^']+)',\s*'[^']+',\s*_\w,\s*_\w,\s*'([^']+)'", s)}
    ex = open(os.path.join(ROOT, 'lib/data/extras.dart')).read()
    paths = {k: [v] for k, v in main.items()}
    for name in ('kVariations', 'kViews'):
        if name not in ex: continue
        block = ex.split(name + ' = {')[1].split('\n};')[0]
        for m in re.finditer(r"'(\w+)': \[(.*?)\]", block, re.S):
            for v in re.findall(r"'([^']+)'", m[2]):
                h = re.match(r'(\d+)(\.\.\.|\.)', v)
                ply = (int(h[1]) - 1) * 2 + (h[2] == '...')
                paths[m[1]].append(main[m[1]][:ply] + pgn(v))
    return paths

def fetch(ucis):
    url = 'https://explorer.lichess.ovh/masters?moves=30&topGames=0&play=' + ','.join(ucis)
    while True:
        try:
            req = urllib.request.Request(url, headers={'User-Agent': 'chess-trap-trainer/1.7 (curl compatible)'})
            with urllib.request.urlopen(req, timeout=20) as r:
                d = json.load(r)
            return {'n': d['white'] + d['draws'] + d['black'],
                    'moves': {m['san']: [m['white'], m['draws'], m['black']] for m in d['moves']}}
        except urllib.error.HTTPError as e:
            if e.code != 429: raise
            print('429, жду 65 с', flush=True); time.sleep(65)
        except Exception as e:
            print('повтор:', e, flush=True); time.sleep(5)

def main():
    data = json.load(open(OUT)) if os.path.exists(OUT) else {}
    todo = []
    for paths in lines().values():
        for path in paths:
            b = chess.Board(); ucis = []
            for i in range(len(path) + 1):
                key = ' '.join(x.rstrip('+#!?') for x in path[:i])
                if key not in data and (key, list(ucis)) not in todo: todo.append((key, list(ucis)))
                if i < len(path): ucis.append(b.push_san(path[i]).uci())
    print('позиций:', len(todo), flush=True)
    for i, (key, ucis) in enumerate(todo):
        data[key] = fetch(ucis)
        if i % 20 == 0 or i == len(todo) - 1:
            json.dump(data, open(OUT, 'w'), ensure_ascii=False); print(i, flush=True)
        time.sleep(0.7)
    print('ГОТОВО', flush=True)
main()
