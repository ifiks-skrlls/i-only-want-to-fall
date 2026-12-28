extends RefCounted
## Boost, triggered by an explicit button (touch/mouse) or the Space key.
## Double-UP no longer starts it. Pulling UP during a boost still cancels it.
const DURATION: float = 2.6
const COOLDOWN: float = 1.0
const TOP_SPEED: float = 360.0
const ACCEL: float = 95.0

var remaining: float = 0.0
var cooldown: float = 0.0

func reset() -> void:
	remaining = 0.0
	cooldown = 0.0

func active() -> bool:
	return remaining > 0.0

## Starts a boost when none is running and the cooldown has expired.
func request() -> void:
	if active() or cooldown > 0.0:
		return
	remaining = DURATION
	cooldown = DURATION + COOLDOWN

func update(vertical: float, delta: float) -> void:
	remaining = maxf(0.0, remaining - delta)
	cooldown = maxf(0.0, cooldown - delta)
	if vertical >= 0.35 and active():
		remaining = 0.0
		cooldown = COOLDOWN
