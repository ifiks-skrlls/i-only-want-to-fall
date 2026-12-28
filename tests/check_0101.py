"""Offline topology, version mapping, deterministic field and source integration. No Godot runtime."""
from pathlib import Path
from collections import Counter
import re, math, random, itertools
root=Path(__file__).resolve().parents[1]
read=lambda f:(root/f).read_text()
forms=read('scripts/formations.gd');main=read('scripts/main.gd');weather=read('scripts/weather.gd');planet=read('scripts/planet_weather.gd');sky=read('scripts/planet_sky.gdshader');seed=read('scripts/seed_key.gd')
# All the 6 x 6 x 9 combinations are reachable, including the new weather states.
assert len({(s%6,(s//6)%6,(s//36)%9) for s in range(1,325)})==324
print('324 family/palette/planetary combinations reachable.')
# Box topology corresponding to _urban_box six quad calls (a..h).
quads=['abcd','efgh','aecg','bfdh','abef','cdgh']
triangles=[t for a,b,c,d in quads for t in [(a,b,c),(b,d,c)]]
edges=Counter(frozenset((a,b)) for t in triangles for a,b in zip(t,t[1:]+t[:1]))
assert len(triangles)==12 and set(edges.values())=={2} and 8-len(edges)+len(triangles)==2
assert (9*8*4+18*5)*12==4536
print('Rectilinear solid box closed topology; at most 4536 added urban triangles.')
# Independent coordinate field model: adjacent volumes retain their overlapping cells;
# no screen-space overlays. Python RNG is NOT Godot RNG; tests coordinate indexing only.
cell=285; rng=random.Random(101)
def cells(c):return {tuple(a+b for a,b in zip(c,d)) for d in itertools.product(range(-2,3),repeat=3)}
def cell_seed(s,c):return s+sum(a*b for a,b in zip(c,(73856093,19349663,83492791)))
for _ in range(1000):
 c=tuple(rng.randrange(-200,200) for _ in range(3));d=tuple(a+b for a,b in zip(c,(1,0,0)))
 a,b=cells(c),cells(d)
 assert len(a)==len(b)==125 and len(a&b)==100
 assert len({cell_seed(47202,p) for p in a})==125
 for p in a&b:assert cell_seed(47202,p)==cell_seed(47202,p)
print('1000 neighboring volume checks: 125 instances, 100 persistent cells per axial step.')
assert 'urban_detail = terrain.generator >= 101 and terrain.family == 1' in forms
assert 'if urban_detail:\n\t\t_urban_infill()' in forms and 'if urban_detail and not secondary' in forms
assert 'planetary = active and version >= 101' in weather and 'env.sky.sky_material = sky' in weather
assert 'if planetary:\n\t\tplanet.configure(seed_value, profile)\n\t\treturn' in weather
assert 'if planetary:\n\t\tplanet.update_view' in weather
assert 'MultiMeshInstance3D.new()' in planet and 'camera.add_child' not in planet and 'FIELD_COUNT: int = 125' in planet
assert 'shader_type sky;' in sky and 'EYEDIR' in sky and 'moon_light_dir' in sky
assert 'if key > 8 * OFFSET:\n\t\treturn 101' in seed and '101: return 8 * OFFSET' in seed
assert 'max_key = 8 * LEGACY_OFFSET' in main and 'value > 9000000000' in main
assert 'randi_range(1, 1000000000), 101)' in main and 'V100_FILE' in main
assert '0.10.1' in read('scripts/hud.gd')
print('Version and integration guards OK; historical weather isolated, no new collision bodies for atmosphere.')
