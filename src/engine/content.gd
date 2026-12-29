class_name Content
extends RefCounted
## Original, fictional content (no real teams, players or marks). See docs/ASSET_REGISTER.md.

const WORLD_SEED := 2026121
const TIER_MEAN := 69.5       # team strength gaps are compressed towards the middle: stars and weak links inside a squad matter, but the best side must lose now and then
const TIER_SPREAD := 0.3
const CLASS_SD := 5.0         # spread of individual quality inside a squad (stars and weak links)

const TEAMS := [
	{"id": "ITN", "name": "Indus Titans", "region": "sa", "tier": 76, "c1": "1F5FD1", "c2": "F2A900", "bio": "Deep batting, spin-friendly home tracks."},
	{"id": "ORB", "name": "Outback Redbacks", "region": "oc", "tier": 75, "c1": "F2C500", "c2": "0B6B3A", "bio": "Hard, fast and relentless."},
	{"id": "RLN", "name": "Rose Lions", "region": "eu", "tier": 71, "c1": "C8102E", "c2": "13306E", "bio": "Aggressive power hitters."},
	{"id": "CPK", "name": "Cape Kings", "region": "af", "tier": 70, "c1": "1A8F55", "c2": "F4C300", "bio": "Express pace and sharp fielding."},
	{"id": "ISL", "name": "Island Storm", "region": "ca", "tier": 68, "c1": "7B2145", "c2": "F0B323", "bio": "Explosive on their day."},
	{"id": "FHK", "name": "Fern Hawks", "region": "pc", "tier": 67, "c1": "20262C", "c2": "C9CED6", "bio": "Disciplined seamers, tidy fielders."},
	{"id": "CFL", "name": "Crescent Falcons", "region": "wa", "tier": 66, "c1": "0C7A43", "c2": "ECEFF3", "bio": "Unpredictable and talented."},
	{"id": "DTG", "name": "Delta Tigers", "region": "bd", "tier": 63, "c1": "0A8F7A", "c2": "E03A3E", "bio": "Spin-heavy and fearless."},
]

# Invented names only. Each region is used by exactly one team, so a squad of 15 draws 15 different surnames from 40. A best-effort deny list in
# tests/qa_modules.gd (Q-DATA-08) rejects well-known real cricketers' surnames; it is not a legal clearance (see docs/ASSET_REGISTER.md).
const NAMES := {
	"sa": [["Aarav", "Advait", "Anirudh", "Arnav", "Atharv", "Bhavin", "Daksh", "Darshan", "Eshan", "Girish", "Harsh", "Jivan", "Kunal", "Lakshay", "Mihir", "Nakul", "Omkar", "Parth", "Pranav", "Raghav", "Rudra", "Sachit", "Samar", "Tanay", "Uday", "Veer", "Viraj", "Yash", "Zubin", "Chetan", "Hemant", "Jatin", "Kiran", "Manoj", "Naveen", "Piyush"],
		["Deshpande", "Kamath", "Bhosale", "Naidu", "Sawant", "Trivedi", "Hegde", "Pawar", "Rane", "Salvi", "Wagh", "Tendle", "Bapat", "Kelkar", "Limaye", "Phadke", "Sathe", "Apte", "Ghatge", "Mahajan", "Kirloskar", "Gokhale", "Joglekar", "Karnik", "Lele", "Mhatre", "Nene", "Oak", "Paranjpe", "Ranade", "Sabnis", "Tilak", "Vaidya", "Walimbe", "Dandekar", "Godbole", "Inamdar", "Jadhav", "Khare", "Lonkar"]],
	"oc": [["Archie", "Beau", "Callan", "Dane", "Elliot", "Flynn", "Griffin", "Hamish", "Jett", "Kyle", "Lachlan", "Mason", "Nash", "Oakley", "Paddy", "Quinn", "Rhys", "Spencer", "Taj", "Wade", "Xavier", "Angus", "Bodhi", "Clay", "Darcy", "Ewan", "Finlay", "Gus", "Heath", "Jarrah", "Kade", "Lenny", "Marlin", "Norman", "Owen", "Ryder"],
		["Harlow", "Dunmore", "Craddock", "Pearce", "Whitlock", "Marsden", "Tulloch", "Ridley", "Hargrave", "Coxon", "Brannigan", "Foley", "Kittredge", "Lowther", "Mulholland", "Naughton", "Ormsby", "Prendergast", "Quayle", "Rockley", "Sherriff", "Threlfall", "Underhill", "Vaughan-Reed", "Westacott", "Yarrow", "Ainsley", "Bexley", "Cullinane", "Dempsey", "Everitt", "Fothergill", "Garrity", "Holloway", "Ingleby", "Jessop", "Kinsella", "Lorimer", "Maddox", "Nuttall"]],
	"eu": [["Alistair", "Barnaby", "Caspian", "Edmund", "Fergus", "Gideon", "Hugo", "Ivor", "Jasper", "Kit", "Leopold", "Monty", "Nathaniel", "Orlando", "Percy", "Rupert", "Sebastian", "Tobias", "Ulric", "Vincent", "Wilfred", "Algie", "Bertie", "Crispin", "Dominic", "Evan", "Felix", "Giles", "Horace", "Isaac", "Julian", "Kenneth", "Linus", "Miles", "Noel", "Piers"],
		["Ashworth", "Pemberton", "Hartley", "Wickham", "Thornton", "Bellamy", "Cavendish", "Fairfax", "Lockwood", "Stanhope", "Radcliffe", "Mowbray", "Aldridge", "Brackenbury", "Chesterton", "Darnell", "Eversleigh", "Fenwick", "Gresham", "Hollingworth", "Ickworth", "Jervis", "Kingsley", "Lyttleton", "Marchbanks", "Netherby", "Osgood", "Penhaligon", "Quennell", "Ravenscroft", "Sedgwick", "Tattersall", "Upfield", "Vavasour", "Winterbourne", "Yeoman", "Ambrose", "Blanchard", "Carrington", "Dunstable"]],
	"af": [["Andile", "Bongani", "Cebo", "Dumisani", "Elias", "Fanie", "Gerrit", "Hendrik", "Isaac", "Johan", "Kobus", "Lwazi", "Mandla", "Neo", "Oupa", "Pule", "Quintin", "Reuben", "Sizwe", "Tumelo", "Unathi", "Vusi", "Wian", "Xolani", "Yusuf", "Zane", "Ruan", "Jannie", "Stiaan", "Tshepo", "Lindani", "Morne", "Nico", "Pierre", "Siya", "Werner"],
		["Mokoena", "Van Rooyen", "Dlamini", "Nkosi", "Mabaso", "Khumalo", "Du Plooy", "Radebe", "Venter", "Zulu", "Ndlovu", "Moloi", "Sithole", "Maseko", "Cele", "Bezuidenhout", "Coetzer", "De Beer", "Engelbrecht", "Fourie", "Grobler", "Hattingh", "Jooste", "Kruger-Smit", "Labuschagne-Roux", "Maritz", "Naude", "Oosthuizen", "Prinsloo", "Rautenbach", "Swanepoel", "Terblanche", "Uys", "Viljoen", "Wessels", "Zondi", "Mthembu", "Ngcobo", "Shange", "Tshabalala"]],
	"ca": [["Alvin", "Brandon", "Clyde", "Delroy", "Errol", "Floyd", "Garfield", "Hubert", "Ivan", "Jermaine", "Keston", "Lennox", "Marlon", "Nelson", "Orville", "Percival", "Quincy", "Rawle", "Seymour", "Tyrone", "Urban", "Vernon", "Winston", "Xavier", "Yannick", "Zachary", "Amari", "Brenton", "Cuthbert", "Dillon", "Everton", "Fitzroy", "Glenroy", "Hayden", "Jomel", "Kirk"],
		["Holdsworth", "Pinnock", "Haynesford", "Lashley", "Maynard", "Sealy", "Bonnick", "Alleyne", "Bascombe", "Cumberbatch", "Depeiza", "Edghill", "Forde", "Gittens", "Hinds-Clarke", "Inniss", "Jordan-Hall", "Knight-Rawle", "Lovell", "Marshalleck", "Nurse-Gill", "Othello", "Padmore", "Quashie", "Rudder", "Skeete", "Trotman", "Underwood-Lee", "Vaughn-Best", "Worrell-Ince", "Yearwood", "Archer-Mose", "Blackman-Hyde", "Callender", "Daniel-Rock", "Estwick", "Farrell-Yard", "Greenidge-Pyle", "Husbands", "Impey"]],
	"pc": [["Aroha", "Bryn", "Cooper", "Dion", "Eru", "Fraser", "Gareth", "Hemi", "Iain", "Jarrod", "Kieran", "Liam", "Manaia", "Nikau", "Ollie", "Pita", "Rawiri", "Scott", "Tane", "Wiremu", "Ari", "Beau", "Corey", "Dylan", "Ethan", "Hone", "Jed", "Kaleb", "Luke", "Maui", "Nolan", "Reuben", "Troy", "Zac", "Kahu", "Rangi"],
		["Whitaker", "Mitchener", "Rutherby", "Taurima", "Aperahama", "Brooksby", "Cawthray", "Dunnett", "Elmslie", "Fitzpatrick-Moa", "Grenfell", "Harawira", "Ihaka", "Jenkinson", "Karaka", "Lomax", "Matenga", "Nathan-Pere", "Ormond", "Paraone", "Quilter", "Rewi", "Stonehouse", "Tamihana", "Urquhart", "Vercoe", "Wihongi", "Ashby", "Bidois", "Cherrington", "Dalziel", "Eparaima", "Gillespie-Moke", "Hohepa", "Inglis-Tui", "Joyce-Manu", "Kingi", "Lambert-Roa", "Mahuta", "Ngata-Wiki"]],
	"wa": [["Adnan", "Bilal", "Danish", "Ehsan", "Faizan", "Ghulam", "Hamza", "Ijaz", "Junaid", "Kamran", "Luqman", "Mubashir", "Noman", "Owais", "Qasim", "Raza", "Sarmad", "Tahir", "Umair", "Waqar-ud", "Yasir", "Zeeshan", "Arslan", "Basit", "Daud", "Farhan", "Gulzar", "Hammad", "Irtaza", "Jawad", "Khalid", "Mansoor", "Nadeem", "Osama", "Rehan", "Sohail"],
		["Khanzada", "Durrani", "Lodhi", "Mirza", "Yousafzai", "Baig", "Chaudhry", "Siddiqui", "Qureshi", "Abbasi", "Bhatti", "Cheema", "Dar", "Effendi", "Farooqi", "Gilani", "Hashmi", "Ismail-Khel", "Jatoi", "Kakar", "Leghari", "Mahsud", "Niazi", "Orakzai", "Pasha", "Qazi", "Rind", "Sheikhani", "Talpur", "Usmani", "Vardag", "Warraich", "Yazdani", "Zaidi", "Awan", "Bugti", "Chishti", "Dogar", "Gondal", "Hotiana"]],
	"bd": [["Abir", "Bayezid", "Chanchal", "Dipu", "Emon", "Faisal-ur", "Golam", "Habib", "Imtiaz", "Jahid", "Kawsar", "Limon", "Masud", "Nayeem", "Opu", "Parvez", "Qamrul", "Rakib", "Sabbir", "Tanvir", "Ujjal", "Wasim-ul", "Yeasin", "Zahir", "Anam", "Biplob", "Dulal", "Enamul", "Fahim", "Giasuddin", "Hridoy", "Iqbal-ul", "Jibon", "Kabir", "Liton-ur", "Munna"],
		["Rahmani", "Hossen", "Talukdar", "Mondal", "Barua", "Majumdar", "Khandaker", "Biswas", "Sarker", "Akand", "Bhuiyan", "Chakma", "Dewan", "Faruqui", "Gazi", "Howlader", "Imran-Sheikh", "Jamadar", "Kazi", "Lashkar", "Mallik", "Nath", "Pramanik", "Quddus", "Roy-Chowdhury", "Shikdar", "Tarafdar", "Uddin-Pathan", "Vuiyan", "Zaman-Mia", "Adhikari", "Bepari", "Chanda", "Debnath", "Ghosal", "Haldar", "Khan-Majlis", "Mridha", "Paul-Dey", "Sikder"]],
}

const PITCHES := {
	"flat": {"name": "Flat Deck", "desc": "True bounce, great for batting", "bounce": 1.0, "turn": 0.8, "swing": 0.3, "outfield": 1.08, "par": 175},
	"green": {"name": "Green Seamer", "desc": "Seam and swing for the quicks", "bounce": 1.1, "turn": 0.6, "swing": 1.0, "outfield": 0.98, "par": 148},
	"dusty": {"name": "Dusty Turner", "desc": "Grip and turn for the spinners", "bounce": 0.85, "turn": 1.35, "swing": 0.2, "outfield": 0.95, "par": 150},
	"slow": {"name": "Slow Burner", "desc": "Low and slow, hard to time", "bounce": 0.8, "turn": 1.1, "swing": 0.3, "outfield": 0.92, "par": 140},
	"bouncy": {"name": "Bouncy Track", "desc": "Pace and carry for the fast men", "bounce": 1.3, "turn": 0.7, "swing": 0.6, "outfield": 1.02, "par": 160},
}

const VENUES := [
	{"name": "Harbour Oval", "city": "Port Meridian", "pitch": "flat", "size": 0.95, "night": true},
	{"name": "Maidan Park", "city": "Kolvara", "pitch": "dusty", "size": 1.0, "night": false},
	{"name": "Greenfield Ground", "city": "Alderbrook", "pitch": "green", "size": 1.05, "night": false},
	{"name": "Sunset Arena", "city": "Costa Brava Bay", "pitch": "flat", "size": 0.9, "night": true},
	{"name": "Rampart Stadium", "city": "Highgate", "pitch": "bouncy", "size": 1.0, "night": true},
	{"name": "Lakeside Cricket Club", "city": "Still Waters", "pitch": "slow", "size": 1.08, "night": false},
]


static func world() -> Array:
	var out: Array = []
	for i in TEAMS.size():
		out.append(make_team(i))
	return out

static func make_team(i: int) -> Dictionary:
	return make_team_def(TEAMS[i], WORLD_SEED + i * 7919)

static func make_team_def(d: Dictionary, seed_v: int) -> Dictionary:
	## Builds one squad from a team definition {id, name, region, tier, c1, c2, bio} (d.exact = true: use d.tier as given, no compression).
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var roles := ["BAT", "BAT", "BAT", "BAT", "BAT", "WK", "AR", "AR", "AR", "BOWL", "BOWL", "BOWL", "BOWL", "BOWL", "BOWL"]
	var squad: Array = []
	var used := {}
	var nopool := range(1, 99)
	for k in roles.size():
		var p := gen_player(rng, d, roles[k], k, used, nopool)
		squad.append(p)
	return {"id": d.id, "name": d.name, "abbr": d.get("abbr", d.id), "c1": d.c1, "c2": d.c2, "tier": d.tier, "bio": d.bio, "region": d.region, "squad": squad}

static func _clampa(v: float) -> int:
	return clampi(roundi(v), 18, 97)

static func gen_player(rng: RandomNumberGenerator, td: Dictionary, role: String, k: int, used: Dictionary, nopool: Array) -> Dictionary:
	var pool: Array = NAMES[td.region]
	var nm := ""
	var sur_pick := ""
	while nm == "" or used.has(nm) or used.has("s:" + sur_pick):      # no two players of a squad share a surname
		sur_pick = pool[1][rng.randi() % pool[1].size()]
		nm = "%s %s" % [pool[0][rng.randi() % pool[0].size()], sur_pick]
	used[nm] = true
	used["s:" + sur_pick] = true
	var tier: float = float(td.tier) if bool(td.get("exact", false)) else TIER_MEAN + (float(td.tier) - TIER_MEAN) * TIER_SPREAD
	var bat_m: float = tier + 4
	var bowl_m: float = tier - 24
	var kind := ""
	match role:
		"BAT": bat_m = tier + 9; bowl_m = tier - 34
		"WK": bat_m = tier + 5; bowl_m = tier - 40
		"AR": bat_m = tier - 1; bowl_m = tier - 1
		"BOWL": bat_m = tier - 24; bowl_m = tier + 8
	var spin_roll := rng.randf() < (0.62 if td.region in ["sa", "bd", "wa"] else 0.38)
	if role == "BOWL":
		# 4 pace + 2 spin by slot to guarantee a balanced attack
		kind = ["fast", "fast", "medium", "fast", "legspin", "slow_left"][(k - 9) % 6]
		if spin_roll and k == 9: kind = "offspin"
	elif role == "AR":
		kind = ["medium", "offspin", "medium"][(k - 6) % 3] if not spin_roll else ["slow_left", "legspin", "offspin"][(k - 6) % 3]
	elif role == "BAT" and rng.randf() < 0.28:
		kind = "offspin" if rng.randf() < 0.5 else "medium"
		bowl_m = tier - 30
	if rng.randf() < 0.1 and kind == "fast":
		kind = "left_fast"
	if td.has("force_kind"):
		kind = String(td.force_kind)       # a player created by the person (career): his own style, not a rolled one
	var hand := "L" if rng.randf() < (0.28 if role != "BOWL" else 0.18) else "R"
	if td.has("force_hand"):
		hand = String(td.force_hand)
	var sd := 6.5
	var cls := rng.randfn(0.0, CLASS_SD)       # an all-round quality factor: some players are simply better (or weaker) than their squad's tier
	var age := clampi(roundi(rng.randfn(27.5, 4.6)), 18, 39)
	var b := func(m: float, extra: float = 0.0) -> int: return _clampa(rng.randfn(m + cls + extra, sd))
	var a := {}
	var flair := rng.randfn(0.0, 7.0)  # power-hitter vs accumulator axis
	a["technique"] = b.call(bat_m, -flair * 0.6)
	a["timing"] = b.call(bat_m)
	a["power"] = b.call(bat_m, flair)
	a["placement"] = b.call(bat_m, -flair * 0.4)
	a["running"] = b.call(tier - 3, rng.randfn(0, 3))
	a["vs_pace"] = b.call(bat_m)
	a["vs_spin"] = b.call(bat_m + (4 if td.region in ["sa", "bd", "wa"] else -2))
	a["vs_short"] = b.call(bat_m, -2)
	a["vs_yorker"] = b.call(bat_m, -4)
	a["temperament"] = b.call(tier - 2)
	a["aggression"] = _clampa(50 + flair * 3 + rng.randfn(0, 8))
	var can := kind != ""
	var is_sp: bool = kind in Pl.SPIN_KINDS
	var main_b: float = bowl_m if can else 10.0
	a["pace"] = b.call(main_b if not is_sp else tier - 40, 0.0) if can else 15
	a["spin"] = b.call(main_b if is_sp else tier - 45, 0.0) if can else 15
	if kind == "medium": a["pace"] = _clampa(a["pace"] - 14)
	a["accuracy"] = b.call(main_b + 1) if can else 15
	a["swing"] = b.call(main_b - 6) if can and not is_sp else 20
	a["variation"] = b.call(main_b - 4) if can else 15
	a["stamina"] = b.call(tier + 2)
	a["control"] = b.call(main_b) if can else 15
	a["catching"] = b.call(tier - 2)
	a["throwing"] = b.call(tier - 2)
	a["ground"] = b.call(tier - 2)
	a["agility"] = b.call(tier - 2)
	a["keeping"] = b.call(tier + 12) if role == "WK" else b.call(30, 0)
	var headroom: float = maxf(0.0, float(26 - age)) * rng.randf_range(0.9, 1.7)       # a young player still has growing to do
	var player := {"id": "%s%02d" % [td.id, k], "age": age, "pot": 0, "name": nm, "no": nopool[rng.randi() % nopool.size()], "role": role, "hand": hand, "kind": kind, "team": td.id, "a": a}
	player["pot"] = clampi(Pl.overall(player) + roundi(headroom + rng.randf_range(0.0, 3.0)), 30, 97)
	return player

static func is_out(p: Dictionary) -> bool:
	## True while a player is injured (career leagues only; the base teams never have injuries).
	if bool(p.get("away", false)):
		return true                      # on duty for another team for this fixture (set only while a fixture is being played without him)
	var inj = p.get("inj", null)
	return typeof(inj) == TYPE_DICTIONARY and int(inj.get("m", 0)) > 0

static func default_xi(team: Dictionary) -> Array:
	## Best balanced XI as squad indices, in batting order. Injured players are never picked while there are 11 fit players: the assistant coach
	## replaces them on his own.
	var sq: Array = team.squad
	var idx: Array = range(sq.size()).filter(func(i): return not is_out(sq[i]))
	if idx.size() < 11:           # a squad with fewer than 11 fit players plays its least injured
		var rest: Array = range(sq.size()).filter(func(i): return is_out(sq[i]))
		rest.sort_custom(func(x, y): return int(sq[x].inj.m) < int(sq[y].inj.m))
		while idx.size() < 11 and not rest.is_empty():
			idx.append(rest.pop_front())
	var chosen: Array = []
	var pick := func(role: String, n: int) -> void:
		var c: Array = idx.filter(func(i): return sq[i].role == role and not chosen.has(i))
		c.sort_custom(func(x, y): return Pl.overall(sq[x]) > Pl.overall(sq[y]))
		for j in mini(n, c.size()):
			chosen.append(c[j])
	pick.call("WK", 1)
	pick.call("BAT", 4)
	pick.call("AR", 2)
	pick.call("BOWL", 4)
	var rest: Array = idx.filter(func(i): return not chosen.has(i))
	rest.sort_custom(func(x, y): return Pl.overall(sq[x]) > Pl.overall(sq[y]))
	while chosen.size() < 11 and not rest.is_empty():
		chosen.append(rest.pop_front())
	# the rules need five bowling options: swap the weakest non-bowling player for the best unused bowler until there are five
	var is_bowler := func(i: int) -> bool: return Pl.can_bowl(sq[i]) and Pl.bowl_ovr(sq[i]) >= 40
	var guard := 0
	while guard < 6:
		guard += 1
		var n_bowl := 0
		for i in chosen:
			if is_bowler.call(i):
				n_bowl += 1
		if n_bowl >= 5:
			break
		var spare: Array = idx.filter(func(i): return not chosen.has(i) and is_bowler.call(i))
		if spare.is_empty():
			break
		spare.sort_custom(func(x, y): return Pl.bowl_ovr(sq[x]) > Pl.bowl_ovr(sq[y]))
		var out_i := -1
		var out_o := 999
		for i in chosen:
			if is_bowler.call(i) or sq[i].role == "WK":
				continue
			if Pl.overall(sq[i]) < out_o:
				out_o = Pl.overall(sq[i])
				out_i = i
		if out_i < 0:
			break
		chosen[chosen.find(out_i)] = spare[0]
	return auto_order(team, chosen)

static func auto_order(team: Dictionary, chosen: Array) -> Array:
	var sq: Array = team.squad
	var key := func(i: int) -> float:
		var p: Dictionary = sq[i]
		var s: float = Pl.bat_ovr(p) + p.a.aggression * 0.02
		match String(p.role):
			"BAT": s += 30
			"WK": s += 18
			"AR": s += 12
		return s
	var arr: Array = chosen.duplicate()
	arr.sort_custom(func(x, y): return key.call(x) > key.call(y))
	return arr

static func validate_xi(team: Dictionary, xi: Array, keeper_idx: int) -> String:
	## Returns "" if valid, else an actionable message.
	if xi.size() != 11:
		return "Select exactly 11 players (%d/11)." % xi.size()
	var seen := {}
	for i in xi:
		if int(i) < 0 or int(i) >= team.squad.size():
			return "A selected player is not in the squad."
		if seen.has(i):
			return "A player is selected twice."
		seen[i] = true
		if is_out(team.squad[i]):
			return "%s is injured (out for %d more matches). The assistant coach has the squad's injuries in hand." % [String(team.squad[i].name), int(team.squad[i].inj.m)]
	var bowlers := 0
	var wk := false
	for i in xi:
		var p: Dictionary = team.squad[i]
		if Pl.can_bowl(p) and Pl.bowl_ovr(p) >= 40:
			bowlers += 1
		if p.role == "WK":
			wk = true
	if keeper_idx < 0 or not xi.has(keeper_idx):
		return "Choose a wicketkeeper from your XI."
	if bowlers < 5:
		return "You need at least 5 bowling options (%d now). Add bowlers or all-rounders." % bowlers
	if not wk and team.squad[keeper_idx].a.keeping < 45:
		return "Your keeper is not a specialist. Pick a wicketkeeper."
	return ""

static func pick_venue(rng: RandomNumberGenerator) -> Dictionary:
	var v: Dictionary = VENUES[rng.randi() % VENUES.size()].duplicate(true)
	return make_venue(v, rng)

static func make_venue(v: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var pit: Dictionary = PITCHES[v.pitch]
	var weather: String = ["Clear", "Clear", "Overcast", "Humid"][rng.randi() % 4]
	var out: Dictionary = v.duplicate(true)
	out["pitch_name"] = pit.name
	out["pitch_desc"] = pit.desc
	out["bounce"] = pit.bounce
	out["turn"] = pit.turn
	out["swing"] = pit.swing + (0.35 if weather == "Overcast" else (0.15 if weather == "Humid" else 0.0))
	out["outfield"] = pit.outfield
	out["par"] = pit.par
	out["weather"] = weather
	out["temp"] = 20 + rng.randi() % 16
	out["dew"] = bool(v.night) and weather != "Overcast"
	out["time"] = "Night (floodlit)" if v.night else "Day"
	return out

const SCENARIOS := [
	{"id": "s1", "title": "Last Over Thriller", "desc": "Chase 12 off the final over with 3 wickets in hand.", "mode": "chase", "overs": 20, "target_runs": 12, "balls_left": 6, "wk_down": 7, "user": "bat", "diff": 1},
	{"id": "s2", "title": "Defend the Death", "desc": "Defend 11 off the last over. Keep your nerve.", "mode": "defend", "overs": 20, "target_runs": 11, "balls_left": 6, "wk_down": 6, "user": "bowl", "diff": 1},
	{"id": "s3", "title": "Collapse and Rescue", "desc": "5 down for 38. Chase 148, 14 overs left.", "mode": "chase", "overs": 20, "target_runs": 110, "balls_left": 84, "wk_down": 5, "user": "bat", "diff": 2, "runs_done": 38},
	{"id": "s4", "title": "Powerplay Strangle", "desc": "Opposition 1 down for 58 after 5. Strike back.", "mode": "defend", "overs": 20, "target_runs": 112, "balls_left": 90, "wk_down": 1, "user": "bowl", "diff": 2, "runs_done": 58},
	{"id": "s5", "title": "Need 45 off 24", "desc": "A tall order with 6 wickets left. Time to go big.", "mode": "chase", "overs": 20, "target_runs": 45, "balls_left": 24, "wk_down": 4, "user": "bat", "diff": 2},
	{"id": "s6", "title": "Spin Web", "desc": "Chase 128 on a dusty turner against a spin attack.", "mode": "chase", "overs": 20, "target_runs": 128, "balls_left": 120, "wk_down": 0, "user": "bat", "diff": 2, "pitch": "dusty"},
	{"id": "s7", "title": "Super Over", "desc": "Scores level. One over each, two wickets. Go.", "mode": "super", "overs": 1, "user": "bat", "diff": 3},
	{"id": "s8", "title": "Run Machine", "desc": "Defend 150. They need 58 off 30 with 8 wickets in hand.", "mode": "defend", "overs": 20, "target_runs": 58, "balls_left": 30, "wk_down": 2, "user": "bowl", "diff": 3, "runs_done": 92},
]
