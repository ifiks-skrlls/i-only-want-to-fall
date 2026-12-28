"""Offline guards for 0.13.0: the boost follows the camera's flight direction instead of a level heading."""
import pathlib
root = pathlib.Path(__file__).resolve().parents[1]
read = lambda f: (root / f).read_text(encoding="utf-8")
main, hud, boost = read("scripts/main.gd"), read("scripts/hud.gd"), read("scripts/boost.gd")

assert 'config/version="0.13.0"' in read("project.godot")
assert "I ONLY WANT TO FALL  ·  0.13.0" in hud
# The old fixed-direction clamp must be gone.
assert "glide_angle = maxf(glide_angle, -0.16)" not in main
# Boost constants unchanged: duration, cooldown, top speed, acceleration.
for s in ["DURATION: float = 2.6", "COOLDOWN: float = 1.0", "TOP_SPEED: float = 360.0", "ACCEL: float = 95.0", "func request() -> void:"]:
    assert s in boost, s
# Camera orientation follows the velocity, so accelerating along the flight direction is accelerating along the view.
assert "pitch = lerpf(pitch, atan2(velocity.y, horizontal_actual), response)" in main
assert "camera_yaw = lerp_angle(camera_yaw, atan2(-velocity.x, -velocity.z), response)" in main
assert "var view := Vector3(pitch, camera_yaw, bank)" in main
print("0.13.0 guards OK: boost follows the flight/camera direction, fixed clamp removed, version 0.13.0.")
