"""tools/explain/*.txt → assets/explain.txt (объяснение к каждому ходу всех линий).
Формат источника: `== id#путь`, затем по строке `Ход | объяснение` на каждый НОВЫЙ ход пути
(общие с уже объяснёнными начала пропускаются).
`python3 tools/explain.py todo [n m]` — какие ходы ещё не объяснены (линии с n по m)."""
import os, sys, glob, re
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
__file__ = os.path.abspath('tools/masters.py'); exec(open(__file__).read().split('def fetch')[0])
norm = lambda s: s.rstrip('+#!?')
key = lambda m: ' '.join(map(norm, m))
P = lines()
label = lambda k, s: f'{k//2+1}{"." if k%2==0 else "..."}{s}'
done, errors = {}, []
def new_moves(path):
    return [(k, path[k-1], key(path[:k])) for k in range(1, len(path)+1) if key(path[:k]) not in done]
for f in sorted(glob.glob('tools/explain/*.txt')):
    block = None
    def close():
        if block and block[2]: errors.append(f'{block[0]}: не хватает {len(block[2])} объяснений, начиная с {block[2][0][1]}')
    for n, l in enumerate(open(f).read().split('\n'), 1):
        if not l.strip(): continue
        if l.startswith('== '):
            close()
            id, i = l[3:].strip().split('#')
            block = [l[3:], id, new_moves(P[id][int(i)])]
            continue
        san, text = [x.strip() for x in l.split('|', 1)]
        if not block[2]: errors.append(f'{f}:{n} лишняя строка {san}'); continue
        k, want, kk = block[2].pop(0)
        if norm(san) != norm(want): errors.append(f'{f}:{n} {block[0]}: ждали {label(k-1, want)}, а тут {san}'); block[2] = []; continue
        done[kk] = text
    close()
if errors: print('\n'.join(errors[:20])); sys.exit(1)
if sys.argv[1:2] == ['todo']:
    ids = list(P); a, b = (int(sys.argv[2]), int(sys.argv[3])) if len(sys.argv) > 2 else (0, len(ids))
    seen = set(done)
    for id in ids[a:b]:
        for i, p in enumerate(P[id]):
            row = []
            for k in range(1, len(p)+1):
                if key(p[:k]) not in seen: seen.add(key(p[:k])); row.append(label(k-1, p[k-1]))
            if row: print(f'== {id}#{i}  (после: {" ".join(p[:len(p)-len(row)][-4:])})\n' + ' '.join(row))
else:
    total = {key(p[:k]) for ps in P.values() for p in ps for k in range(1, len(p)+1)}
    open('assets/explain.txt', 'w').write(''.join(f'{k}\t{v}\n' for k, v in done.items() if k in total))
    print(f'объяснено {len(total & set(done))} из {len(total)}')
