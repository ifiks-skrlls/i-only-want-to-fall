"""Offline combinatorial mesh test mirroring _plate's cell-face topology.
Does not execute Godot, inspect the real meshes, or benchmark the GPU.
"""
from collections import Counter
from itertools import product
from pathlib import Path
import re

NX, NY = 8, 6
counts = []
for windowed, hx, hy, hw in product([False, True], range(2,4), range(1,4), [2,3]):
    cells = {(i,j) for i in range(NX) for j in range(NY)
             if not (windowed and hx <= i < hx+hw and hy <= j < hy+2)
             and not (i in (0,NX-1) and j in (0,NY-1))}
    # Every aperture lies strictly inside the plate; no diagonal contact.
    if windowed:
        assert all(0 < x < NX-1 and 0 < y < NY-1 for x in range(hx,hx+hw) for y in range(hy,hy+2))
        assert len(cells)==44-2*hw
    edges = Counter(); faces = []
    def quad(a,b,c,d):
        for f in ((a,b,c),(b,d,c)):
            assert len(set(f))==3
            faces.append(f)
            for p,q in zip(f, f[1:]+f[:1]): edges[frozenset((p,q))]+=1
    for x,y in cells:
        a,b,c,d=(x,y),(x+1,y),(x,y+1),(x+1,y+1)
        top=[(*p,1) for p in (a,b,c,d)]; bot=[(*p,0) for p in (a,b,c,d)]
        quad(*top); quad(*bot)
        for direction, i,j in [((-1,0),0,2),((1,0),1,3),((0,-1),0,1),((0,1),2,3)]:
            if (x+direction[0],y+direction[1]) not in cells:
                quad(top[i],top[j],bot[i],bot[j])
    assert set(edges.values())=={2}
    vertices=set(v for f in faces for v in f)
    assert len(vertices)-len(edges)+len(faces)==(0 if windowed else 2)
    counts.append(len(faces))
print(f'{len(counts)} plate configurations: all edges have two incident faces; Euler characteristic matches holes; {min(counts)}–{max(counts)} triangles per plate.')
# Conservative budget based on actual primitive loops: sweep points*28; plate max.
plate=max(counts)
print('New family triangle upper bounds (no outer rim):', {
    'cordillera':9*plate+6*5*28,
    'archipielago':18*plate+18*3*28,
    'catedral':12*15*28+24*3*28+9*plate})
# Known seed family mapping; old versions keep their exact seed and palette logic.
for seed,family in [(47209,1),(47216,2),(47223,3),(47202,0),(47230,4),(47201,5)]:
    assert seed%6==family
print('6 documented seeds match family mapping.')
