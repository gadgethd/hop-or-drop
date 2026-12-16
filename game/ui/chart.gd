extends "res://ui/ink.gd"

const Director = preload("res://core/director.gd")
var sim
var overlay := false
var terrain: Texture2D
var map_number := -1
var zoom := 1.0
var pan := Vector2.ZERO
var centres := {}
var scale_xy := Vector2.ONE
var clock := 0.0
var motion := true
var reserved: Array[Rect2] = []


func bind(run) -> void:
	sim = run
	if map_number != sim.level.number:
		map_number = sim.level.number
		terrain = load("res://art/" + sim.level.map_art + ".png")
	fit()


func fit() -> void:
	pan = Vector2.ZERO
	zoom = 1.0
	_update_coords()


func pinch(amount: float, origin: Vector2, target: Vector2) -> void:
	var old := zoom
	zoom = clampf(zoom * amount, 1.0, 2.35)
	pan = target - size * .5 - (origin - size * .5 - pan) * zoom / old
	constrain()


func constrain() -> void:
	var offset := size * .5 * (zoom - 1.0)
	pan = pan.clamp(-offset, offset)
	_update_coords()


func _update_coords() -> void:
	if sim == null:
		return
	# Keep pads within the safe chart even in shorter split-screen windows.
	scale_xy = Vector2(clampf(size.x / 720.0, .84, 1.18), clampf(size.y / 968.0, .60, 1.17)) * zoom
	centres.clear()
	for k in sim.sites:
		var data: Array = sim.sites[k]
		centres[k] = size * .5 + pan + Vector2(data[1] - 360, data[2] - 480) * scale_xy


func locate(local: Vector2) -> String:
	if not Rect2(Vector2.ZERO, size).has_point(local):
		return ""
	var closest := ""
	var distance := 67.0
	for k in centres:
		var d := local.distance_to(centres[k])
		if d < distance:
			distance = d
			closest = k
	return closest


func _draw() -> void:
	if not visible:
		return
	clock = host.world_time
	motion = host.prefs.motion
	if overlay:
		sim = host.sim
		if not sim:
			return
		centres = host.chart.centres
		zoom = host.chart.zoom
		if not centres:
			return
		reserved.clear()
		_pulses()
		_weather()
		_incidents()
		_effects()
		# Keep the actual mail in view even at a busy relay or timer.
		_packets()
		if host.preview and not host.dragged and host.hold_time < .345 and motion:
			var around: Vector2 = centres[host.preview]
			ring(around, _radius() + 6, HONEY, 5, -PI * .5, TAU * (host.hold_time / .345) - PI * .5)
		return
	if not sim or not terrain:
		return
	_update_coords()
	draw_rect(Rect2(Vector2.ZERO, size), DEEP)
	var ext := scale_xy * Vector2(900, 1260)
	draw_texture_rect(terrain, Rect2(size * .5 + pan - ext * .5, ext), false, Color(.89, .95, .98))
	draw_rect(Rect2(Vector2.ZERO, size), Color(.011, .057, .129, .17))
	band(Rect2(0, 0, size.x, 82), col(DEEP, .70), CLEAR)
	band(Rect2(0, size.y - 88, size.x, 88), CLEAR, col(DEEP, .74))
	band(Rect2(0, 0, 78, size.y), col(DEEP, .25), CLEAR, true)
	band(Rect2(size.x - 78, 0, 78, size.y), CLEAR, col(DEEP, .25), true)
	# Tiny chalk ticks on chart edges.
	for i in range(30, int(size.y), 35):
		for j in [0, 1]:
			draw_line(
				Vector2(size.x * j, i),
				Vector2(size.x * j + (14 if i % 175 == 30 else 8) * (1 - 2 * j), i),
				col(PAPER, .38),
				1.6
			)
	for lit in [false, true]:
		for edge in sim.level.edges:
			var a: String = edge[0]
			var b: String = edge[1]
			var paired: bool = sim.active(a) and sim.active(b) and not edge.ends_with("!")
			if paired == lit:
				_edge(a, b, edge.right(1), paired)
	for k in centres:
		_pad(k)


func _pulses() -> void:
	if not motion:
		return
	var t := fposmod(clock * .79, 1.)
	for k in centres:
		var tutorial: bool = sim.level.number == 0 and not sim.running and sim.built.is_empty() and k == "A"
		if k == "S" or k in sim.destinations or tutorial or k == host.selected:
			var c := HONEY if k in sim.destinations else MINT
			ring(centres[k], _radius() + 6 + t * 23, col(c, (1 - t) * .91), 3, PI * .78, PI * 2.22)
	for e in sim.level.edges:
		if e.length() > 2 or not sim.active(e[0]) or not sim.active(e[1]):
			continue
		var a: Vector2 = centres[e[0]]
		var b: Vector2 = centres[e[1]]
		var t0 := fposmod(clock * .33 + .12 * float(e[0].unicode_at(0)), 1.)
		var q := a.lerp(b, t0)
		if q.distance_to(a) > 62 and q.distance_to(b) > 62:
			draw_circle(q, 4.2, WHITE)


func _edge(a: String, b: String, style: String, paired: bool) -> void:
	var p: Vector2 = centres[a]
	var q: Vector2 = centres[b]
	var d := (q - p).normalized()
	var span := p.distance_to(q)
	var r := _radius()
	var blocked := style == "!"
	var weak := style == "~"
	var preview: bool = host.preview == a or host.preview == b
	var colour := HONEY if weak else MINT
	var width := 6.5 if paired else 3.4
	var h := r - 4
	var f := p + d * h
	var g := q - d * h
	if not paired:
		colour = col(HONEY if weak else WHITE, .66 if not sim.running else .46)
		if preview:
			colour = HONEY if weak else MINT
			width = 5
	if blocked:
		if sim.running and not preview:
			return
		colour = col(RED, .73)
	if span <= 2 * h:
		return
	if paired:
		draw_line(f, g, col(DEEP, .83), width + 6, true)
		draw_line(f, g, col(colour, .22), width + 12, true)
	if not paired or weak:
		var dot := 9.0 if not weak else 4.0
		var space := dot + 7.0
		var t := h
		while t < span - h:
			var u := p + d * t
			var v := p + d * minf(t + dot, span - h)
			if not paired:
				draw_line(u, v, col(DEEP, .54), width + 3, true)
			draw_line(u, v, colour, width, true)
			t += space
	else:
		draw_line(f, g, colour, width, true)
		draw_line(f, g, col(WHITE, .66), 2, true)
	if blocked or weak:
		var m := p.lerp(q, sim.level.get("markers", {}).get(a + b, .5))
		draw_circle(m, 14.6, INK)
		if blocked:
			glyph("close", m, 20, RED)
		else:
			stroke(
				[m + Vector2(-8, 2), m + Vector2(-3, -3), m + Vector2(2, 3), m + Vector2(7, -2)], HONEY, 2.8
			)


func _radius() -> float:
	return clampf(33.5 * sqrt(zoom), 32.0, 47.0)


func _weather() -> void:
	for e in sim.events:
		if not e.locked or sim.tick >= e.end:
			continue
		var c := RED
		if e.kind in Director.NOISE:
			c = VIOLET if e.kind == "ghost" else HONEY
		elif e.kind == "tide" or e.kind == "squall":
			c = Color("8dd8ff")
		elif e.kind == "volunteer":
			c = MINT
		var progress: float = clampf(float(sim.tick - e.warn) / (e.hit - e.warn), 0, 1)
		var strike: bool = sim.tick >= e.hit
		if e.kind == "push":
			var left: Vector2 = centres[e.at[0]]
			var right: Vector2 = centres[e.at[-1]]
			draw_line(left, right, col(RED, .1 if not strike else .26), 146, true)
		for k in e.at:
			var p: Vector2 = centres[k]
			if sim.guarded(k) and e.kind != "tide":
				continue
			if not sim.has_node(k) and e.kind == "cutter":
				continue
			var reach := _radius() + 32
			draw_circle(p, reach, col(c, .11 if not strike else .23))
			if e.kind == "push":
				draw_circle(p, 72, col(INK, .36 if strike else .12))
			if e.kind == "ghost":
				for i in 12:
					var angle := i * TAU / 12 + (.55 * clock if motion else 0.)
					var m := (
						p
						+ (
							Vector2.from_angle(angle)
							* (reach + 10 * sin(angle * 4 + (clock if motion else 0.0)))
						)
					)
					if m.y > p.y + _radius() + 1:
						continue
					draw_rect(Rect2(m - Vector2(6, 6), Vector2(12, 12)), c, false, 3)
			if e.kind in ["squall", "tide"]:
				for i in 28 if strike else 14:
					var pos := fposmod((clock * 1.5 if motion else .2) + float(i) * .263, 1.)
					var point := p + Vector2(fposmod(i * 117.0, 210) - 82 - pos * 53, -121 + 211 * pos)
					if point.y > p.y + _radius() - 10 and absf(point.x - p.x) < 62:
						continue
					draw_line(point, point + Vector2(-5, 13), col(c, .63), 2.2, true)
			if not strike:
				# Leave the nameplate clear at the base of the warning arc.
				ring(p, reach, col(DEEP, .75), 7.0, PI * .8, PI * 2.2)
				ring(p, reach, c, 4.3, PI * .8, PI * (.8 + 1.4 * (1. - progress)))
			else:
				for i in 16:
					if i in [2, 3, 4, 5, 6]:
						continue
					ring(p, reach, c, 3.7, i * PI / 8, i * PI / 8 + .19)


func _pad(k: String) -> void:
	var p: Vector2 = centres[k]
	if not Rect2(Vector2(-100, -136), size + Vector2(200, 272)).has_point(p):
		return
	var t: String = sim.kind(k)
	var built: bool = sim.has_node(k)
	var live: bool = sim.active(k)
	var guard: bool = sim.guarded(k)
	var end: bool = t in ["source", "town"]
	var danger = sim.hazard(k, true)
	var alert: bool = not danger.is_empty()
	var r := _radius()
	var c := MINT
	if t == "town":
		c = HONEY if sim.arrived[k] == 0 else PAPER
	if not live:
		c = RED if built else PAPER
	var selected: bool = host.selected == k or host.preview == k
	if selected:
		c = HONEY
	var tutorial: bool = sim.level.number == 0 and not sim.running and sim.built.is_empty() and k == "A"
	if end or selected or tutorial:
		if tutorial:
			c = MINT
			glow(p, r + 44, MINT, .9)
	if alert and built:
		var accent := RED if not danger.kind in Director.NOISE else VIOLET
		glow(p, 2 * r + 13, accent, .78)
		ring(p, r + 7, accent, 4)
	draw_circle(p + Vector2(0, 5), r + 3, col(DEEP, .72))
	draw_circle(p, r + 3, INK)
	if not built and t == "guest":
		draw_circle(p, r - 1, FACE)
		ring(p, r - 1, MIST, 3)
		glyph("mast", p, 37, MIST)
	elif not built:
		draw_circle(p, r - 2, Color("153345") if not tutorial else MOSS)
		ring(p, r - 1, c, 3.3)
		glyph("plus", p, 39, c)
		if sim.cost(k) > 1:
			draw_circle(p + Vector2(r * .79, -r * .75), 16, HONEY)
			txt(str(sim.cost(k)), p.x + r * .79, p.y - r * .75, 21, INK, HEAVY, 1)
		if t == "tide":
			for i in 2:
				var q := p + Vector2(r * .72, -r * .76 + i * 6)
				stroke(
					[q + Vector2(-11, 0), q + Vector2(-5, -3), q + Vector2(4, 1), q + Vector2(11, -1)],
					Color("94e6f9"),
					3.2
				)
	elif end:
		draw_circle(p, r, c)
		ring(p, r - 4, col(INK, .22), 2.2)
		glyph("mast" if t == "source" else "flag", p, 43, INK)
		if t == "town" and sim.arrived[k] > 0:
			draw_circle(p + Vector2(r * .79, -r * .72), 14.6, MINT)
			glyph("check", p + Vector2(r * .79, -r * .72), 19, INK)
	else:
		draw_circle(p, r, Color("163d43") if live else Color("462537"))
		ring(p, r - 1, c, 3.0)
		if live:
			glow(p, r + 12, c, .55)
		var name: String = t if t in ["peak", "safe", "guest"] else "relay"
		name = sim.terrain[k].get("sprite", name)
		sprite(name, p - Vector2(0, r * .38), r * 2.9, Color.WHITE if live else Color(.6, .55, .62))
		if not live:
			draw_circle(p, 18, DEEP)
			glyph("close", p, 30, RED)
		if guard:
			draw_circle(p + Vector2(r * .80, -r * .79), 19, MINT)
			glyph("guard", p + Vector2(r * .80, -r * .79), 28, INK)
		if sim.queues[k].size() > 0 and alert:
			for j in sim.queues[k].size():
				var q := p + Vector2(-r - 13.0, -15.0 + j * 14)
				draw_rect(Rect2(q - Vector2(5, 5), Vector2(10, 10)), VIOLET)
	var title: String = sim.label(k)
	var px := 23 if end else 20
	var w := text_width(title, BOLD, px) + 22
	var loc := p + Vector2(0, r + 24.0)
	panel(Rect2(loc.x - w * .5, loc.y - 16, w, 32), col(DEEP, .92), 10)
	txt(title, loc.x, loc.y, px, c if end or (built and not live) or selected else WHITE, BOLD, 1)


func _packets() -> void:
	for index in mini(sim.flights.size(), 48):
		var f: Dictionary = sim.flights[index]
		var start: Vector2 = centres[f.a]
		var end: Vector2 = centres[f.b]
		var n: float = clampf((sim.tick + host.interpolation - f.leave) / (f.arrive - f.leave), 0, 1)
		var p := start.lerp(end, n)
		var p0 := start.lerp(end, maxf(0, n - .26))
		var urgent: bool = f.p.urgent
		var c := HONEY if urgent else MINT
		if motion:
			draw_line(p0, p, col(c, .35), 18, true)
			draw_line(p0, p, WHITE, 6, true)
			glow(p, 49, c, .79)
		if not f.p.direct:
			ring(p, 26 + 7 * n, col(c, .84), 2.8)
		if f.p.id in sim.level.must:
			# A second, steady gold outline remains in reduced motion.
			ring(p, 29, INK, 6.5)
			ring(p, 29, HONEY, 3.2)
			if motion:
				var phase := fposmod(clock * 1.75, 1.)
				ring(p, 34 + phase * 19, col(HONEY, 1. - phase), 4.0)
		if urgent:
			draw_circle(p, 24, INK)
			poly([p + Vector2(0, -23), p + Vector2(22, 0), p + Vector2(0, 23), p + Vector2(-22, 0)], HONEY)
			glyph("bolt", p, 29, INK)
		else:
			draw_circle(p, 22, INK)
			draw_circle(p, 18, MINT)
			glyph("mail", p, 26, INK)


func _space(p: Vector2, dim: Vector2, directions: Array) -> Vector2:
	# Find room above or beside the pad at the current zoom and aspect.
	# This runs only for transient text and incident sprites, never for links.
	if reserved.is_empty():
		var r := _radius()
		for key in centres:
			var pos: Vector2 = centres[key]
			reserved.append(Rect2(pos - Vector2(r + 4, r + 7), Vector2(2 * r + 8, 2 * r + 11)))
			var w := text_width(sim.label(key), BOLD, 23) + 25
			reserved.append(Rect2(pos.x - w * .5, pos.y + r + 6, w, 36))
		if zoom > 1.03:
			reserved.append(Rect2(607, 5, 104, 96))
	var best := p
	var penalty := INF
	for offset in directions:
		var loc: Vector2 = (p + offset).clamp(dim * .5 + Vector2(4, 4), size - dim * .5 - Vector2(4, 4))
		var box := Rect2(loc - dim * .5, dim)
		var overlaps := 0.0
		for r in reserved:
			if box.intersects(r):
				overlaps += box.intersection(r).get_area()
		if overlaps < penalty:
			penalty = overlaps
			best = loc
			if overlaps <= 0:
				break
	reserved.append(Rect2(best - dim * .5, dim))
	return best


func _badge(p: Vector2, w: float) -> Vector2:
	var side := _radius() + w * .5 + 9
	var above := _radius() + 41
	return _space(
		p,
		Vector2(w, 48),
		[
			Vector2(0, -above),
			Vector2(0, above + 36),
			Vector2(side, -26),
			Vector2(-side, -26),
			Vector2(66, -above),
			Vector2(-66, -above),
			Vector2(side, 12),
			Vector2(-side, 12)
		]
	)


func _effects() -> void:
	for fx in host.effects:
		if not centres.has(fx.key):
			continue
		var p: Vector2 = centres[fx.key]
		var t: float = fx.age / fx.life
		var c: Color = fx.tint
		var r := _radius()
		if motion:
			ring(p, r + 6 + 47 * t, col(c, 1 - t), 5.2 * (1 - t) + 1)
			if fx.words:
				for i in 10:
					var dir := Vector2.from_angle(i * TAU / 10)
					draw_line(
						p + dir * (r + 10 + 66 * t), p + dir * (r + 18 + 78 * t), col(c, 1 - t), 4, true
					)
		if fx.words and sim.hazard(fx.key, true).is_empty() and Rect2(Vector2.ZERO, size).has_point(p):
			var w := text_width(fx.words, BOLD, 22) + 32
			var loc := _badge(p, w + 4)
			var x := loc.x
			var y := loc.y + (4.0 - 8.0 * t if motion else 0.0)
			panel(Rect2(x - w * .5, y - 19, w, 38), c, 12)
			txt(fx.words, x, y, 22, INK, BOLD, 1)


func _cutter_at(site: String) -> bool:
	for other in sim.events:
		if other.kind == "cutter" and other.locked and site in other.at and sim.tick < other.end:
			return true
	return false


func _incidents() -> void:
	var visible_nodes := {}
	for e in sim.events:
		if not e.locked or sim.tick >= e.end:
			continue
		var active: bool = sim.tick >= e.hit
		for k in e.at:
			if visible_nodes.has(k):
				continue
			if not sim.has_node(k) and e.kind == "cutter":
				continue
			var p: Vector2 = centres[k]
			if not Rect2(Vector2(-12, -12), size + Vector2(24, 24)).has_point(p):
				continue
			var guard: bool = sim.guarded(k)
			if (guard and e.kind != "tide") or (e.kind == "volunteer" and active):
				continue
			if e.kind == "squall" and sim.has_node(k) and _cutter_at(k):
				continue
			var window: Dictionary = host.warning_window(e)
			var until: int = window.end if sim.tick >= window.hit else window.hit
			var seconds := maxi(1, ceili(float(until - sim.tick) / 10))
			var c := HONEY
			match e.kind:
				"cutter", "push", "fault":
					c = RED
				"ghost":
					c = VIOLET
				"tide", "squall":
					c = Color("9adfff")
				"volunteer":
					c = MINT
			var loc := _badge(p, 68)
			var dx := 97.0 if p.x < size.x - 163 else -97.0
			if loc.x > p.x + 35:
				dx = -97
			if loc.x < p.x - 35:
				dx = 97
			var seats := [
				Vector2(dx, -100),
				Vector2(-dx, -100),
				Vector2(dx, -50),
				Vector2(-dx, -50),
				Vector2(0, -155),
				Vector2(dx, 56),
				Vector2(-dx, 56)
			]
			if e.kind == "cutter" and not active:
				var frame := 1 + int(clock * 24) % 6 if motion else 1
				var pos := _space(p, Vector2(128, 86), seats)
				if motion:
					pos.y += sin(clock * 4.5) * 5
				draw_dashed_line(pos, p, col(RED, .90), 3, 7)
				sprite("cutter" + str(frame), pos, 140)
			elif e.kind == "squall" and not guard:
				sprite("storm", _space(p, Vector2(97, 68), seats), 102)
			var caption := "%ds" % seconds
			panel(Rect2(loc.x - 32, loc.y - 18, 64, 36), INK, 13, c, 2)
			txt(caption, loc.x, loc.y, 23, c, MONO, 1)
			visible_nodes[k] = true
