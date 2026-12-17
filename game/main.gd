extends Control

const Archive = preload("res://core/archive.gd")
const Sim = preload("res://core/mesh.gd")
const Vault = preload("res://core/store.gd")
const Radio = preload("res://core/radio.gd")
const Director = preload("res://core/director.gd")
const Front = preload("res://ui/front.gd")
const Chart = preload("res://ui/chart.gd")

var db = Archive.new()
var vault
var save_path := "user://operator.json"
var profile: Dictionary
var prefs: Dictionary
var sim
var radio = Radio.new()
var chart = Chart.new()
var front = Front.new()
var surface := Control.new()
var backing := SubViewport.new()
var image_plane := TextureRect.new()
var movement = Chart.new()
var sky = Front.new()
var repaint := true
var last_stamp := ""
var page := "title"
var stack := []
var region_index := 0
var guide_page := 0
var bank := 0
var deal := 0
var next_save := 200
var safe_top := 0.0
var safe_bottom := 0.0
var rate := 1
var age := 0.0
var world_time := 0.0
var accumulator := 0.0
var interpolation := 0.0
var finish_wait := 0.0
var suspended := false
var flash := 0.0
var effects := []
var notice := ""
var notice_time := 0.0
var ticker_lead := ""
var ticker_text := ""
var ticker_tint := Front.MINT
var ticker_time := 0.0
var fingers := {}
var press := ""
var preview := ""
var selected := ""
var down := Vector2.ZERO
var dragged := false
var hold_time := 0.0
var press_started := 0
const SURVEY_MS = 345
const BACK_INTERVAL_MS = 120
var last_system_back := -BACK_INTERVAL_MS
var gesture := false
var source_finger := -1


func _ready() -> void:
	get_tree().quit_on_go_back = false
	get_tree().auto_accept_quit = false
	vault = Vault.new(db.missions.size(), save_path)
	profile = vault.data
	prefs = profile.settings
	Engine.max_fps = prefs.fps
	add_child(radio)
	radio.prepare(prefs)
	radio.region(db.regions[0])
	add_child(surface)
	surface.clip_contents = true
	# Retain the expensive chart and lettering between game state changes.
	# Only packets, the incident graphics and pulses are composited each frame.
	backing.disable_3d = true
	backing.gui_disable_input = true
	backing.render_target_update_mode = SubViewport.UPDATE_ONCE
	backing.size_2d_override_stretch = true
	add_child(backing)
	backing.add_child(chart)
	chart.clip_contents = true
	chart.host = self
	backing.add_child(front)
	front.host = self
	image_plane.texture = backing.get_texture()
	image_plane.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	surface.add_child(image_plane)
	surface.add_child(movement)
	movement.clip_contents = true
	movement.host = self
	movement.overlay = true
	surface.add_child(sky)
	sky.host = self
	sky.overlay = true
	resized.connect(_layout)
	_layout()
	_page("title")
	if vault.recovered:
		tell("Recovered the last readable save.")


func content_rect(view: Vector2, safe: Rect2) -> Rect2:
	# Let the art fill the height behind the cutout. Reserve enough chart
	# space between the header and controls, even on a short or inset display.
	var factor := minf(safe.size.x / 720., minf(view.y / 1240., safe.size.y / 1088.))
	var extent := Vector2(720 * factor, minf(view.y, 1880 * factor))
	var origin := safe.get_center() - extent * .5
	origin.y = clampf(origin.y, 0., view.y - extent.y)
	return Rect2(origin, extent)


func _layout() -> void:
	if size.x <= 0 or size.y <= 0:
		return
	var view := Rect2(Vector2.ZERO, size)
	var usable := view
	if OS.get_name() == "Android":
		var safe := DisplayServer.get_display_safe_area()
		var pixel := DisplayServer.window_get_size()
		if safe.has_area() and pixel.x > 0 and pixel.y > 0:
			var ratio := size / Vector2(pixel)
			var inset := Rect2(Vector2(safe.position) * ratio, Vector2(safe.size) * ratio)
			if view.intersects(inset):
				usable = view.intersection(inset)
	var frame := content_rect(size, usable)
	var factor := frame.size.x / 720.
	surface.scale = Vector2.ONE * factor
	surface.size = Vector2(720, frame.size.y / factor)
	surface.position = frame.position
	front.size = surface.size
	safe_top = maxf(0., (usable.position.y - frame.position.y) / factor)
	safe_bottom = maxf(0., (frame.end.y - usable.end.y) / factor)
	chart.position = Vector2(0, safe_top + 193)
	chart.size = Vector2(720, surface.size.y - safe_bottom - 301 - chart.position.y)
	chart.constrain()
	movement.position = chart.position
	movement.size = chart.size
	sky.size = surface.size
	image_plane.size = surface.size
	backing.size_2d_override = Vector2i(surface.size.round())
	var sample_scale: float = clampf(float(DisplayServer.window_get_size().x) / 720.0, 1.0, 1.5)
	backing.size = Vector2i((surface.size * sample_scale).round())
	repaint = true


func _page(to: String, push := false) -> void:
	if push:
		stack.append(page)
	page = to
	repaint = true
	age = 0
	chart.visible = page in ["game", "plan", "pause", "results"]
	if page == "plan" or page == "game":
		stack.clear()
	if page in ["missions", "title"]:
		stack.clear()
		radio.region(db.regions[0])
	if page == "help":
		guide_page = 0
	if page == "pause" and not suspended:
		_save()
	radio.danger = false
	_reset_touch()
	notice_time = 0
	front.queue_redraw()


func _prepare(level: Dictionary, code: int) -> void:
	sim = Sim.new(level, code)
	chart.bind(sim)
	selected = ""
	accumulator = 0
	interpolation = 0
	finish_wait = 0
	next_save = 200
	ticker_time = 0
	flash = 0
	rate = 1
	effects.clear()
	region_index = db.regions.find(level.region)
	if region_index < 0:
		for i in db.regions.size():
			if db.regions[i].id == level.region.id:
				region_index = i
	radio.region(level.region)
	_page("game")


func _begin(index: int, code := -1) -> void:
	profile.session = {}
	profile.last = index
	bank = 0
	if code < 0:
		code = db.default_seed(index)
	_prepare(db.missions[index], code)
	vault.flush()


func _series(index: int, code: int, carry := 0) -> void:
	var m = db.endless(index, code)
	bank = carry
	profile.session = {}
	_prepare(m, m.deal)
	vault.flush()


func _continue() -> void:
	var session: Dictionary = profile.session
	if not session.is_empty():
		bank = session.bank
		var level: Dictionary = db.missions[session.number]
		if session.shift > 0:
			level = db.endless(session.shift - 1, session.series)
		_prepare(level, session.code)
		if sim.replay(session):
			next_save = sim.tick + 200
			if sim.running:
				_page("plan")
			return
	_begin(profile.open)


func _save() -> void:
	if sim and not sim.over and page not in ["title", "missions"]:
		vault.suspend(sim, bank)
	else:
		vault.flush()


func _notification(what: int) -> void:
	if not is_node_ready():
		return
	match what:
		NOTIFICATION_WM_GO_BACK_REQUEST:
			# Android 16 can send the key and the activity callback for a
			# single press. In-game taps always call back() directly.
			var now := Time.get_ticks_msec()
			if now - last_system_back >= BACK_INTERVAL_MS:
				last_system_back = now
				back()
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT:
			if not suspended:
				suspended = true
				radio.set_suspended(true)
				if page in ["game", "plan"] and sim and sim.running:
					_page("pause")
				_save()
				_reset_touch()
		NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN:
			suspended = false
			radio.set_suspended(false)
			# Android can change its insets without resizing the window.
			_layout.call_deferred()
		NOTIFICATION_WM_CLOSE_REQUEST:
			_shutdown()


func _shutdown() -> void:
	_save()
	radio.silence()
	suspended = true
	await get_tree().create_timer(.16).timeout
	get_tree().quit()


func back() -> void:
	if not stack.is_empty():
		_page(stack.pop_back())
		return
	match page:
		"title":
			_shutdown()
		"game":
			if not sim.over:
				if selected:
					selected = ""
				else:
					_page("pause")
		"plan":
			_page("pause")
		"pause":
			_page("game")
		"results":
			_page("missions")
		_:
			_page("title")


func _process(delta: float) -> void:
	if suspended:
		return
	var dt := minf(delta, .25)
	age += dt
	notice_time = maxf(0, notice_time - dt)
	if flash > 0:
		repaint = true
	flash = maxf(0, flash - dt * 2.7)
	if not fingers.is_empty():
		hold_time = (Time.get_ticks_msec() - press_started) * .001
	if page in ["game", "title", "missions"]:
		world_time += dt
	if page == "game":
		ticker_time = maxf(0, ticker_time - dt)
		if sim.running:
			accumulator += dt * rate
			while accumulator >= Sim.STEP and sim.running:
				accumulator -= Sim.STEP
				sim.step()
				_cues()
			interpolation = clampf(accumulator / Sim.STEP, 0, 1)
			if sim.running and sim.tick >= next_save:
				next_save = sim.tick + 200
				_save()
		if sim.over:
			finish_wait -= dt
			if finish_wait <= 0:
				_page("results")
				radio.play("win" if sim.won else "loss", 0, true)
		var event := incident()
		radio.danger = not event.is_empty() and event.kind in Director.ENEMY and sim.running
		for i in range(effects.size() - 1, -1, -1):
			effects[i].age += dt
			if effects[i].age >= effects[i].life:
				effects.remove_at(i)
	_refresh()


func _refresh() -> void:
	movement.visible = page in ["game", "plan"]
	sky.visible = page == "title"
	if movement.visible:
		movement.queue_redraw()
	if sky.visible and prefs.motion:
		sky.queue_redraw()
	var stamp := (
		page
		+ press
		+ selected
		+ preview
		+ str(hold_time * 1000 >= SURVEY_MS)
		+ str(notice_time > 0)
		+ str(ticker_time > 0)
	)
	if sim != null and page == "game" and sim.running:
		# Clock, warning and queue status need at most two redraws a second.
		stamp += str(sim.tick / 5) + str(sim.messages.size()) + str(sim.learned.size())
		var e := incident()
		if e:
			stamp += str(ceili(float((e.hit if sim.tick < e.hit else e.end) - sim.tick) / 10))
	if page == "results" and prefs.motion and age < 1.12:
		stamp += str(int(age * 12))
	if stamp != last_stamp or repaint:
		last_stamp = stamp
		repaint = false
		front.queue_redraw()
		if chart.visible:
			chart.queue_redraw()
		backing.render_target_update_mode = SubViewport.UPDATE_ONCE


func tell(words: String, seconds := 2.0) -> void:
	repaint = true
	notice = words
	notice_time = seconds


func _ticker(lead: String, info: String, c := Front.MINT, span := 2.) -> void:
	ticker_lead = lead
	ticker_text = info
	ticker_tint = c
	ticker_time = span


func _effect(key: String, tint: Color, words := "", duration := .67) -> void:
	if words:
		# A burst can land and expire two different letters at one flag.
		for previous in effects:
			if previous.key == key:
				previous.words = ""
	if effects.size() >= 22:
		effects.pop_front()
	effects.append({"key": key, "tint": tint, "words": words, "age": 0.0, "life": duration})


func _cues() -> void:
	for e in sim.cues:
		if e[0] not in ["hop", "weak"]:
			repaint = true
		var key: String = e[1]
		if e[0] == "send" and e[2] in sim.level.must:
			radio.play("last_call", 0, true)
			_effect(key, Front.HONEY, "FINAL CALL", .82)
		elif e[0] not in ["win", "loss"]:
			radio.react(e)
		match e[0]:
			"place", "hop":
				_effect(key, Front.MINT)
			"send":
				if e[2] in sim.level.must:
					_ticker(
						"FINAL CALL   /   COASTWATCH",
						"Get this one home to finish the shift.",
						Front.HONEY,
						2.3
					)
				elif e[2] == 1:
					_ticker(
						"FLOOD   /   FIRST CALL",
						"Your first packet fans out. Watch for the reply.",
						Front.MINT,
						2.35
					)
			"deliver", "rescue":
				var colour := Front.HONEY if e[3] == "priority" else Front.MINT
				var saved: bool = e[0] == "rescue"
				_effect(key, colour, "RESCUED" if saved else "+1  DELIVERED", 1.14)
				var d: Dictionary = sim.last_delivery
				var words: String = "Direct line • %.1fs to %s" % [d.ms / 1000.0, sim.label(key)]
				if not d.direct:
					words = "Path learned. The next letter can go direct."
				if sim.level.number == 0 and d.id == 2:
					words = "Mint letters carry mail. Gold diamonds are urgent."
				_ticker("CALL %02d   /   RECEIVED" % e[2], words, colour, 2.0)
				if saved and prefs.motion:
					flash = .94
			"guard", "filter":
				_effect(key, Front.MINT, "GUARDED" if e[0] == "guard" else "FILTERED", 1.05)
				_ticker("CELL CONNECTED", sim.label(key) + " is protected.", Front.MINT, 1.85)
			"held":
				_effect(key, Front.RED, "HELD", .98)
				ticker_time = 0.
			"lost":
				_effect(key, Front.RED, "DROPPED", 1.2)
				_ticker("CALL %02d   /   DROPPED" % e[2], e[3] + ". Try a backup line.", Front.RED, 2.4)
			"down", "jam":
				for k in key:
					_effect(k, Front.RED, "OFFLINE" if e[0] == "down" else "QUEUE", .88)
			"mark":
				ticker_time = 0
			"online":
				_effect(key, Front.MINT, "ONLINE", .95)
			"win", "loss":
				finish_wait = 1.48 if sim.won else .92
				if sim.won and prefs.motion:
					flash = .94
				vault.finish(sim, bank)
	sim.cues.clear()


func action_target() -> String:
	var primary := incident()
	if primary and primary.kind not in ["tide", "volunteer"]:
		for k in primary.at:
			if k in sim.built and not sim.guarded(k):
				return k
	for e in sim.events:
		if not e.locked or sim.tick >= e.end or e.kind in ["tide", "volunteer"]:
			continue
		for k in e.at:
			if k in sim.built and not sim.guarded(k):
				return k
	return ""


func incident() -> Dictionary:
	if sim == null or not sim.running:
		return {}
	var candidate: Dictionary = {}
	for e in sim.events:
		if not e.locked or sim.tick >= e.end:
			continue
		if e.kind == "volunteer":
			if candidate.is_empty() and sim.tick < e.hit + 34:
				candidate = e
			continue
		for k in e.at:
			if k in sim.built and (e.kind == "tide" or not sim.guarded(k)):
				if e.kind == "cutter" or candidate.is_empty() or candidate.kind == "volunteer":
					candidate = e
	return warning_window(candidate)


func warning_window(event: Dictionary) -> Dictionary:
	# A squall and a Cutter can hit one relay a few ticks apart. Both
	# the chart and the radio panel count to the first outage, then to
	# the last recovery. Never expose a card before its warning.
	if event.get("kind", "") == "cutter":
		for other in sim.events:
			if other.kind != "squall" or not other.locked or other.at != event.at:
				continue
			if other.end <= sim.tick or other.end <= event.hit or event.end <= other.hit:
				continue
			var combined := event.duplicate()
			combined.hit = mini(event.hit, other.hit)
			combined.end = maxi(event.end, other.end)
			combined.squall = true
			return combined
	return event


func _command(what: String, key := "", dest := "") -> bool:
	if not sim.command(what, key, dest):
		return false
	_cues()
	selected = ""
	if sim.running and what != "start":
		next_save = sim.tick + 200
		_save()
	return true


func _do(id: String) -> void:
	repaint = true
	if id == "" or (page == "game" and sim.over):
		return
	if id not in ["guard", "resend", "start", "undo", "test_audio"] and not id.begins_with("flip_"):
		radio.play("tap")
	match id:
		"back":
			back()
		"play":
			_continue()
		"settings", "credits", "help":
			_page(id, true)
		"brief":
			_page("help", true)
		"guide_flip":
			guide_page = 1 - guide_page
		"missions":
			if page == "pause":
				_save()
				sim = null
			if page == "title":
				region_index = db.regions.find(db.missions[profile.open].region)
			_page("missions")
		"locked":
			tell("Finish the previous mission to open this one.")
		"region_next", "region_prev":
			region_index = posmod(region_index + (1 if id == "region_next" else -1), db.regions.size())
		"endless":
			deal = randi_range(0, db.DECK_SIZE - 1)
			_page("endless", true)
		"deal_start":
			_series(0, deal)
		"deal_shuffle":
			deal = (deal + randi_range(1, db.DECK_SIZE - 1)) % db.DECK_SIZE
		"deal_record":
			if profile.best_seed >= 0:
				deal = profile.best_seed
		"deal_prev":
			deal = posmod(deal - 1, db.DECK_SIZE)
		"deal_next":
			deal = (deal + 1) % db.DECK_SIZE
		"fit":
			chart.fit()
		"undo":
			_command("undo")
		"start":
			if _command("start"):
				_save()
		"pause":
			selected = ""
			_page("game" if page == "plan" else "pause")
		"resume":
			_page("game")
		"plan":
			ticker_time = 0
			_page("plan")
		"guard":
			if action_target():
				_command("guard", action_target())
		"resend":
			_command("resend")
		"pace":
			rate = rate % 3 + 1
		"retry", "fresh":
			if sim.level.has("endless"):
				if id == "fresh":
					_series(0, (int(sim.level.shift_seed) + randi_range(1, db.DECK_SIZE - 1)) % db.DECK_SIZE)
				elif sim.over and not sim.won:
					_series(0, sim.level.shift_seed)
				else:
					_series(sim.level.endless - 1, sim.level.shift_seed, bank)
			else:
				_begin(sim.level.number, db.fresh_seed(sim.seed_code) if id == "fresh" else sim.seed_code)
		"next":
			if sim.level.has("endless"):
				_series(sim.level.endless, sim.level.shift_seed, bank + sim.score())
			elif sim.level.number + 1 >= db.missions.size():
				_page("missions")
			else:
				_begin(sim.level.number + 1)
		"test_audio":
			if prefs.mute:
				tell("Muted. Turn off Mute all to listen.")
			elif prefs.effects == 0:
				tell("Raise Effects to hear the test.")
			else:
				radio.play("rescue", 0, true)
		"fps":
			prefs.fps = 30 if prefs.fps == 60 else 60
			Engine.max_fps = prefs.fps
			vault.flush()
		_:
			if id.begins_with("mission_"):
				var n := int(id.trim_prefix("mission_"))
				if profile.session.get("number", -1) == n and profile.session.get("shift", 0) == 0:
					_continue()
				else:
					_begin(n)
			elif id.begins_with("flip_"):
				var k := id.trim_prefix("flip_")
				prefs[k] = not prefs[k]
				radio.apply(prefs)
				if k == "haptic":
					radio.bump()
				radio.play("tap")
				vault.flush()


func description(k: String) -> String:
	if sim.terrain[k].has("note"):
		return sim.terrain[k].note
	match sim.kind(k):
		"town":
			return "Destination flag. Received %d. Towns don’t relay mail." % sim.arrived[k]
		"source":
			return "Your station. All letters launch from here."
		"tide":
			return "Crossing • 1 kit. Goes offline at high tide."
		"guest":
			return "A volunteer. This free relay opens during the shift."
		"safe":
			return "Sheltered • 1 kit. Out of the squall, still vulnerable to power cuts."
		"peak":
			return "Peak • 2 kit. Exposed to the weather."
		"exposed":
			return "Exposed • 1 kit. Watch for the Cutter and storms."
	return "Rooftop • 1 kit. Tap to install your repeater."


func _site(key: String) -> void:
	if key == "" or sim.over:
		selected = ""
		return
	if sim.kind(key) in ["source", "town", "guest"]:
		tell(description(key), 2.7)
		return
	if key in sim.built:
		if selected == key:
			if not sim.running:
				_command("lift", key)
			selected = ""
		elif (
			sim.running
			and not sim.hazard(key, true).is_empty()
			and sim.hazard(key, true).kind != "tide"
			and sim.cells > 0
		):
			_command("guard", key)
		elif sim.running and sim.moves <= 0:
			tell("No moves left. This mast stays here.")
		else:
			selected = key
			radio.play("tap")
	else:
		if sim.running and sim.moves <= 0:
			tell("No moves left.")
			return
		if selected and _command("move", selected, key):
			return
		if not selected and _command("place", key):
			return
		tell("Needs %d kit. Tap a mast to move it." % sim.cost(key))


func _adjust(id: String, p: Vector2) -> void:
	var k := id.trim_prefix("slider_")
	prefs[k] = clampi(roundi((p.x - 301) / 14.3) * 5, 0, 100)
	radio.apply(prefs)


func _input(ev: InputEvent) -> void:
	if suspended:
		return
	if ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode == KEY_ESCAPE:
		back()
		return
	# Android supplies genuine touch events. Ignore any secondary synthetic mice.
	if ev is InputEventScreenTouch:
		var p := _local(ev.position)
		if ev.canceled:
			_reset_touch()
		elif ev.pressed and ev.long_press:
			# Godot Android forwards the system's long-press recognition as
			# another DOWN. Never turn this into a fresh placement gesture.
			if ev.index == source_finger and fingers.has(ev.index):
				press_started = mini(press_started, Time.get_ticks_msec() - SURVEY_MS)
		elif ev.pressed:
			_down(ev.index, p)
		else:
			_up(ev.index, p)
	elif ev is InputEventScreenDrag:
		_drag(ev.index, _local(ev.position))
	elif OS.get_name() != "Android":
		if ev is InputEventMouseButton:
			var p := _local(ev.position)
			if ev.button_index == MOUSE_BUTTON_LEFT:
				if ev.pressed:
					_down(0, p)
				else:
					_up(0, p)
			elif (
				ev.pressed
				and chart.visible
				and ev.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]
			):
				chart.pinch(
					1.18 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else 1 / 1.18,
					p - chart.position,
					p - chart.position
				)
		elif ev is InputEventMouseMotion and ev.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_drag(0, _local(ev.position))


func _local(pos: Vector2) -> Vector2:
	return (pos - surface.position) / surface.scale


func _reset_touch() -> void:
	press = ""
	preview = ""
	fingers.clear()
	dragged = false
	gesture = false
	source_finger = -1
	hold_time = 0


func _down(id: int, p: Vector2) -> void:
	repaint = true
	# A new gesture ends the previous tooltip. Otherwise a quick placement
	# after a survey can still be labelled as an empty site.
	notice_time = 0.0
	fingers[id] = p
	if fingers.size() >= 2:
		gesture = true
		dragged = true
		preview = ""
		press = ""
		return
	source_finger = id
	down = p
	hold_time = 0
	press_started = Time.get_ticks_msec()
	press = front.hit(p)
	if press.begins_with("slider_"):
		_adjust(press, p)
	if page in ["game", "plan"] and press == "":
		preview = chart.locate(p - chart.position)


func _drag(id: int, p: Vector2) -> void:
	repaint = true
	if not fingers.has(id):
		return
	var prev: Vector2 = fingers[id]
	fingers[id] = p
	if fingers.size() == 2 and page in ["game", "plan"]:
		var other: Vector2 = fingers[fingers.keys()[1] if fingers.keys()[0] == id else fingers.keys()[0]]
		if not chart.get_rect().has_point(other):
			return
		var old := maxf(20, prev.distance_to(other))
		chart.pinch(
			p.distance_to(other) / old,
			(other + prev) * .5 - chart.position,
			(other + p) * .5 - chart.position
		)
		return
	if fingers.size() != 1 or id != source_finger:
		return
	if press.begins_with("slider_"):
		_adjust(press, p)
		return
	if p.distance_to(down) > 18 or gesture:
		dragged = true
		preview = ""
	if dragged and page in ["game", "plan"] and chart.get_rect().has_point(down) and chart.zoom > 1.01:
		chart.pan += p - prev
		chart.constrain()


func _up(id: int, p: Vector2) -> void:
	repaint = true
	if not fingers.has(id):
		return
	fingers.erase(id)
	if not fingers.is_empty():
		return
	var button := press
	var key := preview
	var tap := not gesture and not dragged and source_finger == id and p.distance_to(down) < 28
	var swiped := dragged and not gesture
	var long_press := Time.get_ticks_msec() - press_started >= SURVEY_MS
	var start := down
	_reset_touch()
	if button.begins_with("slider_"):
		vault.flush()
		radio.play("tap")
	elif tap:
		if button and front.hit(p) == button:
			_do(button)
		elif button == "" and page in ["game", "plan"] and chart.get_rect().has_point(start):
			if long_press and key:
				tell(description(key), 2.5)
			else:
				_site(key)
	elif swiped and page == "missions" and absf(p.x - start.x) > 125:
		_do("region_prev" if p.x > start.x else "region_next")
