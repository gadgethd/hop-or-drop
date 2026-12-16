extends SceneTree

const Archive = preload("res://core/archive.gd")
const Plans = preload("res://tests/plans.gd")


func _init():
	var db = Archive.new()
	var args = OS.get_cmdline_user_args()
	var index := int(args[0]) - 1
	var level: Dictionary = db.missions[index]
	var code := int(args[1]) if args.size() > 1 else db.default_seed(index)
	for route in args.slice(2) if args.size() > 2 else Plans.TACTICS[index]:
		var sim = Plans.play(level, code, route)
		if not sim:
			continue
		print(
			level.id,
			" / ",
			code,
			" / ",
			route,
			" at tick ",
			sim.tick,
			" → ",
			sim.delivered,
			" delivered, ",
			sim.urgent_done,
			" urgent. ",
			sim.reason
		)
		print("actions ", sim.orders)
		for e in sim.events:
			print(e.hit, "–", e.end, " ", e.kind, " ", e.at)
		for message in sim.logbook:
			if message.has("dropped"):
				print("  ", message.tick, " #", message.id, " ", message.reason)
		print("last ", sim.last_delivery)
	quit()
