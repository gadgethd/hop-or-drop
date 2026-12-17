extends "res://ui/ink.gd"

const Director = preload("res://core/director.gd")
const CREDITS = [
	[
		"",
		"An independent game",
		"Inspired by MeshCore. All sites and calls are fictional. Your phone never connects to a mesh or sends radio traffic."
	],
	[
		"",
		"Artwork and sound",
		"Original Blender dioramas and a synthesised score. Every mission and sound is stored on this device."
	],
	[
		"",
		"Type",
		"Inter by the Inter Project Authors and Source Code Pro by Adobe, under the SIL Open Font License 1.1."
	],
	[
		"",
		"Godot Engine",
		"Copyright © 2014–2026 Godot Engine contributors. Copyright © 2007–2014 Juan Linietsky, Ariel Manzur. Licensed under MIT."
	]
]

var sim
var overlay := false
var top := 0.0
var bottom := 1280.0
var art: Texture2D
var fade := 1.0
var _region_cache := -1
var _region_texture: Texture2D


func _draw() -> void:
	if not host:
		return
	if overlay:
		if host.page == "title":
			_sky()
		return
	top = host.safe_top
	bottom = size.y - host.safe_bottom
	sim = host.sim
	regions.clear()
	if host.page in ["game", "plan", "pause", "results"]:
		_status()
		_console()
		if host.page in ["pause", "results"]:
			regions.clear()
			draw_rect(Rect2(Vector2.ZERO, size), Color(.012, .053, .098, .74))
	match host.page:
		"title":
			_title()
		"missions":
			_missions()
		"endless":
			_endless()
		"settings":
			_settings()
		"pause":
			_pause()
		"help":
			_help()
		"credits":
			_credits()
		"results":
			_results()
	if host.notice_time > 0 and host.notice:
		var y := top + 226.0 if host.page in ["game", "plan"] else bottom - 96.0
		var w := minf(670, text_width(host.notice, BOLD, 23) + 56)
		panel(Rect2((720 - w) * .5, y - 28, w, 56), PAPER, 19, INK, 2)
		txt(host.notice, 360, y, 23, INK, BOLD, 1, w - 36)
	if host.flash > 0:
		draw_rect(Rect2(Vector2.ZERO, size), col(MINT, host.flash * .16))


func _letter(ch: String, x: float, y: float, tint: Color, under: Color) -> void:
	# The stencil is built on a 119 x 142 grid. Counters are ink.
	var r := Rect2(x, y, 119, 142)
	match ch:
		"H":
			for v in [0, 76]:
				draw_rect(Rect2(x + v, y, 43, 142), tint)
			draw_rect(Rect2(x + 31, y + 52, 65, 36), tint)
		"O":
			panel(r, tint, 43)
			panel(Rect2(x + 42, y + 33, 35, 76), under, 16)
		"P", "R":
			panel(Rect2(x, y, 119, 98), tint, 34)
			draw_rect(Rect2(x, y, 43, 142), tint)
			if ch == "R":
				poly(
					[
						Vector2(x + 43, y + 72),
						Vector2(x + 91, y + 72),
						Vector2(x + 123, y + 142),
						Vector2(x + 75, y + 142)
					],
					tint
				)
			panel(Rect2(x + 43, y + 30, 35, 34), under, 12)
		"D":
			panel(r, tint, 42)
			draw_rect(Rect2(x, y, 45, 142), tint)
			panel(Rect2(x + 43, y + 33, 34, 76), under, 14)
			draw_rect(Rect2(x + 43, y + 33, 9, 76), under)


func _logo(y: float, factor: float) -> void:
	var v := Vector2(.999, -.054) * factor
	var w := Vector2(-.075, 1) * factor
	var origin := Vector2(360, y) - v * 254 - w * 148
	draw_set_transform_matrix(Transform2D(v, w, origin))
	for layer in [2, 1, 0]:
		var colour := WHITE if layer == 0 else (Color("315265") if layer == 1 else DEEP)
		var lo := MINT if layer == 0 else (Color("178979") if layer == 1 else DEEP)
		for i in 3:
			_letter("HOP"[i], 130 * i, layer * 8, colour, INK)
		for i in 4:
			_letter("DROP"[i], 130 * i, 155 + layer * 8, lo, INK)
	# The little transmitter badge completes the first line.
	panel(Rect2(397, 52, 109, 89), DEEP, 22)
	panel(Rect2(397, 46, 109, 87), HONEY, 20)
	txt("OR", 451.5, 90, 53, INK, HEAVY, 1)
	for j in 3:
		ring(Vector2(453, 56), 24.0 + j * 15, HONEY, 7.5, PI * 1.23, PI * 1.77)
	draw_set_transform(Vector2.ZERO)


func title_rect(canvas: Vector2, inset: float) -> Rect2:
	# Slide the skyline down on short screens to leave the wordmark clear
	# of the camera. Use the same crop for the baked art and moving lights.
	var scale_factor := maxf(1.0, canvas.y / 1620.0)
	var offset := (canvas.y - 1620 * scale_factor) * .42
	offset = minf(0, maxf(offset, inset + 302 - 526 * scale_factor))
	return Rect2((720 - 720 * scale_factor) * .5, offset, 720 * scale_factor, 1620 * scale_factor)


func _backdrop() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), INK)
	if not art:
		art = texture("title")
	draw_texture_rect(art, title_rect(size, top), false)
	band(Rect2(0, size.y * .602, size.x, size.y * .34), CLEAR, col(DEEP, .98))
	band(Rect2(0, size.y * .942, size.x, size.y * .058), col(DEEP, .98), DEEP)


func _sky() -> void:
	var rect := title_rect(size, host.safe_top)
	var scale_factor := rect.size.x / 720.
	var tm: float = host.world_time if host.prefs.motion else .13
	var mast := rect.position + Vector2(200, 526) * scale_factor
	for i in 2:
		var a := fposmod(tm * .456 + i * .5, 1.0)
		for j in [0, 1]:
			var angle: float = PI * j
			ring(
				mast,
				(28 + 150 * a) * scale_factor,
				col(PAPER, (1 - a) * .83),
				3.6 - 1.8 * a,
				angle - .62,
				angle + .62
			)
	glow(mast, 42.0 * scale_factor, HONEY, .88 + .12 * sin(tm * 2.85))
	draw_circle(mast, 6 * scale_factor, WHITE)
	var light := rect.position + Vector2(644, 695) * scale_factor
	glow(light, 48 * scale_factor, PAPER, .68 + .28 * sin(tm * 1.36))
	for i in 3:
		var pos := (
			rect.position
			+ (
				Vector2(337.0 + i * 37 + 23 * sin(tm * .22), 534 - i * 14 + 4 * sin(tm * .58 + i))
				* scale_factor
			)
		)
		var h: float = 6 + 2 * sin(tm * 2.87 + i)
		stroke(
			[
				pos + Vector2(-12, -h),
				pos + Vector2(-4, -h * .66),
				pos,
				pos + Vector2(4, -h * .8),
				pos + Vector2(12, -h * 1.3)
			],
			col(INK, .84),
			2.8
		)


func _shift_label() -> String:
	var saved: Dictionary = host.profile.session
	if saved.get("shift", 0) > 0:
		return "DEAL %03d   /   SHIFT %02d" % [saved.series, saved.shift]
	var index: int = saved.get("number", host.profile.open)
	return "%02d   /   %s" % [index + 1, host.db.missions[index].title.to_upper()]


func _title() -> void:
	_backdrop()
	var rect := title_rect(size, top)
	var signal_y := rect.position.y + 526.0 * rect.size.x / 720.
	var mark_scale := minf(clampf((signal_y - top - 48.0) / 365., .76, 1.065), (signal_y - top) / 374.)
	var y: float = top + (signal_y - top) * .477
	_logo(y, mark_scale)
	var control_y := bottom - 311
	var has_session: bool = not host.profile.session.is_empty()
	var action: String = "Start shift" if not host.profile.wins.size() else "Continue"
	if has_session:
		action = "Resume shift"
	elif host.profile.wins.size() == host.db.missions.size():
		action = "Play again"
	draw_line(Vector2(95, control_y - 33), Vector2(198, control_y - 33), col(PAPER, .45), 2)
	draw_line(Vector2(522, control_y - 33), Vector2(625, control_y - 33), col(PAPER, .45), 2)
	txt(_shift_label(), 360, control_y - 34, 22, PAPER, MONO, 1, 300)
	button("play", Rect2(69, control_y, 582, 111), action, "play", "primary", true, 38)
	button("missions", Rect2(69, control_y + 132, 284, 91), "Missions", "map", "dark", true, 28)
	button("settings", Rect2(367, control_y + 132, 284, 91), "Settings", "settings", "dark", true, 28)
	glyph("wave", Vector2(229, bottom - 39), 25, MINT)
	txt("UK  •  FIELD RADIO", 377, bottom - 39, 19, MIST, MONO, 1)


func _base(title: String, subtitle: String, back := "back") -> float:
	draw_rect(Rect2(Vector2.ZERO, size), INK)
	band(Rect2(0, 0, size.x, 336), Color("14384c"), INK)
	button(back, Rect2(30, top + 31, 88, 88), "", "back")
	txt(title, 143, top + 58, 51, WHITE, HEAVY, 0, 485)
	txt(subtitle.to_upper(), 145, top + 104, 20, MINT, MONO, 0, 510)
	return top + 160


func _missions() -> void:
	var y := _base(
		"Missions",
		"Campaign    /    %02d of %02d completed" % [host.profile.wins.size(), host.db.missions.size()]
	)
	var pack: Dictionary = host.db.regions[host.region_index]
	var id: int = pack.first
	if _region_cache != id:
		_region_texture = load("res://art/" + pack.art.get("cover", host.db.missions[id].map_art) + ".png")
		_region_cache = id
	var h := clampf((bottom - y) * .27, 206, 348)
	var box := Rect2(0, y, 720, h)
	draw_texture_rect_region(_region_texture, box, Rect2(144, 674, 1152, h * 1.6))
	draw_rect(box, col(INK, .19))
	band(box, col(Color(pack.palette[2]), .18), col(DEEP, .98))
	band(box, col(DEEP, .57), CLEAR, true)
	txt(
		"REGION  %02d   /   %s" % [host.region_index + 1, pack.area.to_upper()],
		36,
		y + h - 153,
		21,
		Color(pack.palette[1]),
		MONO,
		0,
		420
	)
	txt(pack.name, 32, y + h - 94, 57, WHITE, HEAVY, 0, 418)
	txt(pack.call, 36, y + h - 29, 22, PAPER, TEXT, 0, 651)
	button("region_prev", Rect2(483, y + h - 142, 91, 87), "", "back", "dark")
	button("region_next", Rect2(591, y + h - 142, 91, 87), "", "arrow", "dark")
	y += h + 23
	var tab: float = 656.0 / host.db.regions.size()
	for i in host.db.regions.size():
		panel(
			Rect2(35 + i * tab, y, tab - 12, 6), Color(pack.palette[0]) if i == host.region_index else LINE, 3
		)
	y += 34
	var card_height := minf(183, (bottom - y - 202) / float(pack.count))
	for i in range(id, id + pack.count):
		var m: Dictionary = host.db.missions[i]
		var open: bool = i <= host.profile.open
		var bits: int = host.profile.medals.get(m.id, 0)
		var r := Rect2(31, y, 658, card_height - 14)
		var focused: bool = open and i == host.profile.open
		panel(r, RAISED if focused else FACE, 22, MINT if focused else LINE, 2 if focused else 1)
		var mid := r.get_center().y
		panel(Rect2(54, mid - 35, 70, 70), MOSS if open else INK, 17)
		txt(m.id, 89, mid, 30, MINT if open else MIST, MONO, 1)
		txt(m.title, 148, mid - 19, 33, WHITE if open else MIST, BOLD, 0, 345)
		txt(m.location, 149, mid + 23, 22, MIST, TEXT, 0, 330)
		if open:
			for j in 3:
				glyph("star", Vector2(513 + j * 34, mid), 30, HONEY if bits & (1 << j) else LINE)
			register("mission_" + str(i), r)
			glyph("next", Vector2(645, mid), 32, MINT if focused else MIST)
		else:
			glyph("lock", Vector2(642, mid), 32, MIST)
			register("locked", r)
		y += card_height
	var extra := bottom - 144
	panel(Rect2(31, extra, 658, 111), Color("233047"), 22, Color("525573"), 2)
	glyph("shuffle", Vector2(86, extra + 55), 47, HONEY)
	txt("Endless Shift", 134, extra + 38, 31, WHITE, BOLD)
	txt(
		"Best %d   /   Longest run %d" % [host.profile.best, host.profile.longest],
		135,
		extra + 77,
		21,
		MIST,
		TEXT
	)
	glyph("play", Vector2(638, extra + 55), 30, MINT)
	register("endless", Rect2(31, extra, 658, 111))


func _endless() -> void:
	var y := _base("Endless Shift", "Seeded deals   /   Local records")
	var first: Dictionary = host.db.endless(0, host.deal)
	var board: Dictionary = host.db.missions[first.number]
	if _region_cache != board.number:
		_region_texture = load("res://art/" + board.map_art + ".png")
		_region_cache = board.number
	var h := clampf(minf((bottom - y) * .27, bottom - y - 765), 138, 368)
	var box := Rect2(0, y, 720, h)
	draw_texture_rect_region(_region_texture, box, Rect2(144, 667, 1152, h * 1.6))
	band(box, col(DEEP, .14), col(DEEP, .98))
	band(box, col(DEEP, .54), CLEAR, true)
	txt(
		"FIRST MAP   /   " + board.region.name.to_upper(),
		42,
		y + h - 106,
		22,
		Color(board.region.palette[0]),
		MONO
	)
	txt(board.title, 40, y + h - 51, 48, WHITE, HEAVY, 0, 644)
	y += h + 25
	paragraph(
		"Carry your points through tougher shifts. Lose one and the run ends. The same deal repeats the same weather.",
		360,
		y + 24,
		610,
		25,
		WHITE,
		TEXT,
		true,
		3
	)
	y += 138
	var height := clampf(bottom - 292 - y, 277, 539)
	panel(Rect2(30, y, 660, height), FACE, 28, LINE, 2)
	txt("DEAL   /   000 – 511", 360, y + 43, 21, MIST, MONO, 1)
	var mid := y + height * .396
	button("deal_prev", Rect2(58, mid - 47, 97, 98), "", "back", "dark")
	button("deal_next", Rect2(565, mid - 47, 97, 98), "", "arrow", "dark")
	panel(Rect2(186, mid - 61, 348, 122), DEEP, 19, LINE, 2)
	for i in 31:
		var x := 210 + i * 10
		draw_line(Vector2(x, mid - 54), Vector2(x, mid - (44 if i % 5 == 0 else 49)), MOSS, 2)
	txt("%03d" % host.deal, 360, mid + 2, 83, MINT, MONO, 1)
	draw_line(Vector2(61, y + height * .66), Vector2(659, y + height * .66), LINE, 2)
	txt("BEST SCORE", 194, y + height * .76, 20, HONEY, MONO, 1)
	txt("LONGEST RUN", 525, y + height * .76, 20, HONEY, MONO, 1)
	txt(str(host.profile.best), 194, y + height * .895, 35, WHITE, HEAVY, 1)
	txt(str(host.profile.longest), 525, y + height * .895, 35, WHITE, HEAVY, 1)
	button("deal_shuffle", Rect2(33, bottom - 271, 310, 99), "Shuffle", "shuffle", "dark", true, 28)
	var recall := "Best %03d" % host.profile.best_seed if host.profile.best_seed >= 0 else "Recall best"
	button(
		"deal_record",
		Rect2(360, bottom - 271, 327, 99),
		recall,
		"star",
		"dark",
		host.profile.best_seed >= 0,
		28
	)
	button(
		"deal_start",
		Rect2(33, bottom - 150, 654, 111),
		"Play deal %03d" % host.deal,
		"play",
		"primary",
		true,
		34
	)


func _status() -> void:
	var m: Dictionary = sim.level
	var end: float = host.chart.position.y
	draw_rect(Rect2(0, 0, size.x, end), INK)
	band(Rect2(0, 0, size.x, end), Color("143347"), INK)
	var y := top + 33
	var tint := Color(m.region.palette[0])
	for i in 4:
		draw_rect(Rect2(34 + i * 8, y + 7 - i * 4, 5, 4 + i * 4), tint)
	var tag: String = m.region.name.to_upper() + "   /   " + m.id
	if host.page == "plan":
		tag = "PAUSED   /   PLAN"
	elif m.has("endless"):
		tag = "ENDLESS   /   %06d PTS" % int(host.bank + sim.score())
	txt(tag, 78, y, 21, tint, MONO, 0, 414)
	txt(m.title, 30, y + 51, 46, WHITE, HEAVY, 0, 457)
	button("help", Rect2(502, top + 22, 81, 82), "", "info", "flat")
	button("pause", Rect2(597, top + 22, 91, 82), "", "play" if host.page == "plan" else "pause", "dark")
	y = top + 154
	draw_line(Vector2(34, y - 31), Vector2(686, y - 31), LINE, 1.4)
	var stats: Array = [
		["mail", MINT, sim.delivered, m.need, "MAIL"],
		["urgent", HONEY, sim.urgent_done, m.priority, "URGENT"],
		["wave", MIST, sim.sent, m.packets, "SENT"]
	]
	for i in 3:
		var item: Array = stats[i]
		var x := float([50, 259, 511][i])
		if i == 2 and sim.sent in m.must:
			var final_home: bool = sim.last_delivery.get("id", -1) == sim.sent
			var cue := MINT if final_home else HONEY
			glyph("check" if final_home else "urgent", Vector2(x, y), 32, cue)
			txt("FINAL CALL", x + 24, y, 22, cue, MONO)
			continue
		glyph(item[0], Vector2(x, y), 32, item[1])
		var fraction: String = "%d/%d" % [item[2], item[3]]
		if item[2] >= item[3] and i < 2:
			fraction = str(item[2])
			glyph(
				"check",
				Vector2(x + text_width(fraction, BOLD, 28) + 58 + 20 * item[4].length() * .6, y),
				23,
				MINT
			)
		var w := text_width(fraction, BOLD, 28)
		txt(fraction, x + 24, y, 28, item[1] if item[2] >= item[3] else WHITE, BOLD)
		txt(item[4], x + 32 + w, y + 1, 18, item[1], MONO)
	draw_rect(Rect2(0, end - 6, 720, 6), LINE)
	if sim.sent:
		draw_rect(Rect2(0, end - 6, 720 * float(sim.sent) / m.packets, 6), MINT)
	if host.chart.zoom > 1.03:
		button("fit", Rect2(615, end + 14, 83, 78), "", "fit", "dark")


func _event_panel(incident: Dictionary, y: float) -> void:
	var kind: String = incident.kind
	var before: bool = sim.tick < incident.hit
	var time := ceili(float((incident.hit if before else incident.end) - sim.tick) / 10)
	var c: Color = RED if kind in Director.ENEMY else HONEY
	if kind == "ghost":
		c = VIOLET
	if kind == "volunteer":
		c = MINT
	var targets := PackedStringArray()
	for k in incident.at:
		targets.append(sim.label(k))
	var name: String = Director.NAMES[kind]
	if kind == "cutter":
		name = "Cutter + squall" if incident.get("squall", false) else "Blackout Cutter"
	var label: String = name + "  /  " + " + ".join(targets)
	var line := ""
	if kind in Director.ENEMY:
		sprite("blackout", Vector2(71, y + 61), 115)
		if before:
			line = "“" + incident.line + "”"
			if kind == "ghost":
				line += " Filter or take a second route."
			elif kind == "push":
				var chosen: String = host.action_target()
				line += (
					" Guard " + sim.label(chosen) + " or tap a marked mast."
					if chosen
					else " Route round the ring."
				)
			else:
				line += " Guard or bypass."
		else:
			line = "Guard to restore a relay. Or use your backup."
			if kind == "ghost":
				line = "Filter the noise. Urgent packets go first."
	elif kind == "volunteer":
		sprite("guest", Vector2(73, y + 65), 117)
		line = "A free relay opens soon." if before else "A free shortcut is open for the next flood."
	elif kind == "tide":
		glyph("wave", Vector2(70, y + 60), 65, c)
		line = "Cells can’t stop the tide. Use the inland line."
	else:
		if kind == "squall":
			sprite("storm", Vector2(71, y + 66), 145)
		else:
			glyph("bolt" if kind == "fault" else "wave", Vector2(73, y + 60), 63, c)
		if kind == "festival":
			line = "Filter the queue. Urgent calls go first."
		else:
			line = "Guard the site or use a second route."
	if sim.level.id == "01":
		line = "Tap Guard to keep %s online." % targets[0]
		if not sim.has_backup(incident.at) and sim.can_relocate():
			line += " Or add a second relay."
	elif sim.level.id == "02" and incident.at == "C":
		line = (
			"Guard Terrace. Every route to Shelter uses it."
			if sim.cells
			else "Only Terrace can reach Shelter. Wait for power."
		)
		if not sim.cells and sim.retries:
			line = "Wait for Terrace to recover, then resend held mail."
	elif sim.cells <= 0 and kind not in ["tide", "volunteer"]:
		if sim.has_backup(incident.at):
			line = (
				"Backup linked. Resend held mail to find it."
				if sim.retries
				else "Backup linked. The next flood can go round."
			)
		elif sim.can_relocate():
			line = "No cells left. Move a relay to open a backup."
		elif sim.retries > 0:
			line = "No cells left. Resend when the line comes back."
		else:
			line = "No cells or resends left. Wait for the line to return."
	if sim.level.id == "03" and sim.sent == sim.level.packets and incident.at == "B":
		line = _coastwatch()
	txt(label, 137, y + 35, 28, c, BOLD, 0, 435)
	paragraph(line, 138, y + 77, 447, 21, WHITE, TEXT, false, 2)
	panel(Rect2(590, y + 18, 100, 87), Color("0b1d2a"), 17, c, 2)
	txt("IN" if before else "LEFT", 640, y + 39, 18, c, MONO, 1)
	txt("%ds" % time, 640, y + 74, 32, WHITE, HEAVY, 1)


func _coastwatch() -> String:
	# An outgoing hop survives a power cut. Never recommend spending a
	# cell or recalling a letter that is already clear of the ridge.
	for f in sim.flights:
		if f.p.id in sim.level.must and f.b == f.p.to:
			return "Clear of %s! The final call is on its last hop." % sim.label(f.a)
	if sim.last_delivery.get("id", -1) in sim.level.must:
		return "Coastwatch has the final call."
	var held := false
	for p in sim.messages:
		if p.id in sim.level.must:
			held = p.held
			if not held and p.direct and "E" in sim.learned.get(p.to, ""):
				return "The final call is taking the sheltered line via Cottages."
	if held and not sim.retries:
		return "Final call held. No resends left."
	if held and sim.connected("T"):
		return "Final call held! Tap Resend to find a live route."
	if sim.cells:
		return "Final call! Guard Ridge now to keep it online."
	if sim.retries and sim.has_backup("B"):
		return "Final call! If it’s held, resend via Cottages."
	if not sim.active("B"):
		return "Ridge is dark. Link the cottages for the final call."
	return "Final call! It can still leave Ridge before impact."


func _radio_note(y: float) -> void:
	var m: Dictionary = sim.level
	var selected: String = host.selected
	var incident: Dictionary = host.incident()
	if not incident.is_empty() and not selected:
		_event_panel(incident, y)
		return
	var lead: String = m.region.operator.to_upper() + "   /   " + m.location.to_upper()
	var body: String = m.lesson
	var colour := HONEY
	var icon := "wave"
	if sim.over:
		lead = "SHIFT COMPLETE" if sim.won else "SIGNAL LOST"
		body = sim.advice
		colour = MINT if sim.won else RED
	elif selected:
		lead = "MOVE  /  " + sim.label(selected).to_upper()
		body = (
			"Tap an empty pad to move there. Tap the same mast to cancel."
			if sim.running
			else "Tap an empty pad to move. Tap this one again to pick up."
		)
		colour = MINT
		icon = "mast"
	elif not sim.running:
		if m.number == 0:
			lead = "JUDE   /   FIRST CONTACT"
			body = "Tap the + at Mill Bank to link Works to Headland."
			if sim.built:
				lead = "WEAK LINK   /   LONGER HOPS" if sim.built == "B" else "ROUTE READY"
				body = "Launch your first wave. Deliver 5 letters, including 1 urgent diamond."
				colour = MINT
		elif not sim.built:
			body = m.brief
		elif sim.reachable() != sim.destinations:
			var missing := PackedStringArray()
			for key in sim.destinations:
				if not sim.connected(key):
					missing.append(sim.label(key))
			lead = "LINK  /  " + ", ".join(missing).to_upper()
		else:
			lead = "ALL FLAGS LINKED"
			body = m.lesson
			colour = MINT
	else:
		var p: Dictionary = sim.rescue_choice()
		if not p.is_empty() and p.held:
			lead = (
				"HELD   /   "
				+ sim.label(p.to).to_upper()
				+ "   /   %ds" % ceili(float(p.expires - sim.tick) / 10)
			)
			body = (
				p.cause
				+ ". "
				+ ("Resend to find another way." if sim.connected(p.to) else "Join the gap before resending.")
			)
			if sim.retries <= 0:
				body = p.cause + ". No resends left."
				if sim.sent < m.packets:
					body += " Protect the next call."
			icon = "resend"
			colour = RED
		elif host.ticker_time > 0:
			lead = host.ticker_lead
			body = host.ticker_text
			colour = host.ticker_tint
		elif not sim.messages.is_empty():
			var first: Dictionary = sim.messages[0]
			lead = ("DIRECT" if first.direct else "FLOOD") + "   /   " + sim.label(first.to).to_upper()
			if first.id in m.must:
				lead = "FINAL CALL   /   COASTWATCH"
			colour = HONEY if first.urgent else MINT
			body = (
				"Following the learned route." if first.direct else "Every live branch can carry this letter."
			)
			if first.urgent:
				body = "Urgent mail jumps ahead in relay queues."
			icon = "urgent" if first.urgent else "mail"
		else:
			lead = "ON AIR   /   NEXT CALL"
			var n: int = mini(sim.sent + 1, m.packets)
			var delay: float = maxf(0., (sim.sent * m.gap - sim.tick) * .1)
			body = (
				"%s to %s in %ds"
				% ["Urgent" if n in m.urgent else "Mail", sim.label(sim.target_of(n)), ceili(delay)]
			)
			if sim.missed:
				body += "   •   %d dropped" % sim.missed
			colour = MINT
	if host.preview and host.hold_time * 1000 >= host.SURVEY_MS:
		var k: String = host.preview
		lead = sim.label(k).to_upper() + "   /   SURVEY"
		body = host.description(k)
		colour = MINT
	panel(Rect2(31, y + 22, 78, 78), INK, 19, LINE, 2)
	glyph(icon, Vector2(70, y + 61), 44, colour)
	txt(lead, 134, y + 30, 20, colour, MONO, 0, 552)
	paragraph(body, 133, y + 66, 546, 23, WHITE, TEXT, false, 2)


func _console() -> void:
	var y: float = host.chart.position.y + host.chart.size.y
	draw_rect(Rect2(0, y, size.x, size.y - y), INK)
	band(Rect2(0, y, size.x, 126), Color("163648"), Color("102c3c"))
	draw_rect(Rect2(0, y, size.x, 3), LINE)
	_radio_note(y + 2)
	y += 152
	if not sim.running and not sim.over:
		sprite("relay", Vector2(58, y + 3), 61)
		txt("%d kit left" % sim.available(), 95, y, 24, MINT, BOLD)
		var count: int = sim.reachable().length()
		txt("%d / %d linked" % [count, sim.destinations.length()], 690, y, 23, MIST, TEXT, 2)
		y += 34
		button("undo", Rect2(30, y, 174, 93), "Undo", "undo", "dark", not sim.history.is_empty(), 26)
		button("brief", Rect2(218, y, 145, 93), "Brief", "", "dark", true, 26)
		button("start", Rect2(377, y, 313, 93), "Launch", "play", "primary", count > 0, 34)
	else:
		var moves := "move" if sim.moves == 1 else "moves"
		var drops := "drop" if sim.missed == 1 else "drops"
		txt("%d kit   •   %d %s" % [sim.available(), sim.moves, moves], 32, y, 22, MIST, BOLD)
		txt(
			(
				"PLAN MODE"
				if host.page == "plan"
				else "%02d:%02d   /   %d %s" % [sim.tick / 600, sim.tick / 10 % 60, sim.missed, drops]
			),
			689,
			y,
			21,
			MINT if host.page == "plan" else MIST,
			MONO,
			2
		)
		y += 34
		var chosen: String = host.action_target()
		var can: bool = not chosen.is_empty() and sim.cells > 0
		var jam: bool = can and sim.hazard(chosen, true).kind in Director.NOISE
		var resend: Dictionary = sim.rescue_choice()
		var save: bool = not resend.is_empty() and sim.retries > 0
		var title := ("Filter ×" if jam else "Guard ×") + str(sim.cells)
		button(
			"guard",
			Rect2(28, y, 239, 93),
			title,
			"filter" if jam else "guard",
			"amber" if can else "dark",
			can,
			27
		)
		button(
			"resend",
			Rect2(279, y, 235, 93),
			"Resend ×%d" % sim.retries,
			"resend",
			"primary" if save and resend.held else "dark",
			save,
			26
		)
		if host.page == "plan":
			button("resume", Rect2(526, y, 166, 93), "Live", "play", "primary", true, 25)
		else:
			button("pace", Rect2(526, y, 166, 93), "%d×" % host.rate, "speed", "dark", true, 29)


func _pause() -> void:
	var y := top + (bottom - top - 881) * .5
	panel(Rect2(43, y, 634, 882), INK, 35, LINE, 2)
	var code: String = (
		"DEAL %03d" % sim.level.shift_seed if sim.level.has("endless") else "SEED %d" % sim.seed_code
	)
	txt("OFF AIR   /   " + code, 360, y + 54, 21, HONEY, MONO, 1)
	txt("Shift paused", 360, y + 119, 56, WHITE, HEAVY, 1)
	paragraph("Your packets and all countdowns are frozen.", 360, y + 184, 530, 22, MIST, TEXT, true)
	y += 239
	button("resume", Rect2(89, y, 542, 97), "Resume", "play", "primary", true, 34)
	button("plan", Rect2(89, y + 114, 542, 94), "Pause & plan", "map", "dark", sim.running)
	button("retry", Rect2(89, y + 227, 542, 94), "Retry same seed", "retry")
	button("help", Rect2(89, y + 340, 263, 94), "Guide", "info", "dark", true, 25)
	button("settings", Rect2(368, y + 340, 263, 94), "Settings", "settings", "dark", true, 25)
	button("missions", Rect2(89, y + 454, 542, 94), "Save & exit", "back")
	txt("Retry returns to a fresh board.", 360, y + 593, 21, MIST, TEXT, 1)


func _results() -> void:
	var y := top + (bottom - top - 1084) * .5
	var m: Dictionary = sim.level
	var won: bool = sim.won
	var c := MINT if won else RED
	var endless: bool = m.has("endless")
	panel(Rect2(31, y, 658, 1085), INK, 31, LINE, 2)
	panel(Rect2(57, y + 25, 606, 319), FACE, 25)
	txt("%s    /    %s" % [m.id, m.title.to_upper()], 360, y + 67, 22, c, MONO, 1, 542)
	glyph("resend" if won else "wave", Vector2(360, y + 131), 68, c)
	var title: String = "Signal home!" if won else sim.reason
	if won and m.number == 11 and not endless:
		title = "Britain online!"
	txt(title, 360, y + 213, 55, WHITE, HEAVY, 1, 532)
	paragraph(sim.advice, 360, y + 270, 539, 23, PAPER, TEXT, true, 3)
	var stats = [
		[str(sim.delivered) + "/" + str(m.packets), "DELIVERED"],
		[str(sim.urgent_done) + "/" + str(m.urgent.size()), "URGENT"],
		[sim.mean_label(), "MEAN TIME"]
	]
	if not won:
		stats[0] = ["%d/%d" % [sim.delivered, m.need], "MAIL GOAL"]
		stats[1] = ["%d/%d" % [sim.urgent_done, m.priority], "URGENT GOAL"]
	for i in 3:
		var x := 165 + i * 195
		var num_colour := WHITE
		if not won and i < 2:
			var enough: bool = sim.delivered >= m.need if i == 0 else sim.urgent_done >= m.priority
			num_colour = MINT if enough else RED
		txt(stats[i][0], x, y + 401, 44, num_colour, HEAVY, 1, 177)
		txt(stats[i][1], x, y + 450, 19, MIST, MONO, 1)
		if i:
			draw_line(Vector2(x - 99, y + 376), Vector2(x - 99, y + 459), LINE, 2)
	draw_line(Vector2(78, y + 486), Vector2(642, y + 486), LINE, 1.5)
	if not endless:
		var bits: int = sim.medals()
		var awards: Array = [
			["Fast route", "Mean ≤ %.1fs" % (m.speed_par * .1)],
			["Reliable", "No drops"],
			["Thrifty", "Use ≤ %d kit" % m.par]
		]
		for i in 3:
			var x := 166.0 + 194 * i
			var got: bool = bool(bits & (1 << i))
			var q := Vector2(x, y + 559)
			var colour := HONEY if got else LINE
			if got and host.prefs.motion:
				var t: float = clampf(1.0 - absf(host.age - .25 - i * .17) * 5, 0, 1)
				glow(q, 82, HONEY, t)
			for j in [-1, 1]:
				poly(
					[
						q + Vector2(7 * j, 8),
						q + Vector2(29 * j, 13),
						q + Vector2(30 * j, 53),
						q + Vector2(13 * j, 42),
						q + Vector2(1 * j, 52)
					],
					Color("cb6332") if got else FACE
				)
			draw_circle(q, 39, colour)
			ring(q, 33, INK, 2.7)
			glyph("star", q, 46, INK)
			txt(awards[i][0], x, y + 646, 26, WHITE if got else MIST, BOLD, 1)
			txt(awards[i][1], x, y + 684, 20, MIST, TEXT, 1)
	else:
		txt("TOTAL   /   DEAL %03d" % m.shift_seed, 360, y + 535, 22, MIST, MONO, 1)
		txt("%06d" % (host.bank + sim.score()), 360, y + 604, 69, HONEY, HEAVY, 1)
		txt(
			"Best %d    •    Longest run %d" % [host.profile.best, host.profile.longest],
			360,
			y + 674,
			24,
			WHITE,
			TEXT,
			1
		)
	var a: String = (
		"Next shift"
		if endless
		else ("Campaign map" if m.number == host.db.missions.size() - 1 else "Next mission")
	)
	button(
		"next" if won else "retry",
		Rect2(76, y + 737, 568, 103),
		a if won else ("Restart deal" if endless else "Retry"),
		"arrow" if won else "retry",
		"primary",
		true,
		34
	)
	if won:
		button("retry", Rect2(76, y + 858, 274, 92), "Retry", "retry")
	else:
		button("missions", Rect2(76, y + 858, 274, 92), "Missions", "map")
	button("fresh", Rect2(366, y + 858, 278, 92), "New seed", "shuffle", "dark", true, 26)
	if won:
		register("missions", Rect2(69, y + 963, 582, 99))
		txt("Mission select", 360, y + 1008, 25, MIST, BOLD, 1)
	elif endless:
		txt("RESTART FROM SHIFT 01   /   DEAL %03d" % m.shift_seed, 360, y + 1013, 21, MIST, MONO, 1)
	else:
		txt("SAME MAP   /   SEED %d" % sim.seed_code, 360, y + 1013, 21, MIST, MONO, 1)


func _settings() -> void:
	var y := _base("Settings", "Sound & display")
	# Keep the sound check clear of the footer even with two screen cutouts.
	var minimum := minf(110, (bottom - y - 190) / 7)
	var spacing := clampf((bottom - y - 245) / 7, minimum, 147)
	for key in ["music", "effects", "ambient", "mute", "motion", "haptic", "fps"]:
		var v = host.prefs[key]
		var names := {
			"music": "Music",
			"effects": "Effects",
			"ambient": "Ambience",
			"mute": "Mute all",
			"motion": "Reduced motion",
			"haptic": "Touch feedback",
			"fps": "Frame rate"
		}
		panel(Rect2(30, y, 660, spacing - 12), FACE, 18)
		var mid := y + (spacing - 12) * .5
		txt(names[key], 58, mid, 30, WHITE, BOLD)
		if key in ["music", "effects", "ambient"]:
			var rect := Rect2(300, mid - 39, 288, 78)
			register("slider_" + key, rect.grow(10))
			panel(Rect2(301, mid - 4, 286, 8), LINE, 4)
			var amount := float(v) * 2.86
			if amount > 1:
				panel(Rect2(301, mid - 4, amount, 8), MINT, 4)
			draw_circle(Vector2(301 + amount, mid), 15.5, MINT)
			txt(str(v), 658, mid, 24, MIST, MONO, 2)
		else:
			var enabled: bool = bool(v)
			if key == "motion":
				enabled = not enabled
			if key == "fps":
				button("fps", Rect2(475, mid - 40, 186, 80), "%d FPS" % v, "", "dark", true, 26)
			else:
				var track := Rect2(542, mid - 27, 115, 54)
				panel(track, MINT if enabled else LINE, 27)
				draw_circle(Vector2(629 if enabled else 570, mid), 20, INK if enabled else MIST)
				txt("On" if enabled else "Off", 514, mid, 23, MINT if enabled else MIST, TEXT, 2)
				register("flip_" + key, Rect2(30, y, 660, spacing - 12))
		y += spacing
	button("test_audio", Rect2(31, y + 16, 321, 91), "Sound check", "wave", "dark", true, 26)
	button("credits", Rect2(369, y + 16, 321, 91), "About", "info")
	txt("SAVED ON THIS DEVICE", 360, bottom - 45, 20, MIST, MONO, 1)


# Share the free height after measuring the actual wrapped copy. A long
# dispatch gets more room than a two-line objective. Keep the touch targets
# at the bottom fixed across pages and Android display cutouts.
func reading_layout(cards: Array, available: float, about := false) -> Array:
	var width := 621 if about else 552
	var px := 24 if about else 22
	var rows := []
	var free := 0.0
	var line_height := 0
	while true:
		rows.clear()
		free = available
		line_height = roundi(px * 1.25)
		for card in cards:
			var lines := lines_for(card[2], width, px)
			rows.append(
				{"icon": card[0], "caption": card[1], "lines": lines, "px": px, "line_height": line_height}
			)
			free -= lines.size() * line_height
		if free >= cards.size() * 64 or px <= 19:
			break
		px -= 1
	var space := minf(free / rows.size(), 160)
	var y := 0.0
	for row in rows:
		row.start = y
		row.title_y = y + (space - 12) * .5
		row.body_y = row.title_y + 43
		y += space + row.lines.size() * line_height
		row.end = y
	return rows


func _reading(cards: Array, y: float, available: float, about := false) -> float:
	var rows := reading_layout(cards, available, about)
	var x := 44 if about else 121
	for row in rows:
		if not about:
			var start: float = y + row.start
			draw_line(Vector2(38, start), Vector2(682, start), LINE, 1.6)
			glyph(row.icon, Vector2(71, y + row.title_y), 42, HONEY)
		txt(row.caption, x, y + row.title_y, 32 if about else 30, HONEY if about else WHITE, BOLD)
		var line_y: float = y + row.body_y
		for line in row.lines:
			txt(line, x, line_y, row.px, WHITE if about else MIST, TEXT)
			line_y += row.line_height
	return y + rows.back().end


func _credits() -> void:
	var y := _base("About", "Hop or Drop   /   1.0")
	y = _reading(CREDITS, y, bottom - y - 228, true)
	txt("godotengine.org/license", 44, y + 9, 22, MINT, MONO)
	txt("Licence texts are included with this game.", 44, y + 51, 22, MIST, TEXT)
	button("back", Rect2(35, bottom - 136, 650, 95), "Done", "", "primary")


func guide_cards(m: Dictionary, flag_count: int, page: int) -> Array:
	var objective: String = "Deliver %d of %d letters, including %d urgent." % [m.need, m.packets, m.priority]
	if flag_count > 1:
		objective += " Reach every flag at least once."
	if m.must:
		objective += " The final Coastwatch call must arrive."
	var pages := [
		[
			["mail", "Your objective", objective],
			["map", "Dispatch", m.brief + " " + m.lesson],
			[
				"mast",
				"Repeater kit",
				"Tap + to build. Peak sites marked 2 cost two kit. Hold to preview. Tap a mast and then a new site to move."
			],
			[
				"flag",
				"Reading the chart",
				"Solid mint is live. Dots are weak and slow. A cross means blocked terrain. Pinch to zoom. Drag to pan while zoomed."
			],
			[
				"star",
				"Optional medals",
				(
					"Win with a mean time of %.1fs or less, no drops or at most %d kit. Any win opens the next mission."
					% [m.speed_par * .1, m.par]
				)
			]
		],
		[
			[
				"resend",
				"Flood & direct",
				"The first letter fans out. The first copy home teaches the next one a direct path. Only relay masts can pass it on."
			],
			[
				"urgent",
				"Urgent traffic",
				(
					"Gold diamonds skip queues. A flag needs its own delivery. Each call can cross up to %d repeaters."
					% m.limit
				)
			],
			[
				"guard",
				"Guard or filter",
				"A marked site shows time to impact, then time to recovery. Guard one with a cell. Filter festival or ghost noise the same way."
			],
			[
				"retry",
				"Emergency resend",
				"A lost route holds your letter briefly. Make a second path, then resend to flood it again. A cell can’t stop high tide."
			],
			[
				"pause",
				"Pause & plan",
				"Pause to move relays without losing time. After launch, placing or moving costs a move. A volunteer opens a free shortcut."
			]
		]
	]
	if m.has("endless"):
		pages[0][4] = [
			"star",
			"Shift points",
			"100 per letter. Add 50 for urgent and 25 for a rescue. Win for 250 plus 15 per unused cell or resend."
		]
	return pages[page]


func _help() -> void:
	var m: Dictionary = sim.level
	var tag: String = m.title + "    /    SEED " + str(sim.seed_code)
	if m.has("endless"):
		tag = m.title + "    /    DEAL %03d" % m.shift_seed
	var y := _base("Field guide", tag)
	_reading(guide_cards(m, sim.destinations.length(), host.guide_page), y, bottom - y - 152)
	button(
		"guide_flip",
		Rect2(30, bottom - 132, 318, 95),
		"On air" if host.guide_page == 0 else "Planning",
		"info",
		"dark",
		true,
		25
	)
	button("back", Rect2(366, bottom - 132, 323, 95), "Got it", "check", "primary")
