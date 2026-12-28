"""Offline guards for 0.12.0: explicit boost button and Space key replace double-UP."""
import pathlib
root = pathlib.Path(__file__).resolve().parents[1]
read = lambda f: (root / f).read_text(encoding="utf-8")
main, hud, boost = read("scripts/main.gd"), read("scripts/hud.gd"), read("scripts/boost.gd")

assert 'config/version="0.12.0"' in read("project.godot")
assert "I ONLY WANT TO FALL  ·  0.12.0" in hud
assert "WINDOW" not in boost and "vertical <= -0.65" not in boost and "up_latched" not in boost
assert "func request() -> void:" in boost and "if active() or cooldown > 0.0:" in boost
assert "signal boost_requested" in hud and "boost_requested.emit()" in hud and "boost_button.get_rect().has_point(point)" in hud
assert "hud.boost_requested.connect(_request_boost)" in main
assert "event.physical_keycode == KEY_SPACE" in main and "set_input_as_handled()" in main
assert "Impulso: botón o Espacio" in hud and "Doble arriba" not in hud
print("0.12.0 guards OK: boost button, Space key, double-UP removed, version 0.12.0.")
