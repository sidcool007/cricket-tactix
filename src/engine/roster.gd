class_name Roster
extends RefCounted
## Player-made roster edits: team names, short codes and player names, layered over the built-in fictional world.
## The built-in content stays fictional; anything real is typed or pasted in by the player on their own device (see docs/ASSET_REGISTER.md).
## Pure functions over plain data, so they can be tested without a screen. Format version 1:
##   {"v": 1, "teams": {"ITN": {"name": "...", "abbr": "ABC"}}, "players": {"ITN03": {"name": "..."}}}

const VERSION := 1
const MAX_NAME := 24
const MAX_TEAM := 22
const MAX_TEXT := 60000          # a paste larger than this is not a roster

static func empty() -> Dictionary:
	return {"v": VERSION, "teams": {}, "players": {}}

static func clean(s: String, max_len: int) -> String:
	## A name with control characters removed, runs of spaces collapsed and the length limited. "" if nothing readable is left.
	var out := ""
	var last_space := true
	for i in s.length():
		var ch := s.substr(i, 1)
		var code := s.unicode_at(i)
		if code < 32 or code == 127 or (code >= 0x80 and code < 0xA0) or code == 0x200B or code == 0x202E or code == 0x2066 or code == 0x2067:
			continue                                   # control characters and invisible direction marks
		if ch == " " or ch == "\t":
			if last_space:
				continue
			last_space = true
			out += " "
			continue
		last_space = false
		out += ch
	out = out.strip_edges()
	if out.length() > max_len:
		out = out.left(max_len).strip_edges()
	var has_letter := false
	for i in out.length():
		var c := out.unicode_at(i)
		if (c >= 65 and c <= 90) or (c >= 97 and c <= 122) or c >= 0xC0:
			has_letter = true
			break
	return out if has_letter else ""

static func clean_abbr(s: String) -> String:
	var out := ""
	for i in s.length():
		var c := s.unicode_at(i)
		if (c >= 65 and c <= 90) or (c >= 48 and c <= 57):
			out += s.substr(i, 1)
		elif c >= 97 and c <= 122:
			out += s.substr(i, 1).to_upper()
	return out.left(4) if out.length() >= 2 else ""

static func apply(world: Array, ov: Dictionary) -> Array:
	## Returns the world with the edits applied (the input is not modified). Unknown ids and invalid values are skipped.
	var out: Array = world.duplicate(true)
	var teams: Dictionary = ov.get("teams", {})
	var players: Dictionary = ov.get("players", {})
	for t in out:
		var te: Dictionary = teams.get(t.id, {})
		if te.has("name"):
			var n := clean(String(te.name), MAX_TEAM)
			if n != "":
				t["name"] = n
		if te.has("abbr"):
			var a := clean_abbr(String(te.abbr))
			if a != "":
				t["abbr"] = a
		for p in t.squad:
			var pe: Dictionary = players.get(p.id, {})
			if pe.has("name"):
				var pn := clean(String(pe.name), MAX_NAME)
				if pn != "":
					p["name"] = pn
	return out

static func diff(world: Array, edited: Array) -> Dictionary:
	## The minimal overrides that turn `world` into `edited` (what is saved in the profile).
	var ov := empty()
	for i in world.size():
		var a: Dictionary = world[i]
		var b: Dictionary = edited[i]
		var te := {}
		if String(a.name) != String(b.name):
			te["name"] = String(b.name)
		if String(a.abbr) != String(b.abbr):
			te["abbr"] = String(b.abbr)
		if not te.is_empty():
			ov.teams[a.id] = te
		for k in a.squad.size():
			if String(a.squad[k].name) != String(b.squad[k].name):
				ov.players[a.squad[k].id] = {"name": String(b.squad[k].name)}
	return ov

static func to_text(world: Array) -> String:
	## Every team and player of the given (effective) world as an editable file; paste it back after changing the names.
	var ov := empty()
	for t in world:
		ov.teams[t.id] = {"name": String(t.name), "abbr": String(t.abbr)}
		for p in t.squad:
			ov.players[p.id] = {"name": String(p.name)}
	return JSON.stringify(ov, "  ")

static func from_text(text: String, base: Array) -> Dictionary:
	## Validates pasted text. {"ok": bool, "error": String, "overrides": Dictionary, "changed": int, "ignored": int}.
	## Nothing is applied here: a rejected paste changes nothing at all.
	var res := {"ok": false, "error": "", "overrides": empty(), "changed": 0, "ignored": 0}
	var t := text.strip_edges()
	if t == "":
		res.error = "Nothing to paste. Copy a roster first."
		return res
	if t.length() > MAX_TEXT:
		res.error = "That text is too long to be a roster."
		return res
	var parsed = JSON.parse_string(t)
	if typeof(parsed) != TYPE_DICTIONARY:
		res.error = "That is not a roster file."
		return res
	if not parsed.has("v") or int(parsed.v) != VERSION:
		res.error = "This roster uses format %s; this game reads format %d." % [str(parsed.get("v", "?")), VERSION]
		return res
	var ids_t := {}
	var ids_p := {}
	for te in base:
		ids_t[te.id] = te
		for p in te.squad:
			ids_p[p.id] = true
	var ov := empty()
	var changed := 0
	var ignored := 0
	var pt = parsed.get("teams", {})
	var pp = parsed.get("players", {})
	if typeof(pt) != TYPE_DICTIONARY or typeof(pp) != TYPE_DICTIONARY:
		res.error = "The roster file is damaged (teams and players must be lists of entries)."
		return res
	for id in pt:
		if not ids_t.has(id):
			ignored += 1
			continue
		var e = pt[id]
		if typeof(e) != TYPE_DICTIONARY:
			res.error = "Team %s has an unreadable entry." % str(id)
			return res
		var out_e := {}
		if e.has("name"):
			var n := clean(String(e.name), MAX_TEAM)
			if n == "":
				res.error = "Team %s needs a name with letters in it." % str(id)
				return res
			out_e["name"] = n
		if e.has("abbr"):
			var a := clean_abbr(String(e.abbr))
			if a == "":
				res.error = "Team %s needs a code of 2 to 4 letters or digits." % str(id)
				return res
			out_e["abbr"] = a
		if not out_e.is_empty():
			ov.teams[id] = out_e
			changed += 1
	for id in pp:
		if not ids_p.has(id):
			ignored += 1
			continue
		var e2 = pp[id]
		if typeof(e2) != TYPE_DICTIONARY or not e2.has("name"):
			res.error = "Player %s has an unreadable entry." % str(id)
			return res
		var pn := clean(String(e2.name), MAX_NAME)
		if pn == "":
			res.error = "Player %s needs a name with letters in it." % str(id)
			return res
		ov.players[id] = {"name": pn}
		changed += 1
	res.ok = true
	res.overrides = ov
	res.changed = changed
	res.ignored = ignored
	return res
