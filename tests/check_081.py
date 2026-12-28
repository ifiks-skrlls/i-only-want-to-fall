"""External model tests of 0.8.1. Not a Godot runtime or benchmark."""
from collections import Counter
from random import Random
from pathlib import Path

root=Path(__file__).resolve().parents[1]
rng=Random(810)
NX,NY=12,10
counts=[]
for trial in range(160):
    holes=[]
    for row in range(2):
        for col in range(2):
            if row==1 and col==1 and rng.random()<.35:
                continue
            holes.append((1+col*6+rng.randint(0,1),1+row*5,rng.randint(2,3),rng.randint(2,3)))
    cut=set()
    for x,y,w,h in holes:
        hole={(i,j) for i in range(x,x+w) for j in range(y,y+h)}
        assert all(0<i<NX-1 and 0<j<NY-1 for i,j in hole)
        assert not any((i+di,j+dj) in cut for i,j in hole for di in (-1,0,1) for dj in (-1,0,1))
        cut |= hole
    cells={(i,j) for i in range(NX) for j in range(NY)}-cut
    edges=Counter(); verts=set(); nf=0
    def quad(a,b,c,d):
        global nf
        for f in ((a,b,c),(b,d,c)):
            nf+=1; verts.update(f)
            for p,q in zip(f,f[1:]+f[:1]): edges[frozenset((p,q))]+=1
    for x,y in cells:
        points=[(x,y),(x+1,y),(x,y+1),(x+1,y+1)]
        t=[(*p,1) for p in points]; b=[(*p,0) for p in points]
        quad(*t);quad(*b)
        for direction,i,j in [((-1,0),0,2),((1,0),1,3),((0,-1),0,1),((0,1),2,3)]:
            if (x+direction[0],y+direction[1]) not in cells:quad(t[i],t[j],b[i],b[j])
    assert set(edges.values())=={2}
    assert len(verts)-len(edges)+nf==2-2*len(holes)
    assert len(cells)>=11
    counts.append(nf)
print(f'160 multiperforated plate layouts: closed edges, separated holes and correct Euler characteristic; {min(counts)}–{max(counts)} triangles.')
# Scalar energy model; input response at 60 physics ticks/s.
base,maximum,minimum=205,300,145
speed=base
for _ in range(90): speed=min(maximum,speed+64/60)
assert speed==maximum
for _ in range(600):speed=max(base,speed-1.25/60)
assert abs(speed-287.5)<1e-6
for _ in range(60):speed=max(minimum,speed-55/60)
assert abs(speed-232.5)<1e-6
assert (maximum-base)/1.25==76
print('Scalar energy: maximum reached, 10s neutral = 1035 km/h, active brake works; neutral decay 76s.')
# Model the finish rule and the 10s active-flight return window.
for terrain,formation in [(-550,90),(float('inf'),-760),(float('inf'),200),(-550,-920)]:
    finish=min(0,min(terrain,formation)-140)
    assert finish<=min(terrain,formation)-140 and finish<=0
remaining=10.0
for _ in range(599): remaining=max(0,remaining-1/60)
assert remaining>0
for _ in range(2):remaining=max(0,remaining-1/60)
assert remaining==0
print('Finish altitude is below the lowest mesh; 10s active-flight return timer expires.')
# Guard source integration, not a parser or proof of actual execution.
main=(root/'scripts/main.gd').read_text(); hud=(root/'scripts/hud.gd').read_text(); forms=(root/'scripts/formations.gd').read_text()
assert 'call_deferred("_advance_automatically")' in main and 'hud.previous_requested.connect(_return_previous)' in main
assert 'hud.show_finish(true' not in main and 'previous_button.visible and previous_button.get_rect().has_point(point)' in hud
assert 'if not rich and (i == 0 or i == NX - 1)' in forms and 'terrain.generator >= 81' in forms
print('Source wiring checks OK.')
