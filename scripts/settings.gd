extends RefCounted
## Local flight preferences (0.11.0). They change input mapping, camera presentation and the
## planetary background only. Flight physics, boost, audio, geometry and seeds never read them.
const FILE: String = "user://settings_0110.cfg"
const DEFAULTS: Dictionary = {"sensitivity": 1.0, "stick_size": 84.0, "invert_y": false, "visual_shake": true, "dynamic_fov": true, "planet_detail": true}

var sensitivity: float = 1.0
var stick_size: float = 84.0
var invert_y: bool = false
var visual_shake: bool = true
var dynamic_fov: bool = true
var planet_detail: bool = true

func as_dict() -> Dictionary:
	return {"sensitivity": sensitivity, "stick_size": stick_size, "invert_y": invert_y, "visual_shake": visual_shake, "dynamic_fov": dynamic_fov, "planet_detail": planet_detail}

func apply_dict(values: Dictionary) -> void:
	sensitivity = clampf(snappedf(float(values.get("sensitivity", DEFAULTS["sensitivity"])), 0.01), 0.65, 1.35)
	stick_size = clampf(snappedf(float(values.get("stick_size", DEFAULTS["stick_size"])), 1.0), 64.0, 112.0)
	invert_y = bool(values.get("invert_y", DEFAULTS["invert_y"]))
	visual_shake = bool(values.get("visual_shake", DEFAULTS["visual_shake"]))
	dynamic_fov = bool(values.get("dynamic_fov", DEFAULTS["dynamic_fov"]))
	planet_detail = bool(values.get("planet_detail", DEFAULTS["planet_detail"]))

func load_file() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(FILE) != OK:
		return
	var values: Dictionary = {}
	for key in DEFAULTS.keys():
		values[key] = cfg.get_value("flight", key, DEFAULTS[key])
	apply_dict(values)

func save_file() -> bool:
	# Write a temporary file first, then replace the previous settings only on success.
	var cfg := ConfigFile.new()
	var values: Dictionary = as_dict()
	for key in values.keys():
		cfg.set_value("flight", key, values[key])
	var temp: String = FILE + ".tmp"
	if cfg.save(temp) != OK:
		return false
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(temp), ProjectSettings.globalize_path(FILE)) == OK
