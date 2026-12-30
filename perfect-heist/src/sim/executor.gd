## Executor: validates, compiles and runs a plan to completion; produces a Result with a debrief.
extends RefCounted

const Simulation = preload("res://src/sim/simulation.gd")
const PlanValidator = preload("res://src/sim/plan_validator.gd")

## Returns {valid, errors, outcome, ticks, cause, events, trace, debrief}
static func run(mission, plan) -> Dictionary:
	var errs := PlanValidator.validate(mission, plan)
	if not errs.is_empty():
		return {"valid": false, "errors": errs, "outcome": "invalid"}
	var sim = Simulation.new(mission)
	for prim in plan.compile(mission):
		sim.step(prim)
		if sim.done:
			break
	if not sim.done:
		sim.cause = {"reason": "plan_ended", "tick": sim.tick}
		sim.outcome = "failure"
	return {
		"valid": true, "errors": [], "outcome": sim.outcome, "ticks": sim.tick,
		"cause": sim.cause, "events": sim.events, "trace": sim.trace,
		"debrief": debrief(sim),
	}

static func debrief(sim) -> Dictionary:
	var d := {"succeeded": [], "failed": [], "first_mistake": "", "timeline": [], "suggestion": ""}
	if sim.has_key:
		d["succeeded"].append("Keycard acquired.")
	for cam in sim.cameras:
		if cam.disabled:
			d["succeeded"].append("Camera %s disabled." % cam.id)
	if sim.target_acquired:
		d["succeeded"].append("Target acquired.")
	for e in sim.events:
		if e["type"] in ["sighted", "detected", "contact"]:
			d["timeline"].append("Tick %d: %s (%s)" % [e["tick"], e["type"], e.get("guard", "")])
	if sim.outcome == "success":
		d["succeeded"].append("Extracted at tick %d." % sim.tick)
		return d
	var c: Dictionary = sim.cause
	match c.get("reason", ""):
		"detected":
			d["failed"].append("Detected by %s %s at tick %d: you were at (%d,%d), distance %d from it; suspicion %d -> %d (limit %d)." % [
				c.get("kind", "guard"), c["guard"], c["tick"], c["player_pos"].x, c["player_pos"].y, c["dist"],
				c["suspicion_before"], c["suspicion_after"], sim.mission.suspicion_threshold])
			for e in sim.events:
				if e["type"] == "sighted" and e.get("guard", "") == c["guard"]:
					d["first_mistake"] = "First sighted by %s at tick %d at (%d,%d)." % [c["guard"], e["tick"], e["player_pos"].x, e["player_pos"].y]
					break
			d["suggestion"] = "Inspect %s's %s and view cone around tick %d, then change your route or timing." % [c["guard"], "rotation" if c.get("kind", "") == "camera" else "patrol", c["tick"]]
		"contact":
			d["failed"].append("Physical contact with %s at tick %d at (%d,%d)." % [c["guard"], c["tick"], c["player_pos"].x, c["player_pos"].y])
			d["first_mistake"] = "You were standing on %s's patrol path at (%d,%d) when it arrived." % [c["guard"], c["player_pos"].x, c["player_pos"].y]
			d["suggestion"] = "%s's patrol passes through this cell; wait or take another route." % c["guard"]
		"exit_without_target":
			d["failed"].append("You reached the exit without the target.")
		"plan_ended":
			d["failed"].append("The plan ended without extracting.")
		"timeout":
			d["failed"].append("Mission time limit reached.")
		_:
			d["failed"].append("Failed: %s." % c.get("reason", "unknown"))
	return d
