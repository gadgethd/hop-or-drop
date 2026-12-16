extends SceneTree

## Enumerate the affordable static builds for the default 12 shifts.
## No moves, clairvoyant target lists or hidden charges. A tactical win may
## still exist when one of these simple strategies fails.
const Archive = preload("res://core/archive.gd")
const Plans = preload("res://tests/plans.gd")
const Sim = preload("res://core/mesh.gd")


func _init():
	var db = Archive.new()
	var failures = 0
	var builds = 0
	var victories = 0
	var hands_off = 0
	for level in db.missions:
		var seed_code = db.default_seed(level.number)
		var sketch = Sim.new(level, seed_code)
		var keys = ""
		for k in sketch.sites:
			if sketch.kind(k) not in ["town", "source", "guest"]:
				keys += k
		var attempts = 0
		var strategies = 0
		var idle = 0
		var available = 0
		var examples = ["", "", ""]
		var perfect = ""
		var fast = INF
		for mask in range(1, 1 << keys.length()):
			var build = ""
			for i in keys.length():
				if mask & (1 << i):
					build += keys[i]
			if sketch.spend(build) > level.budget:
				continue
			var watch = Plans.play(level, seed_code, build, 0)
			if watch == null:
				continue
			attempts += 1
			idle += int(watch.won)
			var won = false
			for policy in [0, 1, 2]:
				var s = watch if policy == 0 else Plans.play(level, seed_code, build, policy)
				if not s.won:
					continue
				won = true
				available |= s.medals()
				var name = build + "/" + str(policy)
				for j in 3:
					if s.medals() & (1 << j) and not examples[j]:
						examples[j] = name
				if s.medals() == 7 and float(s.total_delay) / s.delivered < fast:
					fast = float(s.total_delay) / s.delivered
					perfect = name
			strategies += int(won)
		print(
			level.id,
			" | won ",
			strategies,
			"/",
			attempts,
			" idle ",
			idle,
			" | medals ",
			available,
			" ",
			examples,
			" best ",
			perfect
		)
		if available != 7 or strategies < 2:
			failures += 1
		builds += attempts
		victories += strategies
		hands_off += idle
	print("MEDALS ", builds, " builds, ", victories, " winnable by tested policies, ", hands_off, " idle")
	print("MEDALS failures ", failures)
	quit(1 if failures else 0)
