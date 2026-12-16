extends SceneTree

const Archive = preload("res://core/archive.gd")
const Plans = preload("res://tests/plans.gd")


func _init():
	var db = Archive.new()
	var args = OS.get_cmdline_user_args()
	var iterations = int(args[0]) if args.size() else 1
	var endless := args.size() > 1 and args[1] == "endless"
	var failed := 0
	var tested := 0
	for base in db.missions:
		if endless and base.number < 5:
			continue
		var m = db.shift_board(base.number, 6, 0) if endless else base
		var tag: String = base.id + (" shift" if endless else "")
		var routes = Plans.TACTICS[m.number]
		var wins := 0
		var unassisted := 0
		var least := 999
		var most := -1
		var min_code := -1
		var max_code := -1
		var stats := []
		for route in routes:
			var sim = Plans.play(m, db.default_seed(m.number), route)
			if sim == null:
				stats.append(route + " invalid")
				continue
			var idle = Plans.play(m, db.default_seed(m.number), route, 0)
			unassisted += int(idle.won)
			wins += int(sim.won)
			stats.append(
				(
					"%s %d/%d %s medal%d idle%d%s"
					% [
						route,
						sim.delivered,
						sim.urgent_done,
						"W" if sim.won else "L",
						sim.medals(),
						idle.delivered,
						"+" if idle.won else "-"
					]
				)
			)
		if wins < (1 if endless else 2):
			failed += 1
		print(tag, " | ", " | ".join(stats))
		if iterations < 2:
			continue
		var spent := {}
		var max_flights := 0
		var failures := 0
		for i in iterations:
			var code: int = 3871 * i + 17
			tested += 1
			var result = null
			for r in routes:
				result = Plans.play(m, code, r)
				if result and result.won:
					break
			if not result or not result.won:
				failures += 1
				if failures < 6:
					print("! Failed ", tag, " seed ", code)
				continue
			spent[result.risk] = true
			var severity: int = result.missed * 10 + m.cells - result.cells + result.redirects
			if severity < least:
				least = severity
				min_code = code
			if severity > most:
				most = severity
				max_code = code
			max_flights = maxi(max_flights, result.max_flights)
			if result.tick >= 4000 or result.risk > m.risk or result.max_flights > 64:
				failed += 1
			for e in result.events:
				if e.hit - e.warn < 70 or e.hit < 140 or e.warn < 30:
					failed += 1
		failed += failures
		print(
			"  legal wins ",
			iterations - failures,
			"/",
			iterations,
			" | risk ",
			spent.keys(),
			" | easiest ",
			min_code,
			" (",
			least,
			") hardest ",
			max_code,
			" (",
			most,
			") | peak flights ",
			max_flights
		)
	print("SWEEP failures ", failed, " / ", tested, " board-deal pairs")
	quit(1 if failed else 0)
