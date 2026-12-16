extends RefCounted

## One discrete simulation step is 100 ms of game time. No engine timers,
## wall clock, drawing, physics, filesystem access or global randomness here.
const Director = preload("res://core/director.gd")
const STEP = 0.1
const TTL = 146
const QUEUE_MAX = 3
const DEAD = ["squall", "fault", "tide", "cutter", "push"]
var level: Dictionary
var seed_code: int
var tick := 0
var running := false
var over := false
var won := false
var reason := ""
var advice := ""
var events: Array = []
var risk := 0
var sites: Dictionary
var terrain: Dictionary = {}
var links: Dictionary = {}
var destinations := ""
var built := ""
var peak_spend := 0
var moves := 0
var cells := 0
var retries := 0
var guards := {}
var history := []
var orders := []
var learned := {}  # Winning relay string, by destination. No endpoints.
var messages := []
var flights := []
var queues := {}
var next_free := {}
var sent := 0
var delivered := 0
var arrived := {}
var urgent_done := 0
var missed := 0
var duplicates := 0
var redirects := 0
var delayed := 0
var congested := 0
var rescued := 0
var total_delay := 0
var direct_count := 0
var transmissions := 0
var last_loss := ""
var last_loss_site := ""
var last_delivery := {}
var logbook := []
var cues := []
var max_flights := 0


func _init(mission: Dictionary, code: int) -> void:
	level = mission
	seed_code = code
	sites = level.sites
	moves = int(level.moves)
	cells = int(level.cells)
	retries = int(level.retries)
	for k in sites:
		terrain[k] = level.region.terrain_types.get(sites[k][3], {})
		links[k] = {}
		queues[k] = []
		next_free[k] = 0
		if kind(k) == "town":
			destinations += k
			arrived[k] = 0
	for edge in level.edges:
		if not edge.ends_with("!"):
			var delay := (
				int(level.rules.get("weak_ticks", 23))
				if edge.ends_with("~")
				else int(level.rules.get("clear_ticks", 11))
			)
			links[edge[0]][edge[1]] = delay
			links[edge[1]][edge[0]] = delay
	var director = Director.new()
	events = director.make(level, seed_code)
	risk = director.spent


func cue(what: String, at := "", value := 0, detail := "") -> void:
	if cues.size() >= 48:
		cues.pop_front()
	cues.append([what, at, value, detail])


func kind(key: String) -> String:
	return terrain[key].get("kind", sites[key][3])


func label(key: String) -> String:
	return sites[key][0]


func cost(key: String) -> int:
	return int(terrain[key].get("cost", 2 if kind(key) == "peak" else 1))


func spend(placement := built) -> int:
	var n := 0
	for key in placement:
		n += cost(key)
	return n


func available() -> int:
	return int(level.budget) - spend()


func has_node(key: String) -> bool:
	if key in built or key in destinations or key == "S":
		return true
	if kind(key) == "guest":
		for e in events:
			if e.kind == "volunteer" and key in e.at and tick >= e.hit and tick < e.end:
				return true
	return false


func guarded(key: String) -> bool:
	return tick < guards.get(key, 0)


func hazard(key: String, include_warnings := false) -> Dictionary:
	var answer := {}
	for e in events:
		if not e.locked or e.kind == "volunteer" or tick >= e.end or key not in e.at:
			continue
		if e.kind != "tide" and guarded(key):
			continue
		if tick >= e.hit:
			if e.kind in DEAD:
				return e
			answer = e
		elif include_warnings and answer.is_empty():
			answer = e
	return answer


func active(key: String) -> bool:
	return has_node(key) and not hazard(key).get("kind", "") in DEAD


func is_open(path: String) -> bool:
	for i in path.length():
		if not active(path[i]):
			return false
		if i > 0 and not links[path[i - 1]].has(path[i]):
			return false
	return true


func connected(target: String, avoid := "") -> bool:
	# Preview / launch check only. A flood never reads this search result.
	var frontier := "S"
	var seen := "S"
	for hop in int(level.limit) + 1:
		var following := ""
		for key in frontier:
			for other in links[key]:
				if other == target:
					return true
				if other in seen or other in destinations or other in avoid or not active(other):
					continue
				seen += other
				following += other
		frontier = following
	return false


func has_backup(area: String) -> bool:
	var avoid := ""
	for k in area:
		if not guarded(k) or kind(k) == "tide":
			avoid += k
	for town in destinations:
		if not connected(town, avoid):
			return false
	return true


func can_relocate() -> bool:
	if moves <= 0:
		return false
	var biggest := available()
	for key in built:
		biggest = maxi(biggest, available() + cost(key))
	for key in sites:
		if key not in built and kind(key) not in ["town", "source", "guest"] and cost(key) <= biggest:
			return true
	return false


func reachable() -> String:
	var result := ""
	for key in destinations:
		if connected(key):
			result += key
	return result


func command(action: String, key := "", dest := "") -> bool:
	if over:
		return false
	var allowed := false
	match action:
		"place", "move", "lift":
			allowed = _edit(action, key, dest)
		"undo":
			if not running and history.size() > 0:
				built = history.pop_back()
				cue("undo")
				allowed = true
		"start":
			if not running and not reachable().is_empty():
				running = true
				peak_spend = spend()
				history.clear()
				_schedule()
				_dispatch()
				_depart()
				allowed = true
		"guard":
			if running and key.length() == 1 and key in built and cells > 0 and not guarded(key):
				var e := hazard(key, true)
				if not e.is_empty() and e.kind != "tide":
					guards[key] = maxi(e.end + 15, tick + int(level.rules.get("guard_ticks", 210)))
					cells -= 1
					cue("filter" if e.kind in Director.NOISE else "guard", key)
					allowed = true
		"resend":
			if running and retries > 0:
				var packet := rescue_choice()
				if not packet.is_empty():
					retries -= 1
					redirects += 1
					_clear_copies(packet.id)
					packet.attempt += 1
					packet.expires = maxi(tick + 108, packet.expires)
					learned.erase(packet.to)
					_inject(packet)
					_depart()
					cue("resend", "S", packet.id)
					allowed = true
	if allowed:
		if action == "start":
			orders.clear()
			for k in built:
				orders.append([0, "place", k, ""])
		orders.append([tick, action, key, dest])
	return allowed


func _edit(action: String, key: String, dest: String) -> bool:
	if key.is_empty() or not sites.has(key):
		return false
	if running and moves <= 0:
		return false
	var edited := built
	if action == "move" or action == "lift":
		if key not in built or (running and action == "lift"):
			return false
		edited = edited.replace(key, "")
	if action != "lift":
		var new_site := dest if action == "move" else key
		if not sites.has(new_site) or new_site in built or kind(new_site) in ["source", "town", "guest"]:
			return false
		edited += new_site
	if spend(edited) > level.budget:
		return false
	if running:
		moves -= 1
		peak_spend = maxi(peak_spend, spend(edited))
	else:
		if history.size() == 80:
			history.pop_front()
		history.append(built)
	built = edited
	cue("undo" if action == "lift" else "place", dest if action == "move" else key)
	return true


func rescue_choice() -> Dictionary:
	var best := {}
	var score := -1
	for p in messages:
		var s := int(p.held) * 4 + int(p.urgent) * 2 + int(p.id in level.must)
		if s > score and (p.held or p.direct or p.cause != ""):
			best = p
			score = s
	return best


func step() -> void:
	if not running or over:
		return
	tick += 1
	_schedule()
	if sent < level.packets and tick >= sent * level.gap:
		_dispatch()
	_receive()
	_depart()
	_expire()
	_assess()


func _schedule() -> void:
	for e in events:
		if tick == e.warn:
			Director.lock_target(e, built)
			cue("mark", e.at, 0, e.kind)
		if tick == e.hit:
			var affected := ""
			for k in e.at:
				if has_node(k) and (not guarded(k) or e.kind == "tide"):
					affected += k
				if e.kind in Director.NOISE:
					next_free[k] = tick
			if e.kind == "volunteer":
				cue("online", e.at)
			elif not affected.is_empty():
				cue("down" if e.kind in DEAD else "jam", affected, 0, e.kind)
			elif not built.is_empty():
				cue("evaded", e.at)
		if tick == e.end:
			if e.kind != "volunteer":
				for k in e.at:
					if active(k):
						cue("online", k)
			else:
				cue("departed", e.at)


func target_of(id: int) -> String:
	return level.targets[(id - 1) % level.targets.length()]


func _dispatch() -> void:
	sent += 1
	var p := {
		"id": sent,
		"to": target_of(sent),
		"born": tick,
		"expires": tick + TTL,
		"urgent": sent in level.urgent,
		"attempt": 0,
		"held": false,
		"cause": "",
		"direct": false
	}
	messages.append(p)
	_inject(p)


func _inject(p: Dictionary) -> void:
	p.seen = "S"
	p.held = false
	_cause(p, "", "")
	var route: String = learned.get(p.to, "")
	p.direct = learned.has(p.to) and is_open("S" + route + p.to)
	if p.direct:
		direct_count += 1
	cue("send", "S", p.id, "direct" if p.direct else "flood")
	_queue(p, "S", "", route if p.direct else "", tick)


func _cause(p: Dictionary, site: String, detail: String) -> void:
	# Keep the synthetic site ID alongside its readable name. A later
	# result should not have to infer a failed relay from translated text.
	p.cause_site = site
	p.cause = detail


func _queue(p: Dictionary, at: String, trail: String, remaining: String, ready: int) -> void:
	var q: Array = queues[at]
	var priority := 0 if p.urgent else 2
	if not p.direct:
		priority += 1
	if q.size() >= QUEUE_MAX:
		var worst := -1
		for i in q.size():
			if q[i].rank > priority and (worst < 0 or q[i].rank >= q[worst].rank):
				worst = i
		congested += 1
		if worst < 0:
			_cause(p, at, label(at) + " queue filled")
			return
		_cause(q[worst].p, at, label(at) + " queue filled")
		q.remove_at(worst)
	q.append({"p": p, "path": trail, "left": remaining, "ready": ready, "rank": priority})


func _depart() -> void:
	for k in queues:
		var q: Array = queues[k]
		if q.is_empty():
			continue
		var incident: String = hazard(k).get("kind", "")
		if not has_node(k) or incident in DEAD:
			for job in q:
				_cause(job.p, k, _blocked(k))
			q.clear()
			continue
		var selected := -1
		for i in q.size():
			if q[i].ready > tick:
				continue
			var item: Dictionary = q[i]
			if incident in Director.NOISE and not item.p.urgent:
				if item.p.cause.is_empty():
					delayed += 1
					_cause(item.p, k, label(k) + " clogged")
					cue("busy", k)
				if incident == "ghost" or tick % 83 != 0:
					continue
			if tick < next_free[k]:
				continue
			if selected < 0 or q[selected].rank > item.rank:
				selected = i
		if selected < 0:
			continue
		var job: Dictionary = q.pop_at(selected)
		var p: Dictionary = job.p
		next_free[k] = tick + (18 if incident in Director.NOISE else (3 if p.direct else 5))
		transmissions += 1
		var following: String = job.left if p.direct else ""
		var next: String = (following[0] if not following.is_empty() else p.to) if p.direct else ""
		if p.direct and (not links[k].has(next) or not active(next)):
			_cause(p, next, _blocked(next))
			continue
		# Every permitted neighbour can independently hear a flood. Suppress
		# the immediate echo back along this copy's trail, not other branches.
		for neighbour in links[k]:
			if neighbour == "S" or (neighbour in destinations and neighbour != p.to):
				continue
			if p.direct and neighbour != next:
				continue
			if not active(neighbour):
				if neighbour in built and p.cause == "":
					_cause(p, neighbour, _blocked(neighbour))
				continue
			if neighbour in job.path:
				continue
			if neighbour != p.to and job.path.length() >= level.limit:
				_cause(p, "", "Relay limit reached")
				continue
			var duration: int = links[k][neighbour] - int(p.direct)
			if links[k][neighbour] == int(level.rules.get("weak_ticks", 23)):
				cue("weak", k)
			flights.append(
				{
					"p": p,
					"a": k,
					"b": neighbour,
					"leave": tick,
					"arrive": tick + duration,
					"path": job.path,
					"left": following.substr(1) if not following.is_empty() else ""
				}
			)
	max_flights = maxi(max_flights, flights.size())


func _blocked(key: String) -> String:
	var issue = hazard(key).get("kind", "")
	if issue == "":
		return label(key) + " went offline"
	return Director.NAMES[issue] + " at " + label(key)


func _receive() -> void:
	var due := []
	var keep := []
	for f in flights:
		if tick >= f.arrive:
			due.append(f)
		else:
			keep.append(f)
	flights = keep
	for f in due:
		var p: Dictionary = f.p
		var k: String = f.b
		if k in p.seen:
			duplicates += 1
			continue
		if p.get("done", false):
			continue
		# A relay that fails after sending cannot recall a packet already in flight.
		if not active(k):
			_cause(p, k, _blocked(k))
			continue
		p.seen += k
		if k == p.to:
			_deliver(p, f.path)
		else:
			cue("hop", k, f.path.length() + 1, "priority" if p.urgent else "")
			var turn: int = 1 if p.direct else 2 + ((p.id + k.unicode_at(0) + seed_code) % 3)
			turn += int(terrain[k].get("extra_turn_ticks", 0))
			_queue(p, k, f.path + k, f.left, tick + turn)


func _clear_copies(id: int) -> void:
	for i in range(flights.size() - 1, -1, -1):
		if flights[i].p.id == id:
			flights.remove_at(i)
	for q in queues.values():
		for i in range(q.size() - 1, -1, -1):
			if q[i].p.id == id:
				q.remove_at(i)


func _deliver(p: Dictionary, trail: String) -> void:
	p.done = true
	delivered += 1
	urgent_done += int(p.urgent)
	arrived[p.to] += 1
	total_delay += tick - p.born
	learned[p.to] = trail
	var save: bool = p.attempt > 0 or (p.urgent and tick - p.born >= 86)
	if save:
		rescued += 1
	last_delivery = {
		"id": p.id,
		"tick": tick,
		"ms": (tick - p.born) * 100,
		"path": trail,
		"to": p.to,
		"direct": p.direct,
		"priority": p.urgent,
		"saved": save
	}
	logbook.append(last_delivery)
	_clear_copies(p.id)
	messages.erase(p)
	cue("rescue" if save or p.id in level.must else "deliver", p.to, p.id, "priority" if p.urgent else "")


func _moving(id: int) -> bool:
	for f in flights:
		if f.p.id == id:
			return true
	for q in queues.values():
		for item in q:
			if item.p.id == id:
				return true
	return false


func _expire() -> void:
	for p in messages.duplicate():
		if not p.held and not _moving(p.id):
			if p.cause == "":
				_explain_gap(p)
			p.held = true
			if p.direct:
				learned.erase(p.to)
			cue("held", p.to, p.id, p.cause)
		if tick >= p.expires:
			missed += 1
			last_loss = p.cause if p.cause != "" else "Link too slow"
			last_loss_site = p.get("cause_site", "")
			logbook.append(
				{
					"id": p.id,
					"tick": tick,
					"dropped": true,
					"reason": last_loss,
					"to": p.to,
					"priority": p.urgent
				}
			)
			cue("lost", p.to, p.id, last_loss)
			_clear_copies(p.id)
			messages.erase(p)
			if p.id in level.must:
				_finish(
					false,
					"Coastwatch went silent",
					last_loss + ". Resend the final call on the sheltered line."
				)
				return


func _explain_gap(p: Dictionary) -> void:
	for k in built:
		if not active(k):
			_cause(p, k, _blocked(k))
			return
	_cause(p, "", "No link to " + label(p.to))


func _assess() -> void:
	if over:
		return
	var remaining: int = level.packets - sent + messages.size()
	var urgent_left := 0
	for id in level.urgent:
		if id > sent:
			urgent_left += 1
	for p in messages:
		urgent_left += int(p.urgent)
	if delivered + remaining < level.need:
		_finish(false, "Too many drops", _tip())
	elif urgent_done + urgent_left < level.priority:
		_finish(false, "Priority calls lost", _tip())
	elif remaining == 0:
		for k in destinations:
			if arrived[k] == 0:
				_finish(
					false, label(k) + " was isolated", "Reach every flag. Move a relay before the next call."
				)
				return
		_finish(true, "All stations heard", level.success)


func _tip() -> String:
	var hints: Dictionary = level.get("loss_hints", {})
	if hints.has(last_loss_site):
		return last_loss + ". " + hints[last_loss_site]
	if last_loss == "Relay limit reached":
		return "Relay limit reached. Try a shorter path with fewer masts."
	if "clogged" in last_loss or "queue" in last_loss:
		return last_loss + ". Filter early or give the next flood another way out."
	if "tide" in last_loss.to_lower():
		return last_loss + ". Use the inland route until the water falls."
	if "No link" in last_loss:
		return last_loss + ". Join the gaps before launching the next shift."
	return last_loss + ". Save a cell for the warning. Resend once the route is live."


func _finish(success: bool, why: String, note: String) -> void:
	won = success
	running = false
	over = true
	reason = why
	advice = note
	cue("win" if won else "loss")


func mean_label() -> String:
	if not delivered:
		return "—"
	# Round upwards to hundredths so a just-missed medal never reads as earned.
	return "%.2fs" % (ceili(total_delay * 10.0 / delivered) * .01)


func medals() -> int:
	if not won:
		return 0
	var bits := 0
	if total_delay <= level.speed_par * delivered:
		bits |= 1
	if missed == 0:
		bits |= 2
	if peak_spend <= level.par:
		bits |= 4
	return bits


func score() -> int:
	# Unspent supplies are a completion bonus. The next shift opens with
	# exactly the previous total and deploying a guard never costs live points.
	var bonus := 250 + (cells + retries) * 15 if won else 0
	return delivered * 100 + urgent_done * 50 + rescued * 25 + bonus


func snapshot() -> Dictionary:
	return {"tick": tick, "code": seed_code, "number": level.number, "orders": orders.duplicate(true)}


func replay(data: Dictionary) -> bool:
	# Local saves store decisions, not a mutable graph with inter-object references.
	if not data.get("orders") is Array or typeof(data.get("tick")) not in [TYPE_INT, TYPE_FLOAT]:
		return false
	if int(data.tick) > 5000 or int(data.tick) < 0 or data.orders.size() > 4096:
		return false
	for op in data.orders:
		if (
			not op is Array
			or op.size() != 4
			or not op[1] is String
			or not op[2] is String
			or not op[3] is String
		):
			return false
		if typeof(op[0]) not in [TYPE_INT, TYPE_FLOAT] or op[0] < tick or op[0] > data.tick:
			return false
		while tick < op[0]:
			if not running:
				return false
			step()
		if not command(op[1], op[2], op[3]):
			return false
	while tick < data.tick:
		if not running:
			return false
		step()
	cues.clear()
	return not over
