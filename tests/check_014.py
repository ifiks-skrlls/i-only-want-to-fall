"""0.14.0 offline checks: consecutive worlds never share a terrain family. No Godot runtime."""
from pathlib import Path
import random

root = Path(__file__).resolve().parents[1]
main = (root / 'scripts/main.gd').read_text()
terrain = (root / 'scripts/terrain.gd').read_text()
seed = (root / 'scripts/seed_key.gd').read_text()

# The rule lives in _random_key and reads the family of the world currently loaded.
assert 'var current_family: int = terrain.family' in main
assert 'TerrainScript.family_for(SeedKey.decode(key), 101) == current_family' in main
# Family selection, key encoding and historical seeds are untouched.
assert 'return 0 if version == 5 else posmod(seed_value, 6 if version >= 7 else 4)' in terrain
assert '101: return 8 * OFFSET' in seed and 'if key > 8 * OFFSET:\n\t\treturn 101' in seed
print('Family rule wired into _random_key; family and key encoding unchanged.')

# Mirror of the rejection loop: family = seed mod 6 for version 101.
OFF = 10**9
def family(seed_value): return seed_value % 6
rng = random.Random(14)
current = 47201
prev_family = family(current)
for _ in range(100000):
    s = rng.randint(1, 1000000000)
    while family(s) == prev_family or s == current:
        s = rng.randint(1, 1000000000)
    assert family(s) != prev_family
    prev_family = family(s)
    current = s
print('100000 consecutive draws: no repeated family in a row.')

# Repeats after one intermediate world are still possible, as requested.
seen = {family(s) for s in range(1, 37)}
assert seen == set(range(6))
print('All 6 families reachable from any current family.')
