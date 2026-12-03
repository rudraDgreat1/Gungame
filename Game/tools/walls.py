import json,re,sys
d=json.load(open('/tmp/hulls.json'))
from collections import defaultdict
SKIPTOK={'Ring0','Ring1','Fire','Lid','Cap','Stripe','Plank','RubbleGrp'}
groups=defaultdict(list)
for o in d['objs']:
    n=o['name']
    if n.startswith('Lamp') or n.startswith('Rubble'): continue
    if o['h']<0.4: continue
    m=re.match(r'^(.*?)(\.\d+)?$',n);stem,suf=m.group(1),m.group(2) or ''
    toks=stem.split('_')
    while toks and (toks[-1] in SKIPTOK or (toks[0]=='Bags' and toks[-1].isdigit() and len(toks)>2)): toks.pop()
    groups['_'.join(toks)+suf]+=o['hull']
def hull(pts):
    pts=sorted(set(map(tuple,pts)))
    if len(pts)<3: return pts
    def cr(o,a,b): return (a[0]-o[0])*(b[1]-o[1])-(a[1]-o[1])*(b[0]-o[0])
    lo=[];up=[]
    for p in pts:
        while len(lo)>=2 and cr(lo[-2],lo[-1],p)<=0: lo.pop()
        lo.append(p)
    for p in reversed(pts):
        while len(up)>=2 and cr(up[-2],up[-1],p)<=0: up.pop()
        up.append(p)
    return lo[:-1]+up[:-1]
def simplify(h,maxn=12):
    import math
    h=list(h)
    while len(h)>maxn:
        # remove vertex whose removal loses least area
        best=None
        for i in range(len(h)):
            a,b,c=h[i-1],h[i],h[(i+1)%len(h)]
            ar=abs((b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0]))
            if best is None or ar<best[0]: best=(ar,i)
        h.pop(best[1])
    return h
S=32.0
polys=[]
for k,pts in sorted(groups.items()):
    h=simplify(hull(pts))
    px=[((x+30)*S,(30-y)*S) for x,y in h]
    polys.append((k,px))
lines=["# Wall shapes for the Alley Arena, in world pixels (map is 1920 x 1920).",
"# Generated from Design/Alley Arena/alley_arena.blend: one convex outline per obstacle.",
"# Re-generate this file if the map layout changes.","extends RefCounted","","const ARENA_SIZE := 1920.0","","const WALLS := ["]
for k,px in polys:
    lines.append('\t# %s'%k)
    lines.append('\tPackedVector2Array([%s]),'%', '.join('Vector2(%.1f, %.1f)'%p for p in px))
lines.append("]")
open('/home/user/gungame/Game/data/alley_walls.gd','w').write('\n'.join(lines)+'\n')
print(len(polys))
from PIL import Image,ImageDraw
im=Image.open('/home/user/gungame/Game/assets/map/alley_arena.jpg').resize((960,960));dr=ImageDraw.Draw(im)
for k,px in polys: dr.polygon([(x/2,y/2) for x,y in px],outline=(0,255,0))
im.save('/tmp/ov2.jpg')

# spawn points: open spots far from walls and from the edges, spread out
import math
def segdist(p,a,b):
    ax,ay=a;bx,by=b;px,py=p;dx,dy=bx-ax,by-ay
    t=max(0,min(1,((px-ax)*dx+(py-ay)*dy)/(dx*dx+dy*dy or 1)))
    return math.hypot(px-ax-t*dx,py-ay-t*dy)
def inside(p,poly):
    c=False;n=len(poly)
    for i in range(n):
        x1,y1=poly[i];x2,y2=poly[(i+1)%n]
        if (y1>p[1])!=(y2>p[1]) and p[0]<(x2-x1)*(p[1]-y1)/(y2-y1)+x1: c=not c
    return c
def clear(p):
    best=1e9
    for k,poly in polys:
        if inside(p,poly): return 0
        for i in range(len(poly)): best=min(best,segdist(p,poly[i],poly[(i+1)%len(poly)]))
    return best
cands=[(x,y) for x in range(160,1761,40) for y in range(160,1761,40)]
cands=[p for p in cands if clear(p)>=90]
sp=[min(cands,key=lambda p:math.hypot(p[0]-960,p[1]-960))]
while len(sp)<12:
    sp.append(max(cands,key=lambda p:min(math.hypot(p[0]-q[0],p[1]-q[1]) for q in sp)))
print(len(cands),sp)
src=open('/home/user/gungame/Game/data/alley_walls.gd').read()
src+="\n# Spawn points: open spots at least 90 px from any wall, spread across the map.\nconst SPAWNS := [\n"+''.join('\tVector2(%d, %d),\n'%p for p in sp)+"]\n"
open('/home/user/gungame/Game/data/alley_walls.gd','w').write(src)
for p in sp: dr.ellipse([p[0]/2-8,p[1]/2-8,p[0]/2+8,p[1]/2+8],outline=(255,0,255),width=3)
im.save('/tmp/ov2.jpg')
