extends SceneTree

const Archive = preload("res://core/archive.gd")
const Sim = preload("res://core/mesh.gd")
const Vault = preload("res://core/store.gd")
const Plans = preload("res://tests/plans.gd")
var db = Archive.new()
var failures := 0
var checked := 0


func check(value, explanation: String) -> void:
	checked += 1
	if not value:
		printerr("FAIL | " + explanation)
		failures += 1


func _init():
	_test_data()
	_test_sample()
	_test_graph()
	_test_scheduler()
	_test_interruptions()
	_test_replay()
	_test_storage()
	_test_final_call()
	_test_campaign()
	_test_mutants()
	print("SIM | %d checks, %d failures" % [checked, failures])
	quit(1 if failures else 0)


func fixture(edges: Array, extras := {}) -> Dictionary:
	var m = db.missions[0].duplicate(true)
	m.sites["C"] = ["Cottage", 440, 210, "roof"]
	m.sites["D"] = ["Bank", 335, 170, "roof"]
	m.merge(
		{
			"budget": 4,
			"packets": 2,
			"gap": 60,
			"need": 2,
			"priority": 0,
			"urgent": [],
			"limit": 4,
			"risk": 20,
			"edges": edges,
			"events": [],
			"par": 4
		},
		true
	)
	m.merge(extras, true)
	return m


func begin(m: Dictionary, build: String, engine = Sim):
	var s = engine.new(m, 55)
	for k in build:
		s.command("place", k)
	s.command("start")
	return s


func advance(s, to: int):
	while not s.over and s.tick < to and s.running:
		s.step()
	return s


func _test_data():
	check(db.regions.size() == 4 and db.missions.size() == 12, "four packs, twelve missions")
	for m in db.missions:
		var sim = Sim.new(m, db.default_seed(m.number))
		check(
			sim.risk <= m.risk and sim.events.size() == m.events.size(), m.id + " director cost and coverage"
		)
		check(
			m.priority <= m.urgent.size() and m.need <= m.packets and m.par <= m.budget, m.id + " thresholds"
		)
		for id in m.urgent:
			check(id is int and id >= 1 and id <= m.packets, m.id + " integer priority slots")
		for edge in m.edges:
			check(edge[0] in m.sites and edge[1] in m.sites and edge[0] != edge[1], m.id + " legal edge")
		for target in m.targets:
			check(target in sim.destinations, m.id + " town in dispatch plan")
		for site in m.get("loss_hints", {}):
			check(site in m.sites and m.loss_hints[site].length() <= 66, m.id + " short site hint")
		for spec in sim.events:
			for choice in spec.choices:
				for k in choice:
					check(k in m.sites and k not in sim.destinations + "S", m.id + " safe event mask")
			check(
				spec.hit >= 140 and spec.warn >= 40 and spec.hit - spec.warn >= 70, m.id + " response window"
			)
		for k in m.sites:
			var p = Vector2(m.sites[k][1], m.sites[k][2])
			for j in m.sites:
				if j == k:
					continue
				var q = Vector2(m.sites[j][1], m.sites[j][2])
				check(p.distance_to(q) >= 118, m.id + " separate pads " + k + j)
		# An unrelated mast on top of a line looks like a mandatory stop.
		# Test the short display, where the vertical clearance is smallest.
		for edge in m.edges:
			var a: Array = m.sites[edge[0]]
			var b: Array = m.sites[edge[1]]
			var start := Vector2(a[1], a[2] * .63)
			var end := Vector2(b[1], b[2] * .63)
			for k in m.sites:
				if k in edge:
					continue
				var at := Vector2(m.sites[k][1], m.sites[k][2] * .63)
				var separation := at.distance_to(Geometry2D.get_closest_point_to_segment(at, start, end))
				check(separation >= 50, m.id + " " + edge + " bypass visible past " + k)


func _test_sample():
	var file = ProjectSettings.globalize_path("res://") + "../docs/sample-region.json"
	var sample = JSON.parse_string(FileAccess.get_file_as_string(file))
	var scratch = Archive.new()
	scratch.add_pack(sample)
	var m = scratch.missions.back()
	var s = Sim.new(m, 99)
	check(m.map_art == "map_01" and m.region.id == "sample_fjord", "example pack accepts shared art")
	check(s.kind("A") == "tide" and s.kind("B") == "safe" and s.cost("B") == 2, "new terrain, roles and cost")
	check(s.links.S.B == 12 and s.links.B.T == 24, "level can override pack timing")
	s = begin(m, "B")
	advance(s, 12)
	check(s.queues.B[0].ready >= 21, "custom hand relay adds 7 ticks")
	check(Plans.play(m, 99, "AB").won, "sample pack is playable without campaign registration")


func _test_graph():
	var s = begin(fixture(["ST"]), "")
	advance(s, 10)
	check(s.delivered == 0 and s.flights.size() == 1, "single in flight at 1 second")
	s.step()
	check(s.delivered == 1 and s.learned.T == "", "single, no intermediate repeater")
	advance(s, 70)
	check(s.direct_count == 1 and s.won and s.last_delivery.ms == 1000, "direct zero entries")
	s = begin(fixture(["SA", "AB", "BT"]), "AB")
	advance(s, 52)
	check(s.delivered == 1 and s.learned.T == "AB" and s.transmissions == 3, "multihop trail")
	advance(s, 71)
	check(
		s.flights[0].left == "" and s.flights[0].b == "B",
		"direct consumes exactly one remaining prefix per step"
	)
	advance(s, 92)
	check(
		s.won and s.last_delivery.path == "AB" and s.last_delivery.ms == 3200, "direct two intervening relays"
	)
	s = begin(fixture(["SA", "AT", "SB", "BT"]), "AB")
	check(s.flights.size() == 2, "diamond flood must branch")
	advance(s, 60)
	check(s.delivered == 1 and s.flights.size() == 1 and s.flights[0].p.direct, "diamond learns one route")
	check(s.learned.T == "A" or s.learned.T == "B", "winning branch recorded")
	s = begin(fixture(["SA", "SB", "AC", "BC", "CD", "DT"]), "ABCD")
	advance(s, 60)
	check(s.duplicates >= 1 and s.delivered == 1, "duplicate suppressed at merge")
	s = begin(fixture(["SA", "AB", "BT"], {"limit": 1}), "AB")
	check(not s.running and not s.connected("T"), "limits exclude too-long detour")
	s = begin(fixture(["SA", "AB", "BT"], {"limit": 2}), "AB")
	check(s.running and s.connected("T"), "limits allow exact count")
	s = begin(fixture(["SA", "AB!", "BT"]), "AB")
	check(not s.connected("T") and s.links.A.size() == 1, "terrain blocks")
	s = begin(fixture(["SA", "AT~"]), "A")
	advance(s, 100)
	check(s.last_delivery.ms == 3300 and s.won, "weak leg has measurable time cost")
	var endpoints = fixture(["ST", "TU"], {"targets": "TU"})
	endpoints.sites.U = ["U", 0, 0, "town"]
	s = begin(endpoints, "")
	check(not s.connected("U"), "endpoints never forward")
	var dummy = Sim.new(db.missions[0], 105)
	check(
		dummy.command("place", "A") and dummy.command("undo") and dummy.available() == 2, "undo restores kit"
	)
	check(
		dummy.command("place", "A") and dummy.command("start") and dummy.command("move", "A", "B"),
		"legal live move"
	)
	check(
		dummy.moves == 1 and not dummy.command("move", "B", "T") and not dummy.command("undo"),
		"no move exploits"
	)
	check(
		not dummy.command("place", "T") and not dummy.command("lift", "B"),
		"immutable endpoints, no free live lift"
	)


func _test_scheduler():
	var m = fixture(
		["SA", "AT"],
		{
			"gap": 20,
			"packets": 6,
			"need": 3,
			"urgent": [3, 5],
			"priority": 2,
			"events": [[1.0, "ghost", "A", 19, 0, 1]]
		}
	)
	var s = begin(m, "A")
	advance(s, 112)
	check(s.delayed > 0 and s.urgent_done == 2, "priority can overtake backed-up regular mail")
	check(s.logbook[0].id == 3 and s.logbook[1].id == 5, "priority delivery order")
	check(s.congested > 0 and s.queues.A.size() <= 3, "bounded queue evicts or rejects under load")
	advance(s, 400)
	check(s.missed > 0, "ghost congestion can cause real loss")
	var clear = begin(m, "A")
	advance(clear, 28)
	check(clear.command("guard", "A") and clear.cells == 0, "filter payment")
	advance(clear, 270)
	check(clear.delivered == 6 and clear.won, "filter drains traffic")
	var threshold = fixture(["SA", "AT"], {"gap": 26, "packets": 3, "urgent": [1], "priority": 1, "need": 2})
	s = begin(threshold, "A")
	advance(s, 35)
	s.command("move", "A", "B")
	advance(s, 45)
	s.command("move", "B", "A")
	advance(s, 240)
	check(
		s.delivered == 2 and s.missed == 1 and s.won and s.medals() & 2 == 0,
		"exact threshold without perfect medal"
	)
	threshold.urgent = [2]
	s = begin(threshold, "A")
	advance(s, 35)
	s.command("move", "A", "B")
	advance(s, 45)
	s.command("move", "B", "A")
	advance(s, 240)
	check(not s.won and s.reason == "Priority calls lost", "priority independently required")


func _test_interruptions():
	var m = fixture(["SA", "AT", "SB~", "BT"], {"events": [[6.9, "cutter", "A", 9, 0, 5]]})
	var s = begin(m, "AB")
	advance(s, 61)
	check(s.flights.size() == 1 and s.flights[0].b == "A", "direct locked to known path")
	advance(s, 71)
	check(
		s.messages[0].held and not s.active("A") and s.active("B"),
		"targeted disruption stalls direct even with spare"
	)
	check(s.command("resend") and not s.messages[0].direct, "resend is a new flood")
	advance(s, 130)
	check(s.won and s.rescued == 1 and s.learned.T == "B", "rescue takes surviving branch")
	s = begin(m, "AB")
	advance(s, 46)
	check(s.command("guard", "A") and not s.command("guard", "A"), "one cell covers exactly one site")
	advance(s, 96)
	check(s.won and s.learned.T == "A" and s.rescued == 0, "shield prevents shutdown")
	s = begin(m, "A")
	advance(s, 160)
	check(s.active("A") and s.messages[0].held, "temporary shutdown recovers")
	advance(s, 210)
	check(s.over and not s.won and s.delivered == 1 and s.missed == 1, "loss on expiry")
	m.events = [[7.3, "squall", "A", 8, 0, 5]]
	s = begin(m, "A")
	advance(s, 82)
	check(s.won and not s.active("A"), "radio goes dark during final leg")
	m.events = [[7.3, "tide", "A", 8, 0, 5]]
	s = begin(m, "A")
	advance(s, 26)
	check(not s.command("guard", "A"), "a battery cannot stop the tide")
	m.events = [[6, "push", "AB", 12, 0, 5]]
	s = begin(m, "AB")
	advance(s, 60)
	check(
		not s.active("A") and not s.active("B") and s.command("guard", "B") and not s.active("A"),
		"push area, restore one"
	)
	m.sites.B[3] = "guest"
	m.events = [[6, "volunteer", "B", 8, 0, 5]]
	m.gap = 200
	s = begin(m, "A")
	check(not s.command("place", "B") and not s.active("B"), "guest cannot be bought")
	advance(s, 70)
	check(s.active("B"), "volunteer opens")
	advance(s, 141)
	check(not s.active("B"), "volunteer leaves")


func _test_replay():
	var m = db.missions[11]
	var a = begin(m, "ABDEF")
	var b = begin(m, "ABDEF")
	var c = Sim.new(m, 56)
	check(a.events == b.events and a.events != c.events, "event determinism and variety")
	for i in 736:
		a.step()
		if i % 7 == 0:
			Plans.act(a)
	var copy = JSON.parse_string(JSON.stringify(a.snapshot()))
	var restored = Sim.new(m, 55)
	check(restored.replay(copy), "session replays")
	check(
		a.tick == restored.tick and a.events == restored.events and a.logbook == restored.logbook,
		"identical live state"
	)
	check(
		a.queues == restored.queues and a.flights == restored.flights and a.messages == restored.messages,
		"packets frozen on resume"
	)
	check(
		not Sim.new(m, 55).replay({"tick": 1, "orders": [["bad", "guard", "", ""]]}),
		"malformed command rejected"
	)
	check(not Sim.new(m, 55).replay({"tick": 999999, "orders": []}), "absurd save time rejected")
	advance(a, 3000)
	advance(restored, 3000)
	check(a.score() == restored.score() and a.logbook == restored.logbook, "unchanged future after resume")


func _test_storage():
	var path = "user://qa-" + str(OS.get_process_id()) + ".json"
	var v = Vault.new(12, path)
	check(v.data.open == 0 and v.flush(), "fresh save")
	var s = Plans.play(db.missions[0], 1481, "A")
	v.finish(s, 0)
	v = Vault.new(12, path)
	check(v.data.open == 1 and v.data.medals.get("01", -1) == 7, "progress round trip")
	v.data.settings.music = 15
	v.flush()
	check(Vault.new(12, path).data.settings.music == 15, "independent settings persist")
	var f = FileAccess.open(path, FileAccess.WRITE)
	f.store_string("cut off in the middle")
	f.close()
	v = Vault.new(12, path)
	check(v.recovered and v.data.open == 1, "recover intact backup")
	f = FileAccess.open(path + ".bak", FileAccess.WRITE)
	f.store_string("invalid")
	f.close()
	v = Vault.new(12, path)
	check(v.recovered and v.data.open == 0, "safe defaults if both damaged")
	for suffix in ["", ".bak", ".new", ".bak.new"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))


func _test_final_call():
	# Both runs meet the two numeric quotas before the final dispatch.
	# Moving Ridge to Cottages mid-flight opens a route, but the direct
	# letter needs a fresh flood to use it.
	for resend in [false, true]:
		var s = Sim.new(db.missions[2], 8515)
		for key in "ABCD":
			s.command("place", key)
		s.command("start")
		check(advance(s, 160).command("guard", "B"), "guard the first Cutter")
		check(advance(s, 395).command("guard", "A"), "guard the first squall")
		advance(s, 1107)
		check(s.delivered == 19 and s.urgent_done == 4, "both Coastwatch quotas before final call")
		check(s.command("move", "B", "E"), "relocate the marked mast")
		advance(s, 1140)
		var last = s.rescue_choice()
		check(last.get("id") == 23 and last.held and s.connected("T"), "direct held above a live bypass")
		if resend:
			check(s.command("resend"), "flood over to Cottages")
			advance(s, 1300)
			check(s.won and s.delivered == 20 and s.tick == 1193, "late Coastwatch rescue")
		else:
			advance(s, 1300)
			check(s.over and not s.won and s.tick == 1246, "final call is compulsory")
			check("Ridge" in s.advice and "Resend" in s.advice, "explain the lost call")


func _test_campaign():
	var training = Plans.play(db.missions[0], 1481, "A", 0)
	check(
		training.won and training.delivered == 6 and training.medals() == 5,
		"missed guard teaches a replay, never blocks the tutorial"
	)
	check(Plans.play(db.missions[0], 1481, "A").medals() == 7, "a timely cell perfects the first shift")
	var late = Plans.play(db.missions[2], 8515, "ABCDE")
	late.total_delay = late.delivered * late.level.speed_par + 1
	check(
		late.mean_label() == "4.01s" and not (late.medals() & 1),
		"a missed fast medal never displays a passing time"
	)
	var sleeves = begin(db.missions[1], "ABC")
	check(sleeves.has_backup("A") and not sleeves.has_backup("C"), "Terrace is a single point of failure")
	var ignored = Plans.play(db.missions[1], 4998, "AC", 0)
	check(not ignored.won and ignored.last_loss_site == "C", "Terrace failure tracked with the dropped call")
	check(
		"Save a cell for Terrace" in ignored.advice and not "backup" in ignored.advice,
		"single crossing advice"
	)
	check(not begin(db.missions[6], "ABCDE").can_relocate(), "no false hint to move when all sites are full")
	var ridge = Plans.play(db.missions[2], 8515, "AB")
	check(
		ridge.won and ridge.last_delivery.id == 23 and not ridge.active("B"),
		"Coastwatch last leg past dark ridge"
	)
	var ghosts = Plans.play(db.missions[7], 212922, "ABCDE")
	check(ghosts.won and ghosts.delivered == 28, "Ghost Fleet seed 212922 backup saves all")
	check(not Plans.play(db.missions[7], 212922, "ABCD").won, "same seed, incomplete western branch fails")
	for m in db.missions:
		var code = db.default_seed(m.number)
		var s = Plans.play(m, code, Plans.TACTICS[m.number][0])
		check(s != null and s.over and s.tick < 2200, m.id + " bounded round")
		var retry = Plans.play(m, code, Plans.TACTICS[m.number][0])
		check(s.logbook == retry.logbook and s.orders == retry.orders, m.id + " repeatable game")
	var finale = Plans.play(db.missions[11], db.default_seed(11), "ABDEF")
	check(finale.won and finale.arrived.size() == 3, "all finale flags")
	var shifts = {}
	for i in 7:
		var shift = db.endless(i, 31)
		shifts[shift.number] = true
		check(shift.deal == db.endless(i, 31).deal, "endless deals repeat")
	check(shifts.size() == 7, "endless rotates all late missions")


func _test_mutants():
	# Compile isolated in-memory changes. The ordinary known-answer checks
	# above would be meaningless if these intentionally bad variants passed.
	var broken = GDScript.new()
	broken.source_code = FileAccess.get_file_as_string("res://core/mesh.gd").replace(
		"if k in p.seen:", "if false:"
	)
	check(broken.reload() == OK, "compile duplicate mutant")
	var s = begin(fixture(["SA", "SB", "AC", "BC", "CD", "DT"]), "ABCD", broken)
	advance(s, 60)
	check(s.duplicates == 0 and s.transmissions > 6, "mutation kills duplicate suppression")
	var wrong = GDScript.new()
	wrong.source_code = FileAccess.get_file_as_string("res://core/mesh.gd").replace(
		'if not edge.ends_with("!"):', "if true:"
	)
	check(wrong.reload() == OK, "compile terrain mutant")
	var bad = begin(fixture(["SA", "AB!", "BT"]), "AB", wrong)
	check(bad.connected("T"), "blocked terrain assertion rejects faulty variant")
