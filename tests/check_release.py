"""Offline checks only; do not replace Godot runtime tests."""
from collections import Counter
from pathlib import Path
import re

ROOT=Path(__file__).resolve().parents[1]
OFF=10**9
for version,offset in [(5,OFF),(6,0),(7,2*OFF),(8,3*OFF),(81,4*OFF),(82,5*OFF),(90,6*OFF),(100,7*OFF),(101,8*OFF)]:
    for seed in [1,2,47201,OFF-1,OFF]:
        key=seed+offset
        decoded=101 if key>8*OFF else (100 if key>7*OFF else (90 if key>6*OFF else (82 if key>5*OFF else (81 if key>4*OFF else (8 if key>3*OFF else (7 if key>2*OFF else (5 if key>OFF else 6)))))))
        assert decoded==version
        assert key-({5:OFF,6:0,7:2*OFF,8:3*OFF,81:4*OFF,82:5*OFF,90:6*OFF,100:7*OFF,101:8*OFF}[decoded])==seed
print('45 seed-key boundary round trips OK')
assert len({(s%6,(s//6)%6) for s in range(1,37)})==36
print('36 combinations of 6 families × 6 palettes reachable')
for closed in [False,True]:
    edges=Counter(); triangles=0
    def face(a,b,c):
        global triangles
        triangles+=1
        assert len({a,b,c})==3
        for x,y in [(a,b),(b,c),(c,a)]: edges[frozenset((x,y))]+=1
    rings=36 if closed else 37
    for i in range(36):
        n=(i+1)%rings
        for j in range(14):
            k=(j+1)%14
            face((i,j),(i,k),(n,j)); face((i,k),(n,k),(n,j))
    if not closed:
        for j in range(14):
            k=(j+1)%14
            face(('start',),(0,j),(0,k)); face(('end',),(36,j),(36,k))
    assert set(edges.values())=={2}
    assert triangles==1008+(0 if closed else 28)
    print(f'Ring closed={closed}: {triangles} triangles, closed mesh topology')
for f in list(ROOT.glob('scripts/*.gd'))+list(ROOT.glob('scripts/*.gdshader'))+list(ROOT.glob('scenes/*.tscn'))+[ROOT/'project.godot']:
    for ref in re.findall(r'res://([^"\s]+)',f.read_text()):
        assert (ROOT/ref).is_file(),(f,ref)
print('All res:// references resolve')
