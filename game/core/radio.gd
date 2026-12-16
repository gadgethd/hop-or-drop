extends Node

## Persistent transport players avoid a click at a scene change. Two pairs
## of stems crossfade. No audio clock drives the mesh or vice versa.
const BUSES = ["Music", "Effects", "Ambient"]
const TUNING = [1.0, 1.12246, 1.25992, 1.49831, 1.68179, 2.0]
var bank: Dictionary
var effects := {}
var beds := []
var voices := []
var enemy: AudioStreamPlayer
var options: Dictionary
var suspended := false
var danger := false
var attenuate := 0.0
var cooling := {}
var on_air := 0
var regional := ""
var master_peak := -80.0
var current_danger := 0.0


func prepare(prefs: Dictionary) -> void:
	bank = JSON.parse_string(FileAccess.get_file_as_string("res://audio/bank.json"))
	for bus in BUSES:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = -1.6
	limiter.release = .12
	AudioServer.add_bus_effect(0, limiter)
	for id in bank:
		if not bank[id].loop:
			effects[id] = load("res://audio/" + bank[id].file)
	for i in 10:
		voices.append(_player("Effects"))
	for i in 2:
		beds.append([_player("Music"), _player("Ambient"), 0.0])
	enemy = _player("Music")
	enemy.stream = _loop("score_blackout")
	apply(prefs)


func _player(bus: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	add_child(p)
	p.bus = bus
	p.volume_db = -80
	p.max_polyphony = 1
	return p


func _loop(key: String) -> AudioStream:
	var stream: AudioStreamOggVorbis = load("res://audio/" + bank[key].file)
	stream.loop = true
	return stream


func apply(prefs: Dictionary) -> void:
	options = prefs
	for bus in BUSES:
		var level: float = float(options[bus.to_lower()]) / 100.0
		var index := AudioServer.get_bus_index(bus)
		AudioServer.set_bus_volume_db(index, linear_to_db(maxf(level, .0001)))
		AudioServer.set_bus_mute(index, level <= 0)
	AudioServer.set_bus_mute(0, suspended or options.mute)


func region(pack: Dictionary) -> void:
	if regional == pack.id:
		return
	regional = pack.id
	on_air = 1 - on_air
	var pair: Array = beds[on_air]
	pair[0].stream = _loop("score_" + pack.music)
	pair[1].stream = _loop("air_" + pack.ambience)
	pair[2] = 0.0
	for i in 2:
		pair[i].volume_db = -80
		pair[i].play()


func set_suspended(value: bool) -> void:
	suspended = value
	AudioServer.set_bus_mute(0, value or options.get("mute", false))
	for p in get_children():
		if p is AudioStreamPlayer:
			p.stream_paused = value


func play(key: String, variant := 0, urgent := false) -> void:
	if options.mute or suspended or options.effects == 0 or not effects.has(key):
		return
	if cooling.get(key, 0.0) > 0:
		return
	var slot := -1
	var eligible := [0, 1, 2] if key in ["hop", "send", "weak", "deliver"] else [3, 4, 5, 6]
	if urgent:
		eligible = [7, 8, 9]
	for i in eligible:
		if not voices[i].playing:
			slot = i
			break
	if slot < 0 and not urgent:
		return
	if slot < 0:
		slot = 9
	if urgent:
		attenuate = 1.2
	cooling[key] = .12 if key in ["hop", "weak", "send"] else .06
	var p: AudioStreamPlayer = voices[slot]
	p.stream = effects[key]
	p.pitch_scale = TUNING[clampi(variant, 0, TUNING.size() - 1)] if key == "hop" else 1.0
	p.volume_db = -.8 if urgent else (-7.5 if attenuate > 0 else -2.4)
	p.play()


func react(cue: Array) -> void:
	var name: String = cue[0]
	match name:
		"mark":
			if cue[3] in ["cutter", "ghost", "push"]:
				play("radio")
			play(cue[3], 0, true)
		"place", "guard", "filter", "resend":
			bump()
			play(name, 0, name != "place")
		"hop":
			play("hop", cue[2] - 1)
		"win", "loss", "rescue", "held", "lost", "down":
			play(name, 0, true)
		"deliver":
			play("deliver", 0, cue[3] == "priority")
		"jam":
			play("weak")
		"evaded":
			play("online")
		"departed":
			play("undo")
		_:
			play(name)


func bump() -> void:
	if not options.haptic or suspended or not Engine.has_singleton("AndroidRuntime"):
		return
	# Ask the view for VIRTUAL_KEY feedback. Respects the system's touch
	# setting and requires no VIBRATE permission or direct device control.
	var android = Engine.get_singleton("AndroidRuntime")
	var activity = android.getActivity()
	if activity != null:
		var touch = func():
			var view = activity.getWindow().getDecorView()
			view.performHapticFeedback(1)
		activity.runOnUiThread(android.createRunnableFromGodotCallable(touch))


func _process(delta: float) -> void:
	if suspended or beds.size() != 2:
		return
	for k in cooling:
		cooling[k] = maxf(0.0, cooling[k] - delta)
	attenuate = maxf(attenuate - delta, 0)
	var duck := 1.0 - .61 * minf(1.0, attenuate * 2.2)
	current_danger = move_toward(current_danger, float(danger), delta * .76)
	if danger and not enemy.playing:
		enemy.play()
	enemy.volume_linear = .67 * current_danger * duck
	if not danger and current_danger <= 0 and enemy.playing:
		enemy.stop()
	for i in 2:
		var pair: Array = beds[i]
		pair[2] = move_toward(pair[2], float(i == on_air), delta * .91)
		pair[0].volume_linear = pair[2] * .58 * duck * (1.0 - .82 * current_danger)
		pair[1].volume_linear = pair[2] * .55 * duck
		if i != on_air and pair[2] <= 0.0 and pair[0].playing:
			pair[0].stop()
			pair[1].stop()


func silence() -> void:
	suspended = true
	AudioServer.set_bus_mute(0, true)
	for p in get_children():
		if p is AudioStreamPlayer:
			p.stop()
			p.stream = null
