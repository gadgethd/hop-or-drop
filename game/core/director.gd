extends RefCounted

## Draw once at setup. Only the choice among legal target sites depends on
## the board, and that decision is locked at warning time.
const COST = {
	"squall": 1, "fault": 1, "tide": 2, "festival": 2, "cutter": 2, "ghost": 2, "push": 3, "volunteer": 0
}
const ENEMY = ["cutter", "ghost", "push"]
const NOISE = ["festival", "ghost"]
const NAMES = {
	"squall": "Squall",
	"fault": "Power fault",
	"tide": "High tide",
	"festival": "Festival",
	"cutter": "Cutter",
	"ghost": "Ghost traffic",
	"push": "Blackout push",
	"volunteer": "Volunteer"
}
const TAUNTS = {
	"cutter":
	["Nice view. Shame about the signal.", "One less light on the hill.", "How long can you hold that roof?"],
	"ghost": ["Which voice is real?", "Hear that? A thousand of me.", "Try to find the real call."],
	"push": ["One tower. Mine.", "Your valley goes quiet now.", "There’s only room for my signal."]
}
var spent := 0
var state := 1


func roll(bound: int) -> int:
	state = (state * 1103515245 + 12345) & 0x7fffffff
	return (state >> 8) % maxi(1, bound)


func _pick(options: PackedStringArray, weights: Dictionary) -> String:
	var total := 0
	for opt in options:
		total += int(weights.get(opt, 1))
	var value := roll(total)
	for opt in options:
		value -= int(weights.get(opt, 1))
		if value < 0:
			return opt
	return options[0]


func make(level: Dictionary, code: int) -> Array:
	state = code
	spent = 0
	var events := []
	for spec in level.events:
		var kind := _pick(spec[1].split("|"), level.region.weights)
		var price: int = COST[kind]
		if spent + price > level.risk:
			continue
		spent += price
		var targets: PackedStringArray = spec[2].split("|")
		var order: Array = []
		var start := roll(targets.size())
		for i in targets.size():
			order.append(targets[(start + i) % targets.size()])
		var offset := int(spec[4]) * 10 if spec.size() > 4 else 0
		var hit := int(round(spec[0] * 10)) + roll(offset * 2 + 1) - offset
		var lead := int(spec[5]) * 10 if spec.size() > 5 else (90 if kind in ENEMY else 80)
		var variation := (roll(5) - 2) * 10 if offset else 0
		var span := maxi(60, int(spec[3]) * 10 + variation)
		var line := ""
		if kind in ENEMY:
			line = TAUNTS[kind][roll(TAUNTS[kind].size())]
		events.append(
			{
				"kind": kind,
				"warn": maxi(0, hit - lead),
				"hit": hit,
				"end": hit + span,
				"choices": order,
				"at": order[0],
				"line": line,
				"locked": false
			}
		)
	events.sort_custom(func(a, b): return a.hit < b.hit)
	return events


static func lock_target(event: Dictionary, built: String) -> void:
	event.locked = true
	if event.kind in ["cutter", "ghost", "festival", "fault"]:
		for choice in event.choices:
			if choice in built:
				event.at = choice
				break
