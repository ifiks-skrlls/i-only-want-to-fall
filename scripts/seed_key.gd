extends RefCounted
## Stable, non-overlapping key ranges; GDScript int is signed 64-bit.
const OFFSET: int = 1000000000
static func version_for(key: int) -> int:
	if key > 8 * OFFSET:
		return 101
	if key > 7 * OFFSET:
		return 100
	if key > 6 * OFFSET:
		return 90
	if key > 5 * OFFSET:
		return 82
	if key > 4 * OFFSET:
		return 81
	if key > 3 * OFFSET:
		return 8
	if key > 2 * OFFSET:
		return 7
	if key > OFFSET:
		return 5
	return 6

static func offset_for(version: int) -> int:
	match version:
		5: return OFFSET
		7: return 2 * OFFSET
		8: return 3 * OFFSET
		81: return 4 * OFFSET
		82: return 5 * OFFSET
		90: return 6 * OFFSET
		100: return 7 * OFFSET
		101: return 8 * OFFSET
	return 0

static func encode(seed_value: int, version: int) -> int:
	return seed_value + offset_for(version)

static func decode(key: int) -> int:
	return key - offset_for(version_for(key))

static func label_for(version: int) -> String:
	if version == 101:
		return "0.10.1"
	if version == 100:
		return "0.10.0"
	if version == 90:
		return "0.9.0"
	if version == 82:
		return "0.8.2"
	return "0.8.1" if version == 81 else "0.%d" % version
