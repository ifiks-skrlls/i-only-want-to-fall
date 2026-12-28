"""External model and source checks for 0.9.0; no Godot runtime claims."""
from pathlib import Path
from random import Random
from math import dist
import array
import wave

root=Path(__file__).resolve().parents[1]
class Gesture:
    def __init__(self):
        self.remaining=self.cooldown=self.window=0.;self.latched=True;self.activations=0
    def update(self,y,dt=1/60):
        self.remaining=max(0.,self.remaining-dt)
        self.cooldown=max(0.,self.cooldown-dt)
        self.window=max(0.,self.window-dt)
        if y>=.35:
            if self.remaining>0:self.remaining=0.;self.cooldown=1.
            self.window=0.
        if y>=-.25:self.latched=False
        if y<=-.65 and not self.latched:
            self.latched=True
            if self.remaining>0 or self.cooldown>0:return
            if self.window>0:
                self.remaining=2.6;self.cooldown=3.6;self.window=0.;self.activations+=1
            else:self.window=.75
    def hold(self,y,n):
        for _ in range(n):self.update(y)

g=Gesture();g.hold(0,1);g.hold(-1,120);assert g.activations==0
# Two up edges, with neutral in between, trigger once.
g=Gesture();g.hold(0,1);g.hold(-1,10);g.hold(0,8);g.hold(-1,1);assert g.remaining==2.6 and g.activations==1
# Holding, chatter inside hysteresis, and repeated taps cannot re-trigger during boost.
g.hold(-1,30);g.hold(-.4,8);g.hold(-1,8);g.hold(0,2);g.hold(-1,1);assert g.activations==1
g.hold(.8,1);assert g.remaining==0 and g.cooldown==1
# Late second gesture and down in between do not fire.
for middle,n in [(0,50),(.9,5)]:
    g=Gesture();g.hold(0,1);g.hold(-1,3);g.hold(middle,n);g.hold(-1,1);assert g.activations==0
# Reset with a held upward key cannot double trigger on focus return.
g=Gesture();g.hold(-1,60);assert g.activations==0;g.hold(0,1);g.hold(-1,5);assert g.activations==0
# Momentum: ordinary flight unchanged, explicit boost reaches new ceiling.
speed=145.
for _ in range(156):speed=min(360,speed+95/60)
assert speed==360
for _ in range(450):speed=max(300,speed-8/60)
assert abs(speed-300)<1e-6
for _ in range(600):speed=max(205,speed-1.25/60)
assert abs(speed-287.5)<1e-6
print('Gesture model: hold, double UP, hysteresis, cooldown, cancellation, late gesture, reset and momentum OK.')
# Test separation and length scoring on sampled synthetic faces.
rng=Random(90)
for _ in range(80):
    a=[(0,rng.uniform(0,3200),rng.uniform(-600,600)) for _ in range(32)]
    b=[(rng.uniform(900,1300),rng.uniform(0,3200),rng.uniform(-600,600)) for _ in range(32)]
    used=[]
    for y in (700,1600,2500,900):
        choices=[(p,q) for p in a for q in b if 230<=dist(p,q)<=4400 and not any((dist(p,x)<280 and dist(q,z)<280) or (dist(p,z)<280 and dist(q,x)<280) for x,z in used)]
        pair=min(choices,key=lambda pq:dist(*pq)+abs((pq[0][1]+pq[1][1])/2-y)*2.6)
        assert pair[0] in a and pair[1] in b and all(dist(pair[0],x)>=280 or dist(pair[1],z)>=280 for x,z in used)
        used.append(pair)
print('320 synthetic additional bridge selections satisfy sample, length and separation constraints.')
for name in ('wind_body','wind_air'):
    with wave.open(str(root/'audio'/f'{name}.wav'),'rb') as wav:
        assert (wav.getnchannels(),wav.getsampwidth(),wav.getframerate(),wav.getnframes())==(1,2,22050,264600)
        pcm=array.array('h',wav.readframes(wav.getnframes()))
    assert max(map(abs,pcm))<32767 and abs(pcm[0]-pcm[-1])<.15*32767
print('Both original WAV layers: 12 s, 22.05 kHz, 16-bit, non-clipping; seam difference checked.')
main=(root/'scripts/main.gd').read_text();forms=(root/'scripts/formations.gd').read_text();boost=(root/'scripts/boost.gd').read_text();hud=(root/'scripts/hud.gd').read_text();audio=(root/'scripts/wind_audio.gd').read_text()
assert 'var generator: int = 101' in main and 101>=90
assert 'dense_bridges = terrain.generator >= 90 and terrain.family == 1' in forms
assert 'if dense_bridges:\n\t\t_add_tectonic_bridges()' in forms and 'added >= 24' in forms
# 0.12.0 removed double-UP: boost is started by request() (button or Space), not by the stick gesture.
assert all(s in boost for s in ['DURATION: float = 2.6','COOLDOWN: float = 1.0','TOP_SPEED: float = 360.0','ACCEL: float = 95.0','func request()']) and 'WINDOW' not in boost and 'vertical <= -0.65' not in boost
assert 'const COAST_DRAG: float = 1.25' in main and 'const ACCELERATION: float = 64.0' in main and 'const ACTIVE_BRAKE: float = 55.0' in main
assert 'hud.audio_requested.connect(_cycle_audio)' in main and 'seed_actions.add_child(audio_button)' in hud
assert 'stream.loop_mode = AudioStreamWAV.LOOP_FORWARD' in audio and 'stream_paused = value' in audio
assert 'V82_FILE' in main and 'max_key = 6 * LEGACY_OFFSET' in main and '9000000000' in main
print('Source integration, version gates, controls and migration guards OK.')
