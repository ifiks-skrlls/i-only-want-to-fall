extends Node
## Two original seamless noise loops; independent of flight and visual effects.
const LOW = preload("res://audio/wind_body.wav")
const HIGH = preload("res://audio/wind_air.wav")
var mode: int = 1 # off / soft / full
var flight_speed: float = 205.0
var enclosure: float = 0.0
var boosting: bool = false
var audible: bool = false
var suspended: bool = false
var body: AudioStreamPlayer
var air: AudioStreamPlayer
var enclosed_mix: float = 0.0

func _ready() -> void:
	body = _make_layer(LOW)
	air = _make_layer(HIGH)

func _make_layer(source: AudioStreamWAV) -> AudioStreamPlayer:
	var stream: AudioStreamWAV = source.duplicate() as AudioStreamWAV
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = roundi(stream.get_length() * float(stream.mix_rate))
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = -70.0
	add_child(player)
	player.play()
	return player

func cycle_mode() -> void:
	mode = (mode + 1) % 3

func set_suspended(value: bool) -> void:
	suspended = value
	body.stream_paused = value
	air.stream_paused = value
	if value:
		body.volume_db = -70.0
		air.volume_db = -70.0

func _process(delta: float) -> void:
	if suspended:
		return
	var t: float = 1.0 - exp(-3.5 * delta)
	enclosed_mix = lerpf(enclosed_mix, enclosure, t)
	var intensity: float = smoothstep(145.0, 360.0, flight_speed)
	var body_db: float = lerpf(-24.0, -11.0, intensity) + enclosed_mix * 3.5
	var air_db: float = lerpf(-32.0, -13.0, intensity) - enclosed_mix * 11.0
	if boosting:
		air_db += 2.0
	if mode == 1:
		body_db -= 6.0
		air_db -= 6.0
	if mode == 0 or not audible:
		body_db = -70.0
		air_db = -70.0
	body.volume_db = lerpf(body.volume_db, body_db, t)
	air.volume_db = lerpf(air.volume_db, air_db, t)
	body.pitch_scale = lerpf(body.pitch_scale, lerpf(0.88, 1.16, intensity), t)
	air.pitch_scale = lerpf(air.pitch_scale, lerpf(0.92, 1.22, intensity), t)
