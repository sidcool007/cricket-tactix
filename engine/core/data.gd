extends RefCounted
## Loads authored JSON data (rules, models, teams). Authored numbers are floats
## after parsing; engine code converts explicitly where it needs integers.


static func load_json(path: String) -> Variant:
	var text := FileAccess.get_file_as_string(path)
	assert(text != "", "missing data file: " + path)
	var v = JSON.parse_string(text)
	assert(v != null, "invalid JSON: " + path)
	return v


static func rules(id: String = "t20_v1") -> Dictionary:
	return load_json("res://data/rules/%s.json" % id)


static func model(id: String = "resolution_v2") -> Dictionary:
	return load_json("res://data/models/%s.json" % id)


## Returns {team_id: team_dict} from the sample nations file.
static func nations() -> Dictionary:
	var d: Dictionary = load_json("res://data/teams/nations_v2.json")
	var out := {}
	for t in d.teams:
		var by_id := {}
		for p in t.players:
			by_id[p.id] = p
		out[t.id] = {"id": t.id, "name": t.name, "xi": t.xi, "players": t.players}
	return out


static func conditions(id: String = "balanced") -> Dictionary:
	var d: Dictionary = load_json("res://data/models/conditions_v1.json")
	return d.presets[id].duplicate()


## Runs-still-to-come table used by the AI (see tools/gen_resource_table.gd).
static func resource(id: String = "resource_v1") -> Dictionary:
	return load_json("res://data/ai/%s.json" % id)
