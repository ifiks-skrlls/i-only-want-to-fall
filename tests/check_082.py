"""Offline models/guards, not an engine test. Godot execution remains necessary."""
from pathlib import Path
from collections import Counter
from random import Random
from math import dist
root=Path(__file__).resolve().parents[1]
forms=(root/'scripts/formations.gd').read_text()
main=(root/'scripts/main.gd').read_text()
# Both new mesh types are closed capped sweeps; verify shared edge topology.
for rings,sides in [(8,10),(5,10)]:
    edges=Counter(); triangles=[]
    def face(a,b,c):
        assert len({a,b,c})==3
        triangles.append((a,b,c))
        for p,q in [(a,b),(b,c),(c,a)]:edges[frozenset((p,q))]+=1
    for i in range(rings-1):
        for j in range(sides):
            k=(j+1)%sides
            face((i,j),(i,k),(i+1,j));face((i,k),(i+1,k),(i+1,j))
    for j in range(sides):
        k=(j+1)%sides
        face(('start',),(0,j),(0,k));face(('end',),(rings-1,j),(rings-1,k))
    assert set(edges.values())=={2}
    assert len(triangles)==2*rings*sides
    print(f'Closed sweep: {rings} rings, {sides} sides, {len(triangles)} triangles')
# Anchor sampling never chooses an out-of-bounds or partial triangle.
for triangles in range(1,2001):
    for cap in (32,64):
        samples=min(cap,triangles)
        indices=[min(triangles-1,int((j+.5)*triangles/samples)) for j in range(samples)]
        assert len(set(indices))==samples and min(indices)>=0 and max(indices)<triangles
print('4000 sampling cases: distinct complete triangle indices')
# Check selection on synthetic separated solid faces; no bounding-box-only anchors.
rng=Random(82)
for _ in range(200):
    a=[(0,rng.uniform(0,3000),rng.uniform(-800,800)) for _ in range(64)]
    b=[(rng.uniform(800,1200),rng.uniform(0,3000),rng.uniform(-800,800)) for _ in range(64)]
    pairs=[(p,q) for p in a for q in b if 140<=dist(p,q)<=4400]
    for y in (800,2200):
        p,q=min(pairs,key=lambda pq:dist(*pq)+abs((pq[0][1]+pq[1][1])/2-y)*2.2)
        assert p in a and q in b and 140<=dist(p,q)<=4400
print('400 synthetic link selections stay on sampled surfaces and within length constraints')
# Source wiring and regression guards.
assert 'terrain.generator >= 82 and terrain.family != 0' in forms
assert 'if not connected_generation:\n\t\treturn' in forms
assert 'rng.randf_range(0.86, 1.13) if radial_jitter == 1.0' in forms
assert 'var count: int = (24 if anchor_kind == 1 else 15) if connected_generation else 11' in forms
assert 'root = (top[a + 1] + top[a + NX + 1]) * 0.5 - n * 25.0' in forms
assert 'height = minf(height, 8920.0 - root.y)' in forms
assert 'const COAST_DRAG: float = 1.25' in main
assert 'const RETURN_SECONDS: float = 10.0' in main
assert 'V81_FILE' in main and 'max_key = 5 * LEGACY_OFFSET' in main
assert 'value > 9000000000' in main
print('Version gates, historical paths, migration, speed and continuity source guards OK')
