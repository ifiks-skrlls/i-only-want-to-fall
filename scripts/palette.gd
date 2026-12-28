extends RefCounted
## Seeded art direction, independent of the geometry RNG.
const PROFILES = [
	["Clásico", "507f9c", "c7d7ce", "536f77", "d4e4ed", "ffead0", "345c60", "697d88", "d8e5df", 0.00052, 1.05, 0.72],
	["Mar de ámbar", "586583", "e8b58d", "9c6759", "f8d6b7", "fff0c5", "603d4b", "b27655", "f5d4a2", 0.00032, 1.08, 0.72],
	["Glaciar", "315a83", "c4e1ed", "64849e", "cdeaff", "f0f8ff", "29465f", "719fbc", "e5f7ff", 0.00029, 1.10, 0.78],
	["Crepúsculo violeta", "302d62", "b69fbf", "585176", "c7c7f6", "ffd0ad", "38334f", "79678f", "e4c5e6", 0.00036, 0.95, 0.78],
	["Océano mineral", "224b58", "b7d8c7", "426b65", "c4eadc", "f3edc8", "254b50", "609d8b", "d9e6bd", 0.00031, 1.02, 0.74],
	["Luna de cobre", "373947", "c6a697", "715d62", "e9d4cf", "ffe0b8", "4b3a43", "956e68", "e9cab4", 0.00026, 1.08, 0.76]
]

static func index_for(seed_value: int, version: int) -> int:
	return 0 if version < 7 else posmod(floori(float(seed_value) / 6.0), PROFILES.size())

static func name_for(seed_value: int, version: int) -> String:
	return str(PROFILES[index_for(seed_value, version)][0])

static func recolor(colors: PackedColorArray, vertices: PackedVector3Array, index: int) -> PackedColorArray:
	if index == 0:
		return colors
	var profile: Array = PROFILES[index]
	var dark := Color(str(profile[6]))
	var middle := Color(str(profile[7]))
	var light := Color(str(profile[8]))
	for i in range(0, colors.size(), 3):
		var original: Color = colors[i]
		var luminance: float = original.r * 0.2126 + original.g * 0.7152 + original.b * 0.0722
		var t: float = clampf((luminance - 0.20) / 0.68, 0.0, 1.0)
		var col: Color = dark.lerp(middle, t * 2.0) if t < 0.5 else middle.lerp(light, (t - 0.5) * 2.0)
		var height: float = (vertices[i].y + vertices[i + 1].y + vertices[i + 2].y) / 3.0
		# Subtle altitude strata; face colors remain flat.
		col = col.lerp(light, smoothstep(4800.0, 8800.0, height) * 0.12)
		for j in range(3):
			colors[i + j] = col
	return colors
