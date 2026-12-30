## Preview: where guards and cameras are at an arbitrary tick, with no player involved. Powers the planning-phase
## "study the patrol" scrubber. Uses the same Guard/Camera classes as the simulation, so it can never disagree with it.
extends RefCounted

static func snapshot(mission, tick: int) -> Dictionary:
	var guards: Array = mission.make_guards()
	var cams: Array = mission.make_cameras()
	for i in tick:
		for g in guards:
			g.advance(mission.grid)
		for c in cams:
			c.advance()
	var gs := []
	for g in guards:
		gs.append(g.snapshot())
	var cs := []
	for c in cams:
		cs.append(c.snapshot())
	return {"tick": tick, "guards": gs, "cameras": cs}
