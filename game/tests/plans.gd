extends RefCounted

const Sim = preload("res://core/mesh.gd")
const TACTICS = [
	["A", "B", "AB"],
	["AC", "ABC", "BDC", "BC"],
	["AB", "CDE", "ABCDE"],
	["DC", "DE", "ADE", "AC"],
	["AC", "ABDE", "BC", "ACDE"],
	["AB", "EC", "ABEC", "ADF"],
	["AB", "CDE", "ABCDE"],
	["ACF", "BDE", "BD", "ABCDE"],
	["BDGE", "ACD", "ABCDE", "ACDGE", "BACDG", "ACBEG"],
	["AB", "ACF", "DCEF", "ABDCF"],
	["ACD", "ABDE", "ACE", "ACDE"],
	["ABDEF", "ACDFB", "ACDEF", "BCDEF", "ACF", "BCF"]
]


static func act(sim, strategy := 1) -> void:
	# Like a player, inspect only visible warnings, held envelopes and
	# local queues. No read of a future target or direct state mutation.
	for key in sim.built:
		var incident = sim.hazard(key, true)
		if incident.is_empty() or incident.kind == "tide":
			continue
		if incident.hit - sim.tick <= 46 and incident.hit - sim.tick >= -50:
			if strategy == 2 and not key in str(sim.learned.values()):
				continue
			if sim.cells > 0:
				sim.command("guard", key)
	if sim.retries > 0:
		var p = sim.rescue_choice()
		if not p.is_empty() and (p.held or ("clogged" in p.cause and p.expires - sim.tick < 82)):
			if sim.connected(p.to) and (p.urgent or p.expires - sim.tick < 78):
				sim.command("resend")


static func play(m: Dictionary, code: int, route: String, strategy := 1):
	var sim = Sim.new(m, code)
	for key in route:
		if not sim.command("place", key):
			return null
	if not sim.command("start"):
		return null
	while not sim.over and sim.tick < 4000:
		sim.step()
		if strategy and sim.tick % 7 == 0:
			act(sim, strategy)
	return sim
