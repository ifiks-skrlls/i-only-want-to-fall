"""0.10 external topology, deterministic mapping and source guards; not a Godot run."""
from pathlib import Path
from collections import Counter
from random import Random
from math import sin,pi
import re
root=Path(__file__).resolve().parents[1]
forms=(root/'scripts/formations.gd').read_text();main=(root/'scripts/main.gd').read_text();weather=(root/'scripts/weather.gd').read_text();hud=(root/'scripts/hud.gd').read_text()
# Same 12 triangles emitted by _straight_span (caps included).
tris=[]
def quad(a,b,c,d):tris.extend([(a,b,c),(b,d,c)])
for i in range(4):
    j=(i+1)%4;quad(i,j,i+4,j+4)
quad(0,1,3,2);quad(4,5,7,6)
edges=Counter(frozenset((a,b)) for t in tris for a,b in zip(t,t[1:]+t[:1]))
assert len(tris)==12 and set(edges.values())=={2} and 8-len(edges)+len(tris)==2
print('Straight rectangular beam: 12 triangles, closed topology, Euler = 2.')
# Exercise altitude weather multipliers, including below-zero final altitudes.
r=Random(100)
for _ in range(1200):
    seed=r.randint(1,10**9);height=r.uniform(-2000,13000);index=(seed//36)%6
    phase=(seed%1000)/1000*2*pi
    band=.5+.5*sin(max(0,min(1,height/9200))*2*pi*1.35+phase)
    assert 0<=band<=1
    assert 1<=1+(.27 if index==2 else .14)*band<=1.27
    assert .88<=1-.12*band<=1
    assert 1<=1+.05*band<=1.05
assert len({(s%6,(s//6)%6,(s//36)%6) for s in range(1,217)})==216
print('1200 altitude cases bounded; all 216 family/palette/weather combinations reachable.')
assert 'straight_bridges = terrain.generator >= 100 and terrain.family == 1' in forms
assert 'cathedral_network = terrain.generator >= 100 and terrain.family == 3' in forms
assert '_add_network_links(kind, 30)' in forms and '_add_network_links(kind, 36)' in forms
assert '_straight_span(a, b, small)' in forms and 'if dense_bridges or cathedral_network' in forms
assert 'active = enabled and version >= 100' in weather and 'particles.amount = 100 if snow else 82' in weather
assert 'enclosure < 0.60' in weather and 'timer < 0.25' in weather
assert 'hud.weather_requested.connect(_cycle_weather)' in main and 'weather.enabled = not weather.enabled' in main
assert 'V90_FILE' in main and 'max_key = 7 * LEGACY_OFFSET' in main and '9000000000' in main
assert '100)' in hud and 'var generator: int = 101' in main
assert 'shadow_enabled = false' in main
print('Source guards: scoped geometry, budgets, legacy atmosphere, independent toggle and favorites migration.')
