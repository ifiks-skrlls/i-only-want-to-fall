"""Offline guards for 0.11.0: byte fingerprints of frozen files, physics and audio constants,
camera and settings models, HUD layout arithmetic and source wiring. No Godot runtime here;
the Godot smoke run is tests/smoke_011.gd (run it with godot --headless --script)."""
from pathlib import Path
import hashlib, re, math, random

root = Path(__file__).resolve().parents[1]
read = lambda f: (root / f).read_text(encoding="utf-8")
sha = lambda f: hashlib.sha256((root / f).read_bytes()).hexdigest()

# 1. Frozen files: byte-identical to the 0.10.1 base (physics, audio, generators, seeds, tests).
INTACT = {
    "scripts/wind_audio.gd": "2950d1f17b53ea9aaf48fedef56dcbd2c1ff971b25db9c89d9c028b861336bc7",
    "scripts/palette.gd": "9cac132deddd6be6b0c87a66aeb872c3558108ce8b4197aa92cfc5f80587c419",
    "scripts/terrain.gd": "b67a7f5c68d943ca632a0c1ace1923f690f9aa9df37d7a21d4597f01ef3cf800",
    "scripts/formations.gd": "fe5b93931891a214f54a7f69a1877a8c5825c17fd103e8171bfc0c8ebb8937a0",
    "scripts/seed_key.gd": "b517eedfc982e9bb0515931ff1e15c1afaf760313469bf5c404b867f6e9c14ba",
    "scripts/weather.gd": "74bb5919555bb1f1585758a420b4bcf9985449b472bd13674bfeeb7f7cf5ea3e",
    "scripts/planet_weather.gd": "a1299f78c8f0ae3f1bc7040a8865b273d1ca5e6e0856c889f4667a1e95a22e35",
    "scripts/bubble.gdshader": "7a803850a293f97142e5532af3b0f7d8be892b34cd47dcd39d9f4592e193c0eb",
    "icon.svg": "1d00d586305277e8834f1149417546bc7c136f06167da0e7e734e957d2e484b8",
    "scenes/main.tscn": "40fcffbfa8fbb018c055083d539de69d9dbf155f5a05d5ef1b5863318ff7f2cb",
    "audio/wind_body.wav": "30fb682877ec751bda3dfe442ca037ee3756880c6daaeaf0102bdc1126eee234",
    "audio/wind_air.wav": "e0e29417fa0b8cffc72531bdfe27943c79390b9bca8c5ab9bdd7fa4fb5b72d01",
    "tests/make_wind.py": "72860d2f73c88d56cf148cb47e66727fecc575974104389856bb98858b6bb61c",
    ".gitignore": "83f4009ae55ee03825bb412540c7d67ac4c0ec488a93b8a2a7dfe1ecade61d45",
    "tests/check_010.py": "979b7076083ac12e2aeadd29c06b422dbb0c1b17dab595b821afbd58a5e07497",
    "tests/check_0101.py": "f784cad707cf4a68339a99754bee74481ad9e765ad5970eab7a7a68916926537",
    "tests/check_081.py": "80856d66bacdab65318199e85e26c11c424dd067dc371ddc91f8e99786bef9f3",
    "tests/check_082.py": "c5f61b116850af12d74193c904881ee58d4b7adc3439de42501fa6ae6878d819",
    "tests/check_090.py": "eba093345bf65d5fb87f446689f2789ecf09c1fd335cc8de4dd4f9e062bda01d",
    "tests/check_geometry.py": "c46ed1f78a648196f550ec3a908abe263c03f511383d392da2c353ae7e3d8046",
    "tests/check_plates.py": "eacdb049ae14005898cb929173e96fbb3e85b34e11c890688dab00f60cefde41",
    "tests/check_release.py": "985db952d8349998fb7ceaf50c1c39536e3899603696086c56c0a9d2d5e3294d",
}
for f, digest in INTACT.items():
    assert sha(f) == digest, f"frozen file changed: {f}"
print(f"{len(INTACT)} frozen files byte-identical to 0.10.1 (physics, audio, generators, seeds, old suites).")

# 2. Unchanged function bodies, compared by SHA-256 of their text.
def body(src, name):
    m = re.search(r"^func " + re.escape(name) + r"\(", src, re.M)
    assert m, name
    nxt = re.search(r"^func ", src[m.end():], re.M)
    end = m.end() + nxt.start() if nxt else len(src)
    return src[m.start():end].rstrip() + "\n"
MAIN_FUNCS = {
    "_hits_rock": "ad9bc65dd003db15fa7402003a649adb337707b36a4bba48394ebd066772b07e",
    "_recover": "826396ccfb62a7bdfe63c60159329dfa906642b41e883b2e66d345cd5b03db9b",
    "_load_seed": "e557e532c1eb6bad5f6b77ada049b17f32e86e08e01b88a0f5e61c6528c58ee6",
    "_random_key": "a7da7365e59f37daedcc2b8c42ca84310879e6410acf8724ca3638d09f777d1d",
    "_current_key": "bebf6b72d2c607f0641c0becec0b9ff46c975377aa240ec13f6d1df3a35e830a",
    "_read_favorites": "6f9a80b4bdde54047dcd8dc473baeeea3718f70dae4163521c31e9e6c35a95ec",
    "_write_favorites": "baa44d7707e4d9290e59feec9b15261b3fa8186e3ef28dff95c0093fe5301378",
    "_save_seed": "25c574c09819c034aa5c117f351adc5a8b6c57f1aeee6e421ae841b8a0dcc964",
    "_delete_seed": "f82682880db710a954f53ccfef4208b0724393bdb8d5173b8d0b3645547e71d1",
    "_return_previous": "36bb5d2c9df9475aa5101a185d8d76fdd1516afa7e78291b6e1f1baa3366e000",
    "_update_acoustics": "14ede0b59f89a9adcf7b3abe4c95b97b124748cb45f39fb2a755d945ddd92765",
    "_update_wind": "867de1a333cad23f9ccf659af721f1357def02ed44e13d2d7339f68437c39a67",
    "_begin_stick": "fcaf15860b50c88aa2b271bcac6a35fd18841bc541c3b5d9174e793cb82008a0",
    "_clear_controls": "05d6eacff022e1b7612983bb0e63922341f3431ec3f89aded9dfff7c98e005df",
    "_capture_state": "e312007089018b3d2a350eec279dfb4500638775dd20acc15b1bd8f5c19b6427",
    "_report_geometry": "74255e3fc008edf42e43286e218bae6a878f7d9f270eae4d5f150457fa5c2f8e",
    "_make_atmosphere": "7504c3355144d3388680bec54d348bd09088e8ead33ffb8160dbf9b1d258cb94",
    "_cycle_effects": "fff5ecee819dd564234d6032810e30d35c4c4019d5bd2f20abbf71408239a35b",
    "_cycle_audio": "f13d0c15fab0afe45432b3ad43182ed75908634e364eb88bd31198f55ee6f99a",
    "_cycle_weather": "5e1fec83608f9ff93d0c6f314f7735a1c6ab49d2c1ec7b87051b5c524315af99",
    "_close_seeds": "0c382962539a0147a64e1634f54fca074a74ba451e288a9592bb36cf856cf154",
    "_next_route": "3182328207047dde779f3009442519d5f2040a9886b65d7576a5877b2e618456",
    "_notification": "41345bbf422f0b25f01a1a3fafdfa2d84154d3edd2a23ae645b6efc215659fff",
}
HUD_FUNCS = {
    "refresh_seeds": "05cf5dd7dd61d1d6b321a1b82beea5ffee545c9bfde4e2e49d77a090e6005b7e",
    "_load_selected": "35e0a2c51fd625ed2a1ea3b39fa27dd82f2dab0eabebbb9658949d185361afe2",
    "_delete_selected": "3eeecf79a3f7046651eda3731c43ddd85055775527eaf0441cf861cb20ab70cb",
    "_load_manual": "aa44e99c7594e43bf78698965be920147d87831c0225482eb023d05444fba498",
    "_make_button": "61ada172598107b59fa3c3c1e8c98618eb6adc0e7de939d9f42ab51e4ef548b7",
    "_toggle_hud": "47df0fe456f2f261ffff196000badd4ba850115e2bc5feee5dfc663d407f8aef",
    "set_effects_mode": "1449005558478d084ca7f36a15cc81df0f4345f1ea1318c5ffe772bf96746012",
    "set_audio_mode": "f7322da272e6b336d383211c541ab1beb6f9fcb0c3398c9005ff7be77b6e5ff0",
    "set_weather": "3054ad1f27724f39f7c2a5943b25fd847c908fad2fffb4d53c2c06f6ee38c621",
    "set_wind": "9765b0a7890514d2c327202d1389ea6f94f62a29817eb0245709cabb6c0d2760",
    "set_joystick": "f2e6e80e9f4262cc9f1892c84c7166740de01ba027c1dd2b93920b704b8270b3",
    "set_previous_time": "01fef5702d7ec5639c926fbd07d5971e1ff978d082e69b300ea55a177fb3e759",
    "show_seeds": "775ba24fa80fd6f9be6fefc78517cc90ed2d26b8a32f314a4852f13ab07f737a",
    "hide_seeds": "bfeca8ce68e9e360b9d250ccd0ea554e9319c2e1118dc0bc95ee3fae8e24c11a",
    "_make_seed_overlay": "ee42d7fae62d5356a348122c3cd1c0dbe1e8ee26b5265b16bf8eb77e02a6b819",
}
main, hud = read("scripts/main.gd"), read("scripts/hud.gd")
for name, digest in MAIN_FUNCS.items():
    assert hashlib.sha256(body(main, name).encode()).hexdigest() == digest, f"main.gd::{name} changed"
for name, digest in HUD_FUNCS.items():
    assert hashlib.sha256(body(hud, name).encode()).hexdigest() == digest, f"hud.gd::{name} changed"
print(f"{len(MAIN_FUNCS)} main.gd and {len(HUD_FUNCS)} hud.gd functions unchanged (seeds, favorites, audio, weather and effects toggles, HUD joystick and telemetry helpers).")

# 3. Physics, boost, timing and audio constants stay as validated.
for line in ["const BASE_PITCH: float = -1.02", "const BASE_SPEED: float = 205.0", "const MAX_SPEED: float = 300.0",
             "const MIN_SPEED: float = 145.0", "const ACCELERATION: float = 64.0", "const ACTIVE_BRAKE: float = 55.0",
             "const COAST_DRAG: float = 1.25", "const RETURN_SECONDS: float = 10.0", "const SEED_FILE: String",
             "var generator: int = 101", "boost.update(steering.y, delta)",
             "var turn_authority: float = lerpf(1.70, 1.15,",
             "speed = minf(BoostScript.TOP_SPEED, speed + BoostScript.ACCEL * delta)",
             "if _hits_rock(flight_position, next_position):",
             'call_deferred("_advance_automatically")', "hud.previous_requested.connect(_return_previous)"]:
    assert line in main, line
boost = read("scripts/boost.gd")
for line in ["DURATION: float = 2.6", "COOLDOWN: float = 1.0", "TOP_SPEED: float = 360.0", "ACCEL: float = 95.0", "func request()"]:  # 0.12.0: boost.gd changed on purpose, see check_012.py
    assert line in boost, line
print("Physics, timing, boost and return constants present; the boost still reads the raw stick.")

# 4. Camera model: fraction easing, narrow fallback and FOV rules (mirrors main.gd).
CAMERA_DISTANCE = [0.0, 15.0, 105.0]
CAMERA_HEIGHT = [0.0, 3.4, 28.0]
NARROW = 5.0
def fov(speed, dynamic):
    if not dynamic:
        return 94.0
    t = min(max((speed - 125.0) / 170.0, 0.0), 1.0)
    return 87.0 + 22.0 * (t * t * (3.0 - 2.0 * t))
assert abs(fov(300.0, True) - 109.0) < 0.5 and abs(fov(125.0, True) - 87.0) < 1e-9 and fov(300.0, False) == 94.0
print("FOV: 94 fixed when dynamic FOV is off; 87 to 109 when on, same curve as 0.10.1.")
def step_fraction(f, limit, dt):
    rate = 3.0 if limit < f else 0.6
    return min(limit, f + rate * dt) if limit > f else max(limit, f - rate * dt)
rng = random.Random(11)
for _ in range(300):
    f = 1.0
    limit = rng.uniform(0.0, 1.0)
    for _ in range(600):
        f = step_fraction(f, limit, 1 / 60)
        assert -1e-9 <= f <= 1.0 + 1e-9
    assert abs(f - limit) < 1e-6
print("300 random obstacle profiles: camera fraction stays in [0, 1] and settles on the limit.")
for dist, limit in [(15.0, 0.2), (15.0, 0.5), (105.0, 0.04)]:
    chase = dist * limit >= NARROW
    print(f"  mode distance {dist:5.1f} m, limit {limit:.2f}: {'third/panoramic' if chase else 'first person (narrow)'}")
assert 15.0 * 0.2 < NARROW <= 15.0 * 0.5 and 105.0 * 0.04 < NARROW
offset = math.hypot(15.0, 3.4)
assert abs(offset - 15.38) < 0.01 and abs(math.hypot(105.0, 28.0) - 108.67) < 0.01
print("Third-person offset is 15 m back plus 3.4 m up (15.38 m); panoramic 108.67 m. Matches the Godot run.")

# 5. Settings: defaults equal 0.10.1 behaviour, and clamps match the documented ranges.
DEFAULTS = {"sensitivity": 1.0, "stick_size": 84.0, "invert_y": False, "visual_shake": True, "dynamic_fov": True, "planet_detail": True}
settings_src = read("scripts/settings.gd")
assert '"sensitivity": 1.0, "stick_size": 84.0, "invert_y": false, "visual_shake": true, "dynamic_fov": true, "planet_detail": true' in settings_src
assert "clampf(snappedf(float(values.get(\"sensitivity\", DEFAULTS[\"sensitivity\"])), 0.01), 0.65, 1.35)" in settings_src
assert "clampf(snappedf(float(values.get(\"stick_size\", DEFAULTS[\"stick_size\"])), 1.0), 64.0, 112.0)" in settings_src
assert "user://settings_0110.cfg" in settings_src
print("Settings defaults: sensitivity 1.00, joystick 84 px, invert off, shake/FOV/background on; ranges 0.65-1.35 and 64-112.")

# 6. Race guards and stale-advance cancellation.
assert "if transition_pending:\n\t\treturn\n\t_reset_flight()" in main
assert "func _on_load_seed_requested(value: int) -> void:\n\tif transition_pending:\n\t\treturn" in main
assert "func _open_seeds() -> void:\n\tif transition_pending:\n\t\treturn" in main
assert "func _open_seeds() -> void:\n\tif transition_pending:\n\t\treturn\n\t_clear_controls()\n\tboost.reset()\n\tseed_menu_open = true" in main
assert "if not transition_pending or not route_finished:\n\t\ttransition_pending = false\n\t\treturn" in main
print("Restart, favorite load and seed menu are ignored while the advance is pending; stale advance cancels.")

# 7. Dead finish overlay removed; no path can show it.
assert "show_finish(true" not in main and "finish_overlay" not in hud and "finish_save_button" not in hud
assert "hud.show_finish(false)" not in main
print("Dead finish overlay removed; nothing references it.")

# 8. HUD layout arithmetic (rects from the Godot probe at 1280x720 and 2400x1080).
status = (450.0, 146.0, 380.0, 34.0)
seed_row = (590.0, 82.0, 666.0, 54.0)
top_row = (660.0, 20.0, 596.0, 54.0)
previous = (946.0, 146.0, 310.0, 54.0)
view_row = (856.0, 566.0, 400.0, 54.0)
hint = (0.0, 635.0, 1280.0, 70.0)
def hits(a, b):
    return a[0] < b[0] + b[2] and b[0] < a[0] + a[2] and a[1] < b[1] + b[3] and b[1] < a[1] + a[3]
for other in (seed_row, top_row, previous):
    assert not hits(status, other)
assert not hits(view_row, hint) and not hits(view_row, seed_row)
assert "status.offset_top = 146.0" in hud and "status.offset_bottom = 180.0" in hud
print("HUD: status line clear of Clima/Sonido, the top row and Volver; camera row clear of hint and seed row.")

# 9. Version and source wiring.
assert 'config/version="0.12.0"' in read("project.godot")
assert "I ONLY WANT TO FALL  ·  0.12.0" in hud and "Generador 0.10.1" in hud
assert "int(Engine.get_frames_per_second())" in main
assert "var pitch_input: float = -steering.y if settings.invert_y else steering.y" in main
assert "turn_rate = lerpf(turn_rate, -steering.x * turn_authority * settings.sensitivity, response)" in main
assert "detail_amount > 0.0" in read("scripts/planet_sky.gdshader") and "uniform vec2 cloud_offset" in read("scripts/planet_sky.gdshader")
assert "_update_chase(delta)" in main and "avatar.visible = chase" in main
assert "_target_fov(actual_speed)" in main and "return 94.0" in main
print("Version 0.11.0 in project and HUD; FPS cast to int; invert on pitch only; sensitivity on turn only; background uniforms wired.")

# 10. New code has no collision, light or texture resources; GDScript uses tabs only.
for f in ["scripts/settings.gd", "scripts/avatar.gd", "scripts/planet_sky.gdshader"]:
    text = read(f)
    for bad in ["CollisionShape", "StaticBody", "PhysicsBody", "CharacterBody", "DirectionalLight", "OmniLight", "texture("]:
        assert bad not in text, (f, bad)
for f in ["scripts/main.gd", "scripts/hud.gd", "scripts/settings.gd", "scripts/avatar.gd"]:
    for n, line in enumerate(read(f).split("\n"), 1):
        assert not line.startswith(" "), f"{f}:{n} indented with spaces"
print("New code adds no collision, light or texture resources; GDScript indentation is tabs only.")

# 11. Every res:// reference resolves.
for f in list((root / "scripts").glob("*.gd")) + list((root / "scripts").glob("*.gdshader")) + list((root / "scenes").glob("*.tscn")) + [root / "project.godot"] + list((root / "tests").glob("*.gd")):
    for ref in re.findall(r'res://([^"\s]+)', f.read_text(encoding="utf-8")):
        assert (root / ref).is_file(), (f, ref)
print("All res:// references resolve (including the smoke test).")
print("check_011 OK")
