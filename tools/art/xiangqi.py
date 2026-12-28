"""棋盘上走的那几盘象棋（client/scripts/world3d/toys3d.gd 的 GAMES）是这儿走出来的：前八步照中炮对屏风马，往后往前看两三步挑一步。

    for s in 1 6 8; do python3 tools/art/xiangqi.py $s; done      # 种子 1、6、8 走到将死，收进了游戏

10 行 9 列，行 0 是红的底线，路 0 是红的左手。大写红、小写黑。
"""
import random
import sys
START={}
for c,p in enumerate("RNBAKABNR"): START[(0,c)]=p; START[(9,c)]=p.lower()
for c in(1,7): START[(2,c)]='C'; START[(7,c)]='c'
for c in(0,2,4,6,8): START[(3,c)]='P'; START[(6,c)]='p'
V=dict(K=10000,R=90,C=45,N=42,B=20,A=20,P=10)
red=lambda p:p.isupper()
def pseudo(b,side):
    for (r,c),p in list(b.items()):
        if red(p)!=side: continue
        t=p.upper(); lo,hi=(0,2) if side else (7,9)
        def ok(x,y): return 0<=x<10 and 0<=y<9 and not((x,y) in b and red(b[(x,y)])==side)
        if t=='K':
            for d,e in((1,0),(-1,0),(0,1),(0,-1)):
                if lo<=r+d<=hi and 3<=c+e<=5 and ok(r+d,c+e): yield (r,c),(r+d,c+e)
        elif t=='A':
            for d in(1,-1):
                for e in(1,-1):
                    if lo<=r+d<=hi and 3<=c+e<=5 and ok(r+d,c+e): yield (r,c),(r+d,c+e)
        elif t=='B':
            for d in(2,-2):
                for e in(2,-2):
                    x=r+d
                    if (x<=4 if side else x>=5) and ok(x,c+e) and (r+d//2,c+e//2) not in b: yield (r,c),(x,c+e)
        elif t=='N':
            for d,e in((2,1),(2,-1),(-2,1),(-2,-1),(1,2),(1,-2),(-1,2),(-1,-2)):
                leg=(r+(d//2 if abs(d)==2 else 0),c+(e//2 if abs(e)==2 else 0))
                if leg not in b and ok(r+d,c+e): yield (r,c),(r+d,c+e)
        elif t in'RC':
            for d,e in((1,0),(-1,0),(0,1),(0,-1)):
                x,y=r+d,c+e; jump=False
                while 0<=x<10 and 0<=y<9:
                    if (x,y) in b:
                        if t=='R':
                            if red(b[(x,y)])!=side: yield (r,c),(x,y)
                            break
                        if jump:
                            if red(b[(x,y)])!=side: yield (r,c),(x,y)
                            break
                        jump=True
                    elif not jump: yield (r,c),(x,y)
                    x+=d;y+=e
        else:
            f=1 if side else -1
            if ok(r+f,c): yield (r,c),(r+f,c)
            if (r>4 if side else r<5):
                for e in(1,-1):
                    if ok(r,c+e): yield (r,c),(r,c+e)
def king(b,side):
    k='K' if side else 'k'
    return next((q for q,p in b.items() if p==k),None)
def check(b,side):
    k=king(b,side); o=king(b,not side)
    if k is None: return True
    if o and k[1]==o[1] and not any((r,k[1]) in b for r in range(min(k[0],o[0])+1,max(k[0],o[0]))): return True
    return any(t==k for _,t in pseudo(b,not side))
def do(b,m):
    n=dict(b); n[m[1]]=n.pop(m[0]); return n
def legal(b,side): return [m for m in pseudo(b,side) if not check(do(b,m),side)]
def ev(b,side):
    s=0
    for (r,c),p in b.items():
        t=p.upper(); a=r if red(p) else 9-r
        v=V[t]+(4-abs(c-4))*0.4
        if t=='P': v+= (8 if a>4 else 0)+a*0.5
        if t in'NRC': v+=min(a,6)*0.8
        s+= v if red(p) else -v
    return s if side else -s
def ab(b,side,d,al,be):
    if king(b,side) is None: return -9000-d
    if d==0: return ev(b,side)
    ms=sorted(pseudo(b,side),key=lambda m:-V.get(b.get(m[1],'x').upper(),0))
    for m in ms:
        v=-ab(do(b,m),not side,d-1,-be,-al)
        if v>al: al=v
        if al>=be: break
    return al
def best(b,side,d,rnd,seen):
    out=[]
    for m in legal(b,side):
        n=do(b,m); v=-ab(n,not side,d-1,-99999,99999)
        if not legal(n,not side): v=99999
        v-=60*seen.count(frozenset(n.items())); out.append((v+rnd.random()*3,m))
    return max(out)[1] if out else None
if __name__=='__main__':
    seed=int(sys.argv[1]); rnd=random.Random(seed)
    # 中炮对屏风马：炮二平五 马8进7 马二进三 车9平8 车一平二 马2进3 兵七进一 卒7进1（红看自己的右手是列 8）
    book=[((2,7),(2,4)),((9,7),(7,6)),((0,7),(2,6)),((9,8),(9,7)),((0,8),(0,7)),((9,1),(7,2)),((3,2),(4,2)),((6,6),(5,6))]
    b=dict(START); side=True; mv=[]; seen=[]
    while len(mv)<70:
        ls=legal(b,side)
        if not ls: break
        m=book[len(mv)] if len(mv)<len(book) else best(b,side,3 if side else 2,rnd,seen)
        assert m in ls,(len(mv),m)
        mv.append((m,b.get(m[1],''))); b=do(b,m); seen.append(frozenset(b.items())); side=not side
    print(seed,len(mv),'mate' if not legal(b,side) else '-', 'red' if not side else 'black', sum(1 for _,c in mv if c), ' '.join('%d%d%d%d'%(a[0],a[1],z[0],z[1]) for (a,z),_ in mv),flush=True)
