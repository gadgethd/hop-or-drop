extends SceneTree

const Plans = preload("res://tests/plans.gd")

## Controller and audio integration in an isolated profile. Android acceptance
## is a second test, using actual app installs, touch input and media capture.
var app
var checks := 0
var failures := 0


func _init():
	call_deferred("_exercise")


func check(value, label: String):
	checks += 1
	if not value:
		printerr("FAIL | " + label)
		failures += 1


func touch(at: Vector2, pressed: bool, id := 0, held := false):
	var event = InputEventScreenTouch.new()
	event.index = id
	event.pressed = pressed
	event.long_press = held
	event.position = at * app.surface.scale + app.surface.position
	app._input(event)


func drag(at: Vector2, id := 0):
	var event = InputEventScreenDrag.new()
	event.index = id
	event.position = at * app.surface.scale + app.surface.position
	app._input(event)


func pad(k: String) -> Vector2:
	return app.chart.centres[k] + app.chart.position


func fits_reading_area(cards: Array, available: float, about := false) -> bool:
	var ui = app.front
	var rows: Array = ui.reading_layout(cards, available, about)
	var last := 0.
	for row in rows:
		if row.start < last or row.title_y - row.start < 23 or row.body_y - row.title_y < 38:
			return false
		if row.px < 19 or row.body_y + (row.lines.size() - 1) * row.line_height + 18 > row.end:
			return false
		for line in row.lines:
			if ui.text_width(line, ui.TEXT, row.px) > (621 if about else 552):
				return false
		last = row.end
	return rows.size() == cards.size() and last <= available + .01


func check_reading_layout() -> void:
	# Minimum supported canvas minus both insets, tall notch on a 720p
	# display, a plain 16:9 screen, and a taller portrait display.
	var levels: Array = app.db.missions.duplicate()
	for i in range(5, levels.size()):
		levels.append(app.db.shift_board(i, 6, 0))
	for h in [1048, 1174, 1280, 1600]:
		check(fits_reading_area(app.front.CREDITS, h - 160 - 228, true), "About text at %d" % h)
		for board in levels:
			var run = app.Sim.new(board, 17)
			for page in 2:
				var cards = app.front.guide_cards(board, run.destinations.length(), page)
				check(
					fits_reading_area(cards, h - 160 - 152),
					"%s field guide page %d at %d" % [board.title, page + 1, h]
				)


func check_safe_frames() -> void:
	# Cutouts can be asymmetric. Include a shorter window and a long
	# letterboxed display as well as the two physical emulator resolutions.
	for sample in [
		[Vector2(720, 1280), Rect2(0, 0, 720, 1280)],
		[Vector2(1080, 2400), Rect2(0, 0, 1080, 2400)],
		[Vector2(720, 1280), Rect2(0, 136, 720, 1144)],
		[Vector2(720, 1280), Rect2(20, 136, 684, 1002)],
		[Vector2(720, 1000), Rect2(28, 0, 692, 940)],
		[Vector2(720, 2200), Rect2(0, 100, 720, 2090)],
	]:
		var safe: Rect2 = sample[1]
		var frame: Rect2 = app.content_rect(sample[0], safe)
		var scale := frame.size.x / 720.
		var visible := frame.intersection(safe)
		var inset := (visible.position.y - frame.position.y) / scale
		var art: Rect2 = app.front.title_rect(frame.size / scale, inset)
		var beacon := art.position.y + art.size.x / 720. * 526
		check(
			(
				is_equal_approx(visible.size.x, frame.size.x)
				and visible.size.y / scale > 1087.9
				and beacon - inset > 301.9
				and art.end.y >= frame.size.y / scale - .1
			),
			"safe controls and title crop for %s" % safe
		)


func _exercise():
	var path = "user://spec-%s.json" % Time.get_ticks_usec()
	app = load("res://main.tscn").instantiate()
	app.save_path = path
	root.add_child(app)
	await process_frame
	await process_frame
	check(app.is_node_ready() and app.page == "title", "title ready")
	check(app.profile.open == 0 and not app.profile.wins, "clean installation")
	check(app.front._shift_label() == "01   /   FIRST LIGHT", "first mission on title")
	check_reading_layout()
	check_safe_frames()
	var radio = app.radio
	check(radio.effects.size() == 27 and radio.voices.size() == 10, "finite effect pool")
	check(radio.effects.has("last_call"), "Coastwatch call sign")
	for name in ["Music", "Effects", "Ambient"]:
		check(AudioServer.get_bus_index(name) > 0, "bus " + name)
	check(AudioServer.get_bus_effect(0, 0) is AudioEffectHardLimiter, "master limiter")
	for pack in app.db.regions:
		radio.region(pack)
		await process_frame
		var pair = radio.beds[radio.on_air]
		check(pair[0].stream.loop and pair[1].stream.loop, "two looping beds " + pack.id)
		check(pair[0].stream.resource_path.ends_with(pack.music + ".ogg"), "regional theme " + pack.id)
		check(pair[1].stream.resource_path.ends_with(pack.ambience + ".ogg"), "regional air " + pack.id)
	app.prefs.music = 0
	radio.apply(app.prefs)
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index("Music")), "music off")
	check(not AudioServer.is_bus_mute(AudioServer.get_bus_index("Effects")), "effects remain active")
	app.prefs.music = 65
	radio.apply(app.prefs)
	app._do("settings")
	app._do("flip_mute")
	check(AudioServer.is_bus_mute(0), "all buses silenced")
	app._do("flip_mute")
	check(not AudioServer.is_bus_mute(0), "unmute")
	radio.play("rescue", 0, true)
	check(radio.attenuate >= 1.1, "rescue ducks competing audio")
	app.back()
	check(app.page == "title", "Back unwinds settings")
	app._do("play")
	check(app.page == "game" and app.sim.level.number == 0, "tutorial first")
	app._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	app._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(app.page == "pause", "paired Android callbacks count as one press")
	# Match the controller's monotonic clock even during a long load frame.
	while Time.get_ticks_msec() - app.last_system_back < 180:
		await process_frame
	app._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(app.page == "game", "a separate Back press resumes")
	var a = pad("A")
	var b = pad("B")
	touch(a, true)
	touch(a, true, 0, true)
	touch(a, false, 0, true)
	check(app.sim.built == "" and "Rooftop" in app.notice, "long-press DOWN must never spend")
	touch(a, true)
	check(app.notice_time == 0, "clear old survey copy on the next gesture")
	drag(a + Vector2(48, 0))
	touch(a, false)
	check(app.sim.built == "", "non-tap motion cannot build")
	touch(a, true)
	touch(b, true, 1)
	drag(b + Vector2(122, 0), 1)
	touch(b + Vector2(122, 0), false, 1)
	touch(a, false)
	check(app.sim.built == "" and app.chart.zoom > 1.1, "pinch without stray placement")
	var prev: Vector2 = app.chart.pan
	a = pad("A")
	touch(a, true)
	drag(a + Vector2(67, 10))
	touch(a + Vector2(67, 10), false)
	check(prev != app.chart.pan and app.sim.built == "", "drag to pan without spending")
	app._do("fit")
	check(app.chart.zoom == 1.0 and app.chart.pan == Vector2.ZERO, "fit")
	a = pad("A")
	touch(a, true)
	touch(a, false)
	check(app.sim.built == "A" and app.sim.available() == 1, "single tap snaps once")
	app._do("undo")
	check(app.sim.built == "" and app.sim.available() == 2, "undo")
	app._site("A")
	app._do("start")
	check(app.sim.sent == 1 and app.sim.flights.size() == 1, "first launch immediately in flight")
	for i in 108:
		app._process(.1)
	check(app.action_target() == "A", "first guard points to occupied site")
	var tick = app.sim.tick
	app._notification(MainLoop.NOTIFICATION_APPLICATION_PAUSED)
	app._process(.23)
	check(app.page == "pause" and app.sim.tick == tick, "no suspended tick")
	check(radio.suspended and AudioServer.is_bus_mute(0), "suspend master")
	app._notification(MainLoop.NOTIFICATION_APPLICATION_RESUMED)
	check(
		not radio.suspended and not AudioServer.is_bus_mute(0) and app.page == "pause",
		"foreground stays paused"
	)
	app._do("plan")
	app._process(.24)
	check(app.sim.tick == tick, "plan clock")
	app._do("guard")
	check(app.sim.guarded("A") and app.sim.cells == 0, "use a cell in plan")
	app.back()
	app._do("missions")
	app.back()
	app._do("play")
	check(
		app.page == "plan" and app.sim.guarded("A") and app.sim.tick == tick, "restore planned intervention"
	)
	app._do("resume")
	for i in 290:
		app._process(.1)
		if i % 40 == 0:
			await process_frame
	check(app.page == "results" and app.sim.won and app.sim.medals() == 7, "finish in controller")
	check(app.profile.open == 1 and app.profile.wins["01"] == 1, "advance")
	var code = app.sim.seed_code
	app._do("retry")
	check(app.sim.seed_code == code and not app.sim.running and not app.sim.built, "instant clean retry")
	app._do("fresh")
	check(app.sim.seed_code != code, "new seed button")
	app._do("pause")
	app._do("settings")
	app._do("credits")
	app.back()
	app.back()
	check(app.page == "pause", "nested Android Back")
	app._do("missions")
	app._do("endless")
	app.deal = 0
	app._do("deal_prev")
	check(app.deal == 511, "previous deal wraps")
	app._do("deal_next")
	app._do("deal_start")
	check(app.sim.level.number == 5 and app.sim.level.endless == 1, "first endless board")
	check(app.sim.score() == 0, "no advance for unspent supplies")
	for k in "ABEC":
		app._site(k)
	app._do("start")
	for i in 1400:
		app._process(.1)
		if i % 45 == 0:
			await process_frame
	check(app.sim.won and app.profile.best_seed == 0 and app.profile.longest == 1, "local record and deal")
	var best = app.profile.best
	app._do("next")
	check(app.bank == best and app.sim.level.endless == 2, "score carries across boards")
	check(app.bank + app.sim.score() == best, "next live total matches the results")
	app._do("pause")
	app._do("missions")
	app.back()
	check(app.front._shift_label() == "DEAL 000   /   SHIFT 02", "saved series on title")
	app._do("play")
	check(app.bank == best and app.sim.level.endless == 2, "saved deal restores the correct bank and board")
	app._do("pause")
	app._do("missions")
	app._do("endless")
	app._do("deal_record")
	check(app.deal == 0, "recall highest score")
	app._do("deal_start")
	check(app.bank == 0 and app.sim.seed_code == 17 and app.profile.best == best, "replay starts at zero")
	app._begin(2)
	for key in "AB":
		app._site(key)
	app._do("start")
	var run = app.sim
	while run.running and run.tick < 1129:
		run.step()
		if run.tick % 7 == 0:
			Plans.act(run)
		run.cues.clear()
	app.front.sim = run
	check(run.sent == 23 and not run.active("B") and run.running, "final hop as Ridge goes dark")
	var warning = app.incident()
	check(
		warning.get("squall", false) and warning.hit == 1128 and warning.end == 1271,
		"one countdown spans the entire overlapping outage"
	)
	check(run.events[-1].hit == 1131, "combining displayed timers never changes the actual events")
	check(
		app.front._coastwatch().begins_with("Clear of Ridge!"), "no recall advice for an airborne final call"
	)
	while run.running and run.tick < 1400:
		run.step()
	check(
		run.won and run.last_delivery.id == 23 and run.last_delivery.tick == 1132, "Coastwatch timed finish"
	)
	radio.silence()
	# Let the mixer drain the queued play/stop requests from the accelerated run.
	var until := Time.get_ticks_msec() + 240
	while Time.get_ticks_msec() < until:
		await process_frame
	app.queue_free()
	await process_frame
	await process_frame
	for suffix in ["", ".bak", ".new", ".bak.new"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))
	print("INTERACTION | %d checks, %d failures" % [checks, failures])
	quit(1 if failures or checks < 228 else 0)
