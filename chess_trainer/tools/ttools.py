"""Проверка и поиск ловушек: Stockfish (оценка) + Maia (как часто люди играют ход).
Запуск: python3 ttools.py audit | mine [id...] | seeds
Всё лежит в /home/user/gen (Stockfish 17, lc0+Maia, TSV дебютов Lichess)."""
import re, sys, json, subprocess, multiprocessing as mp, os
import chess, chess.engine
G='/home/user/gen'
SF=G+'/stockfish/stockfish-ubuntu-x86-64-avx2'
LC0=G+'/lc0/build/lc0'
LINES=os.environ.get('LINES_DART','/home/user/flutter_app/chess_trainer/lib/data/lines.dart')
VAL={1:1,2:3,3:3,4:5,5:9}
def parse_pgn(p): return [t for t in re.sub(r'\d+\.(\.\.)?','',p).split() if t]
def load_lines():
    s=open(LINES).read(); out=[]
    for m in re.finditer(r"OpeningLine\(\s*'([^']+)',\s*'([^']+)',\s*_(\w),\s*_(\w),\s*'([^']+)'",s):
        out.append(dict(id=m[1],title=m[2],kind='trap' if m[3]=='t' else 'opening',side='white' if m[4]=='w' else 'black',moves=parse_pgn(m[5])))
    return out
def play(moves):
    b=chess.Board()
    for s in moves: b.push_san(s)
    return b
def cp(info,pov): return info['score'].pov(pov).score(mate_score=10000)
def mat(b,c): return sum(VAL.get(p.piece_type,0)*(1 if p.color==c else -1) for p in b.piece_map().values())
def engine():
    e=chess.engine.SimpleEngine.popen_uci(SF); e.configure({'Threads':1,'Hash':64}); return e
class Maia:
    def __init__(s,lv):
        s.p=subprocess.Popen([LC0,'--weights=%s/maia-%d.pb.gz'%(G,lv),'--backend=eigen','--threads=1','--verbose-move-stats'],stdin=subprocess.PIPE,stdout=subprocess.PIPE,stderr=subprocess.DEVNULL,text=True,bufsize=1)
        s.send('uci'); s.wait('uciok'); s.send('setoption name PolicyTemperature value 1'); s.send('isready'); s.wait('readyok')
    def send(s,x): s.p.stdin.write(x+'\n'); s.p.stdin.flush()
    def wait(s,k):
        out=[]
        while True:
            l=s.p.stdout.readline()
            if not l: break
            out.append(l)
            if l.startswith(k): break
        return out
    def probs(s,b):
        s.send('position fen '+b.fen()); s.send('go nodes 1'); d={}
        for l in s.wait('bestmove'):
            m=re.match(r'info string ([a-h][1-8][a-h][1-8][qrbn]?)\s+\(\s*\d+\s*\)\s+N:\s+\d+ \(\+\s*\d+\) \(P:\s*([\d.]+)%',l)
            if m: d[m[1]]=float(m[2])/100
        return d
    def close(s): s.send('quit')
LV=(1100,1500,1900)
class Ctx:
    def __init__(s): s.e=engine(); s.m=[Maia(l) for l in LV]
    def probs(s,b):
        r={}
        for i,m in enumerate(s.m):
            for k,v in m.probs(b).items(): r.setdefault(k,[0,0,0])[i]=v
        return r
    def close(s): s.e.quit(); [m.close() for m in s.m]
D=12
def audit_one(l):
    c=Ctx(); U=chess.WHITE if l['side']=='white' else chess.BLACK; O=not U
    b=chess.Board(); rows=[]
    for i,s in enumerate(l['moves']):
        mv=b.parse_san(s)
        if b.turn==O:
            r=c.e.analyse(b,chess.engine.Limit(depth=D),multipv=5); best=cp(r[0],O); pl=None
            for x in r:
                if x['pv'][0]==mv: pl=cp(x,O)
            if pl is None:
                b2=b.copy(); b2.push(mv); pl=cp(c.e.analyse(b2,chess.engine.Limit(depth=D)),O)
            pr=c.probs(b); rows.append(dict(ply=i,san=s,loss=best-pl,p=max(pr.get(mv.uci(),[0])),p15=pr.get(mv.uci(),[0,0,0])[1],p3=pr.get(mv.uci(),[0,0,0])))
        else:
            r=c.e.analyse(b,chess.engine.Limit(depth=D)); best=cp(r,U)
            b2=b.copy(); b2.push(mv); rows.append(dict(ply=i,san=s,user=True,loss=best-cp(c.e.analyse(b2,chess.engine.Limit(depth=D)),U)))
        b.push(mv)
    opp=[r for r in rows if not r.get('user')]; bait=max(opp,key=lambda r:r['loss'])
    bp=play(l['moves'][:bait['ply']]); pre=cp(c.e.analyse(bp,chess.engine.Limit(depth=14)),U)
    b2=bp.copy(); b2.push_san(bait['san']); post=cp(c.e.analyse(b2,chess.engine.Limit(depth=16)),U)
    res=dict(id=l['id'],bait=bait,pre=pre,post=post,pre_loss=max([r['loss'] for r in opp if r['ply']<bait['ply']]+[0]),
             user_loss=max([r['loss'] for r in rows if r.get('user')]+[0]),later=max([r['loss'] for r in opp if r['ply']>bait['ply']]+[0]),mate=play(l['moves']).is_checkmate())
    c.close(); return res
def gain_word(post): return 'мат' if post>=9000 else 'ферзь' if post>=800 else 'фигура' if post>=250 else 'пешка'
def scan(c,U,path,found,seen,left,tag):
    b=play(path); O=not U
    if b.is_game_over() or len(found)>=40: return
    if b.turn==U:
        r=c.e.analyse(b,chess.engine.Limit(depth=D)); scan(c,U,path+[b.san(r['pv'][0])],found,seen,left-1,tag); return
    key=b.board_fen()+str(b.turn)
    if key in seen: return
    seen.add(key); pr=c.probs(b)
    sh=c.e.analyse(b,chess.engine.Limit(depth=D),multipv=min(12,b.legal_moves.count()))
    best=cp(sh[0],O); sc={x['pv'][0].uci():cp(x,O) for x in sh}; cont=[]
    for uci,pp in pr.items():
        pm=max(pp)
        if pm<0.02: continue
        mv=chess.Move.from_uci(uci)
        if mv not in b.legal_moves: continue
        s=sc.get(uci)
        if s is None:
            b2=b.copy(); b2.push(mv); s=cp(c.e.analyse(b2,chess.engine.Limit(depth=D)),O)
        loss=best-s
        if loss>=150 and best>=-150 and len(path)>=6: found.append(dict(tag=tag,path=list(path),bait=b.san(mv),uci=uci,p=pp,best=best,loss=loss))
        elif loss<=70 and pm>=0.06 and left>0: cont.append((pm,b.san(mv)))
    cont.sort(reverse=True)
    for pm,san in cont[:4]: scan(c,U,path+[san],found,seen,left-1,tag)
def finish(c,b,U,st,maxply=14):
    sans=[]; bb=b.copy()
    for i in range(maxply):
        if bb.is_game_over(): break
        mv=c.e.analyse(bb,chess.engine.Limit(depth=D))['pv'][0]; sans.append(bb.san(mv)); bb.push(mv)
        if bb.is_game_over(): break
        if i>=3 and bb.turn==U and mat(bb,U)-st>=2 and not bb.is_check() and not any(bb.is_capture(m) for m in bb.legal_moves): break
    while sans and not bb.is_checkmate():
        if bb.turn!=U: break
        bb.pop(); sans.pop()
    return sans,bb
def mine_one(o):
    """o: dict(id, side, moves). Возвращает кандидатов-ловушек."""
    c=Ctx(); U=chess.WHITE if o['side']=='white' else chess.BLACK; found=[]; seen=set(); out=[]
    try:
        m=o['moves']
        for k in range(4,len(m)+1):
            if play(m[:k]).turn!=U: scan(c,U,m[:k],found,seen,0,o['id'])
        scan(c,U,m,found,seen,12,o['id'])
        found.sort(key=lambda f:-max(f['p']))
        for f in found[:14]:
            b=play(f['path']); mv=chess.Move.from_uci(f['uci']); st=mat(b,U); b.push(mv)
            post=cp(c.e.analyse(b,chess.engine.Limit(depth=18)),U)
            if post<250: continue
            sans,bb=finish(c,b,U,st)
            f.update(post=post,cont=sans,gain=mat(bb,U)-st,mate=bb.is_checkmate(),pre=cp(c.e.analyse(play(f['path']),chess.engine.Limit(depth=16)),U))
            out.append(f)
    except Exception as ex: sys.stderr.write(o['id']+' '+repr(ex)+'\n')
    c.close(); return o['id'],out
def run(fn,items,outname,procs=3):
    res={}
    with mp.Pool(procs) as p:
        for k,v in p.imap_unordered(fn,items): res[k if isinstance(k,str) else k['id']]=v; print(k if isinstance(k,str) else k['id'],flush=True)
    json.dump(res,open(G+'/'+outname,'w'),ensure_ascii=False); print('DONE')
def _audit(l): return l['id'],audit_one(l)
if __name__=='__main__':
    cmd=sys.argv[1]; L=load_lines(); ids=sys.argv[2:]
    if cmd=='audit': run(_audit,[l for l in L if l['kind']=='trap' and (not ids or l['id'] in ids)],'audit.json')
    if cmd=='mine': run(mine_one,[l for l in L if l['kind']=='opening' and (not ids or l['id'] in ids)],'mined.json')
    if cmd=='seeds2': run(mine_one,json.load(open(G+'/seeds2.json')),'mined_seeds2.json')
    if cmd=='seeds': run(mine_one,json.load(open(G+'/seeds.json')),'mined_seeds.json')
