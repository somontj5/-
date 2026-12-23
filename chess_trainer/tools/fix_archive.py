"""tools/masters.json → lib/data/archive.dart"""
import json,re,os
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)),'..'))
__file__=os.path.abspath('tools/masters.py'); exec(open(__file__).read().split('def fetch')[0])
# цифры архива
d=json.load(open('tools/masters.json'))
out=["/// Сгенерировано tools/fix_archive.py по базе мастеров Lichess.","/// На каждый путь: (сколько полуходов есть в базе, партий в этой позиции).","library;","","const Map<String, List<(int, int)>> kArchive = {"]
for id,paths in lines().items():
    r=[]
    for path in paths:
        keys=[' '.join(m.rstrip('+#!?') for m in path[:k]) for k in range(len(path)+1)]
        last=0
        for k in range(1,len(path)+1):
            mv=path[k-1].rstrip('+#!?')
            if not any(s.rstrip('+#')==mv for s in d[keys[k-1]]['moves']): break
            last=k
        r.append(f"({last}, {d[keys[last]]['n']})")
    out.append(f"  '{id}': [{', '.join(r)}],")
out+=["};","","""/// Подпись под путём: что об этой линии говорит архив.
String? archiveText(String id, int path) {
  final a = kArchive[id];
  if (a == null || path >= a.length) return null;
  final (plies, games) = a[path];
  final move = (plies + 1) ~/ 2;
  return 'База мастеров Lichess: до $move-го хода, партий в этой позиции — $games.';
}"""]
open('lib/data/archive.dart','w').write('\n'.join(out)+'\n')
