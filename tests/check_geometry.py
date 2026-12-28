"""Offline reference checks for the 0.5 layout (not a Godot runtime test)."""
from collections import Counter
import random

RINGS = SIDES = 96

def point(i,j): return (i,j % SIDES)
def perimeter(rect, mirror=False):
    angle, low, width, height = rect
    offsets = ([(j,0) for j in range(width)] + [(width,i) for i in range(height)]
               + [(j,height) for j in range(width,0,-1)] + [(0,i) for i in range(height,0,-1)])
    return [point(low+i,angle+(width-j if mirror else j)) for j,i in offsets]

def check(seed, modern=False):
    rng = random.Random(seed)  # layout bounds, not Godot's PRNG sequence
    pairs=[]
    for level in range(8 if modern else 5):
        if modern:
            low=3+level*11; rise=4; height=rng.randint(5,6); width=rng.randint(13,19)
        else:
            low=5+level*17+rng.randint(0,2)
            rise=rng.randint(5,7); height=rng.randint(5,7); width=rng.randint(8,13)
        angle=rng.randrange(SIDES); twist=rng.randint(-5,5)
        pairs.append(((angle,low+rise,width,height),((angle+48+twist)%SIDES,low,width,height)))
    omitted=set()
    for pair in pairs:
        for angle,low,width,height in pair:
            assert 0 < low < low+height < RINGS
            for i in range(low,low+height):
                for j in range(angle,angle+width):
                    cell=point(i,j)
                    assert cell not in omitted
                    omitted.add(cell)
    edges=Counter(); triangles=0
    def face(a,b,c):
        nonlocal triangles
        assert len({a,b,c})==3
        triangles+=1
        for x,y in [(a,b),(b,c),(c,a)]: edges[frozenset((x,y))]+=1
    def quad(a,b,c,d): face(a,b,c); face(b,d,c)
    for i in range(RINGS):
        for j in range(SIDES):
            if point(i,j) not in omitted:
                quad(point(i,j),point(i,j+1),point(i+1,j),point(i+1,j+1))
    for j in range(SIDES):
        face(('top',),point(RINGS,j),point(RINGS,j+1))
        face(('bottom',),point(0,j),point(0,j+1))
    for n,(a,b) in enumerate(pairs):
        prev=perimeter(a); end=perimeter(b,True)
        assert len(prev)==len(end) and len(set(prev))==len(prev) and len(set(end))==len(end)
        for step in range(1,9):
            curr=end if step==8 else [('tunnel',n,step,j) for j in range(len(prev))]
            for j in range(len(prev)):
                k=(j+1)%len(prev)
                quad(prev[j],prev[k],curr[j],curr[k])
            prev=curr
    assert set(edges.values())=={2}, 'non-manifold edge'
    return triangles

if __name__=='__main__':
    counts=[check(seed) for seed in range(40)]
    modern=[check(seed, True) for seed in range(80)]
    print(f"80 new layouts: closed central mesh topology; {min(modern)}–{max(modern)} central triangles.")
    print(f'40 layouts: every central mesh edge has two incident faces; {min(counts)}–{max(counts)} central triangles.')
    assert abs((300-205)/5 - 19)<1e-9
    assert abs((300-205)/55 - 1.727272727)<1e-6
    print('Neutral coast: 19 s from 300 to 205 m/s; former coast: 1.73 s.')
    print('After 5 seconds neutral: 275 m/s = 990 km/h (scalar target before vector inertia).')
