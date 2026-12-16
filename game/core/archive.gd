extends RefCounted

## Data only. Region manifests and levels are the same on device and in tests.
const DECK_SIZE = 512
var regions: Array = []
var missions: Array = []


func _init() -> void:
	var files = _read("index")
	for r in files:
		add_pack(_read(r))


func add_pack(pack: Dictionary) -> void:
	# Expand optional site classes once. The shadow data is immutable in play.
	pack.terrain_types = pack.get("terrain_types", {})
	var levels: Array = pack.missions
	pack.erase("missions")
	pack.first = missions.size()
	pack.count = levels.size()
	regions.append(pack)
	for level in levels:
		level.region = pack
		level.number = missions.size()
		level.map_art = level.get("map_art", pack.art.get("map_prefix", "map_") + level.id)
		level.rules = pack.get("rules", {}).duplicate(true)
		level.rules.merge(level.get("overrides", {}), true)
		level.targets = level.get("targets", "T")
		# JSON stores numbers as floats. Variant membership in an Array
		# is type-sensitive, so normalise dispatch indices before use.
		level.urgent = level.urgent.map(func(x): return int(x))
		level.must = level.get("must", []).map(func(x): return int(x))
		for k in [
			"budget",
			"par",
			"moves",
			"cells",
			"retries",
			"limit",
			"packets",
			"gap",
			"need",
			"priority",
			"speed_par",
			"risk"
		]:
			level[k] = int(level[k])
		missions.append(level)


func _read(stem: String):
	return JSON.parse_string(FileAccess.get_file_as_string("res://campaign/" + stem + ".json"))


func default_seed(index: int) -> int:
	return 1481 + 3517 * index


func fresh_seed(except: int) -> int:
	var n := randi_range(0, DECK_SIZE - 1)
	if 3871 * n + 17 == except:
		n = (n + 1) % DECK_SIZE
	return 3871 * n + 17


func endless(index: int, shift_seed: int) -> Dictionary:
	# Cycle the tougher boards. Each shift gets new weather but still has
	# a tested plan. Carry points forward, never carry damage forward.
	var pool := range(5, missions.size())
	var pick: int = pool[(shift_seed + index * 3) % pool.size()]
	return shift_board(pick, index, shift_seed)


func shift_board(pick: int, index: int, shift_seed: int) -> Dictionary:
	var level: Dictionary = missions[pick].duplicate(true)
	level.id = "E" + str(index + 1)
	level.endless = index + 1
	level.shift_seed = shift_seed
	level.deal = (shift_seed + 178 * index) % DECK_SIZE * 3871 + 17
	level.title = "Shift %02d" % (index + 1)
	level.need = mini(int(level.packets) - 2, int(level.need) + mini(2, index / 3))
	return level
