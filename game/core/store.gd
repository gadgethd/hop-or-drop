extends RefCounted

## A complete, checksummed generation is flushed before atomic replacement.
## A malformed primary never displaces a known-good backup.
const VERSION = 1
const OPTIONS = {
	"music": 65, "effects": 85, "ambient": 55, "mute": false, "motion": true, "haptic": true, "fps": 60
}
var path: String
var data: Dictionary
var count: int
var recovered := false


func _init(missions: int, filename := "user://operator.json") -> void:
	path = filename
	count = missions
	data = _read(filename)
	if data.is_empty():
		recovered = FileAccess.file_exists(filename) or FileAccess.file_exists(filename + ".bak")
		data = _read(filename + ".bak")
	if data.is_empty():
		data = defaults()


func defaults() -> Dictionary:
	return {
		"version": VERSION,
		"settings": OPTIONS.duplicate(),
		"open": 0,
		"wins": {},
		"medals": {},
		"best": 0,
		"best_seed": -1,
		"longest": 0,
		"session": {},
		"last": 0
	}


func _number(x) -> bool:
	return typeof(x) in [TYPE_INT, TYPE_FLOAT] and is_finite(x) and x == floor(x)


func _read(file: String) -> Dictionary:
	if not FileAccess.file_exists(file):
		return {}
	var f := FileAccess.open(file, FileAccess.READ)
	if not f or f.get_length() > 512000:
		return {}
	var checksum := f.get_line()
	var raw := f.get_buffer(f.get_length() - f.get_position()).get_string_from_utf8()
	f.close()
	if checksum != raw.sha256_text():
		return {}
	var json := JSON.new()
	if json.parse(raw) != OK or not json.data is Dictionary:
		return {}
	var d: Dictionary = json.data
	if d.get("version") != VERSION:
		return {}
	# Accept early v1 saves from before the Endless record panel was added.
	d.best_seed = d.get("best_seed", -1)
	d.longest = d.get("longest", 0)
	if not _number(d.best_seed) or d.best_seed < -1 or d.best_seed >= 512:
		return {}
	if not _number(d.longest) or d.longest < 0:
		return {}
	d.best_seed = int(d.best_seed)
	d.longest = int(d.longest)
	for k in ["last", "open", "best"]:
		if not _number(d.get(k)) or d[k] < 0 or (k != "best" and d[k] >= count):
			return {}
		d[k] = int(d[k])
	for k in ["medals", "wins", "session", "settings"]:
		if not d.get(k) is Dictionary:
			return {}
	for k in d.medals:
		if not _number(d.medals[k]) or d.medals[k] < 0 or d.medals[k] > 7:
			return {}
		d.medals[k] = int(d.medals[k])
	for k in d.wins:
		if not _number(d.wins[k]) or d.wins[k] < 1:
			return {}
		d.wins[k] = int(d.wins[k])
	for k in OPTIONS:
		var v = d.settings.get(k)
		if OPTIONS[k] is bool:
			if not v is bool:
				return {}
		elif not _number(v) or v < 0 or v > 100 or (k == "fps" and v not in [30.0, 60.0, 30, 60]):
			return {}
		else:
			d.settings[k] = int(v)
	if not d.session.is_empty():
		for k in ["code", "number", "tick", "shift", "series", "bank"]:
			if not _number(d.session.get(k)) or d.session[k] < 0 or d.session[k] > 2147483647:
				d.session = {}
				break
			d.session[k] = int(d.session[k])
		if not d.session.is_empty() and (d.session.number >= count or not d.session.get("orders") is Array):
			d.session = {}
	return d


func flush() -> bool:
	var text := JSON.stringify(data)
	var f := FileAccess.open(path + ".new", FileAccess.WRITE)
	if not f:
		return false
	f.store_line(text.sha256_text())
	f.store_string(text)
	f.flush()
	var ok := f.get_error() == OK
	f.close()
	if not ok:
		return false
	var abs_path := ProjectSettings.globalize_path(path)
	if not _read(path).is_empty():
		if DirAccess.copy_absolute(abs_path, abs_path + ".bak.new") != OK:
			return false
		if DirAccess.rename_absolute(abs_path + ".bak.new", abs_path + ".bak") != OK:
			return false
	return DirAccess.rename_absolute(abs_path + ".new", abs_path) == OK


func suspend(sim, bank: int) -> void:
	data.session = sim.snapshot()
	data.session.shift = int(sim.level.get("endless", 0))
	data.session.series = int(sim.level.get("shift_seed", 0))
	data.session.bank = bank
	flush()


func finish(sim, bank: int) -> void:
	data.session = {}
	if sim.level.has("endless"):
		if bank + sim.score() > data.best:
			data.best = bank + sim.score()
			data.best_seed = sim.level.shift_seed
		var complete := int(sim.level.endless) - (0 if sim.won else 1)
		data.longest = maxi(data.longest, complete)
	elif sim.won:
		var k: String = sim.level.id
		data.wins[k] = data.wins.get(k, 0) + 1
		data.medals[k] = data.medals.get(k, 0) | sim.medals()
		data.open = maxi(data.open, mini(sim.level.number + 1, count - 1))
		data.last = data.open
	flush()
