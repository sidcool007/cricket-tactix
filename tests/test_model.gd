extends RefCounted
## Player-model behaviour: each factor must move outcomes in the right direction,
## intents must stay uncertain, and no delivery may be a free dominant strategy.
## All sampling uses fixed seeds, so results are reproducible (not flaky).

const Data = preload("res://engine/core/data.gd")
const Resolver = preload("res://engine/resolve/resolver.gd")
const Rng = preload("res://engine/core/rng.gd")
const Engine_ = preload("res://engine/match/match_engine.gd")

var model: Dictionary = Data.model()
var rules: Dictionary = Data.rules()
var nations: Dictionary = Data.nations()


func _base(delivery := "good_length", intent := 4) -> Dictionary:
	return {
		"bowler": nations.ind.players[8].duplicate(true),     # pace
		"striker": nations.aus.players[0].duplicate(true),    # batter
		"delivery": delivery, "intent": intent, "field": "balanced", "line": "stump",
		"mode": "standard", "free_hit": false, "fielders": nations.ind.players.slice(0, 11),
		"keeper_id": "ind_05", "cond": Data.conditions("balanced"),
		"bstate": {"balls": 30, "conf": 50}, "spell_balls": 0, "pressure": 0.0, "predict": 0.0,
		"field_avg": {"ground": 58.0, "throwing": 58.0},
	}


## Resolves n balls with a fixed seed; returns rates per ball.
func _rates(ctx: Dictionary, n := 16000, seed_v := 11) -> Dictionary:
	var rng = Rng.new(seed_v)
	var runs := 0
	var wk := 0
	var wide := 0
	var bound := 0
	var fours := 0
	var kinds := {}
	var outs := {}
	for i in n:
		var r: Dictionary = Resolver.resolve(model, rules, ctx, rng)
		runs += r.bat_runs + r.extra_runs
		if r.extra == "wide":
			wide += 1
		if r.boundary != "":
			bound += 1
		if r.boundary == "4":
			fours += 1
		if r.wicket != null:
			wk += 1
			kinds[r.wicket.kind] = int(kinds.get(r.wicket.kind, 0)) + 1
		outs[r.bat_runs] = true
	return {"runs": float(runs) / n, "wkt": float(wk) / n, "wide": float(wide) / n, "bound": float(bound) / n,
		"fours": float(fours) / n, "kinds": kinds, "wickets": wk, "outcomes": outs.size(), "n": n}


func _set_all(d: Dictionary, v: int) -> void:
	for k in d:
		d[k] = v


func test_stronger_batter_scores_more_and_survives_longer(t) -> void:
	var weak := _base()
	var strong := _base()
	_set_all(weak.striker.batting, 40)
	_set_all(strong.striker.batting, 80)
	var a := _rates(weak)
	var b := _rates(strong)
	t.ok(b.runs > a.runs * 1.12, "stronger batter scores more (%.2f vs %.2f)" % [b.runs, a.runs])
	t.ok(b.wkt < a.wkt * 0.9, "stronger batter out less (%.3f vs %.3f)" % [b.wkt, a.wkt])


func test_better_bowler_concedes_less_and_takes_more(t) -> void:
	var weak := _base()
	var strong := _base()
	weak.bowler.bowling.main = 40
	weak.bowler.bowling.accuracy = 40
	strong.bowler.bowling.main = 85
	strong.bowler.bowling.accuracy = 85
	var a := _rates(weak)
	var b := _rates(strong)
	t.ok(b.runs < a.runs * 0.92, "better bowler concedes less (%.2f vs %.2f)" % [b.runs, a.runs])
	t.ok(b.wkt > a.wkt * 1.05, "better bowler takes more (%.3f vs %.3f)" % [b.wkt, a.wkt])
	t.ok(b.wide < a.wide * 0.6, "accuracy cuts wides (%.3f vs %.3f)" % [b.wide, a.wide])


func test_conditions_help_the_right_bowler(t) -> void:
	var seam_flat := _base()
	var seam_green := _base()
	seam_flat.bowler.bowling.swing = 85
	seam_flat.bowler.bowling.seam = 85
	seam_green.bowler.bowling.swing = 85
	seam_green.bowler.bowling.seam = 85
	seam_flat.cond = Data.conditions("flat_belter")
	seam_green.cond = Data.conditions("green_seamer")
	var f := _rates(seam_flat, 120000)   # wicket effect is small: large sample so noise cannot flip it
	var g := _rates(seam_green, 120000)
	t.ok(g.runs < f.runs, "seamer concedes less on green top (%.2f vs %.2f)" % [g.runs, f.runs])
	t.ok(g.wkt > f.wkt, "seamer takes more on green top (%.3f vs %.3f)" % [g.wkt, f.wkt])
	var spin_flat := _base("stock")
	var spin_dry := _base("stock")
	for c in [spin_flat, spin_dry]:
		c.bowler = nations.ind.players[10].duplicate(true)   # spinner
		c.bowler.bowling.main = 80
	spin_flat.cond = Data.conditions("flat_belter")
	spin_dry.cond = Data.conditions("dry_turner")
	var sf := _rates(spin_flat)
	var sd := _rates(spin_dry)
	t.ok(sd.runs < sf.runs and sd.wkt > sf.wkt, "spinner better on dry turner (%.2f/%.3f vs %.2f/%.3f)" % [sd.runs, sd.wkt, sf.runs, sf.wkt])
	var dew := _base("stock")
	dew.bowler = nations.ind.players[10].duplicate(true)
	dew.cond = Data.conditions("dewy_night")
	var dry := dew.duplicate(true)
	dry.cond = Data.conditions("balanced")
	t.ok(_rates(dew).wide > _rates(dry).wide, "dew makes spinners wider")


func test_fatigue_hurts_low_stamina_more(t) -> void:
	var cond := Data.conditions("balanced")
	var tired: Dictionary = nations.ind.players[8].duplicate(true)
	var fit: Dictionary = nations.ind.players[8].duplicate(true)
	tired.bowling.stamina = 30
	fit.bowling.stamina = 90
	tired.fitness = 100
	fit.fitness = 100
	var d_tired: float = Resolver.bowler_quality(model, tired, cond, 0).eff - Resolver.bowler_quality(model, tired, cond, 24).eff
	var d_fit: float = Resolver.bowler_quality(model, fit, cond, 0).eff - Resolver.bowler_quality(model, fit, cond, 24).eff
	t.ok(d_tired > d_fit + 1.0, "low stamina loses more over a spell (%.2f vs %.2f)" % [d_tired, d_fit])
	t.ok(d_fit >= 0.0, "fatigue never helps")
	t.eq(Resolver.bowler_quality(model, tired, cond, 12).fatigue, 0.0, "no fatigue within free balls")


func test_confidence_and_settling_in(t) -> void:
	var low := _base()
	var high := _base()
	low.bstate.conf = 10
	high.bstate.conf = 90
	t.ok(_rates(high).runs > _rates(low).runs * 1.05, "confident batter scores faster")
	var fresh := _base()
	var set_ := _base()
	fresh.bstate.balls = 0
	set_.bstate.balls = 30
	t.ok(_rates(fresh).wkt > _rates(set_).wkt * 1.08, "new batter more vulnerable than a set one")
	# temperament shortens the vulnerable period
	var cool := fresh.duplicate(true)
	var edgy := fresh.duplicate(true)
	cool.striker.mental.temperament = 90
	edgy.striker.mental.temperament = 20
	t.ok(_rates(edgy).wkt > _rates(cool).wkt, "temperament protects new batters")


func test_pressure_response_matters_only_under_pressure(t) -> void:
	var calm := _base()
	var cracks := _base()
	calm.striker.mental.pressure_response = 90
	cracks.striker.mental.pressure_response = 20
	var rel0: float = absf(_rates(calm).runs - _rates(cracks).runs) / _rates(cracks).runs
	calm.pressure = 1.0
	cracks.pressure = 1.0
	var a := _rates(calm)
	var b := _rates(cracks)
	t.ok(a.runs > b.runs * 1.08, "pressure-resistant batter scores more under pressure (%.2f vs %.2f)" % [a.runs, b.runs])
	t.ok(rel0 < 0.04, "no big gap without pressure (%.3f)" % rel0)


func test_repetition_is_punished(t) -> void:
	var fresh := _base("yorker", 6)
	var read := _base("yorker", 6)
	read.predict = 1.0
	var a := _rates(fresh)
	var b := _rates(read)
	t.ok(b.runs > a.runs * 1.15, "repeating a delivery gets hit (%.2f vs %.2f)" % [b.runs, a.runs])
	t.ok(b.wkt < a.wkt, "repeating a delivery takes fewer wickets")
	var disguised := read.duplicate(true)
	disguised.mode = "variation"
	t.ok(_rates(disguised).runs < b.runs, "variation mode reduces the reading penalty")


func test_intents_stay_uncertain(t) -> void:
	var means := {}
	var wkts := {}
	for intent in [1, 2, 3, 4, 6]:
		var ctx := _base("good_length", intent)
		var r := _rates(ctx)
		means[intent] = r.runs
		wkts[intent] = r.wkt
		t.ok(r.outcomes >= 4, "intent %d yields at least 4 distinct run outcomes" % intent)
		# the named outcome must never be near-certain
		var named := 0
		var rng = Rng.new(5)
		for i in 8000:
			var o: Dictionary = Resolver.resolve(model, rules, ctx, rng)
			if o.bat_runs == intent and o.wicket == null and o.extra == "":
				named += 1
		t.ok(float(named) / 8000.0 < 0.7, "intent %d resolves to its named runs < 70%% (%.2f)" % [intent, float(named) / 8000.0])
	t.ok(means[1] < means[4] and means[4] < means[6], "bigger intents score more on average")
	t.ok(wkts[1] < wkts[4] and wkts[4] < wkts[6], "bigger intents carry more wicket risk")


func test_line_and_mode_are_real_trade_offs(t) -> void:
	var ctrl := _base()
	var atk := _base()
	ctrl.mode = "control"
	atk.mode = "attack"
	var c := _rates(ctrl)
	var a := _rates(atk)
	t.ok(c.wide < a.wide, "control mode bowls fewer wides")
	t.ok(a.wkt > c.wkt, "attack mode takes more wickets (%.3f vs %.3f)" % [a.wkt, c.wkt])
	t.ok(a.runs > c.runs * 0.98 or a.bound > c.bound, "attack mode costs boundaries")
	var stump := _base()
	var leg := _base()
	var off := _base()
	stump.line = "stump"
	leg.line = "leg"
	off.line = "off"
	t.ok(_rates(leg).wide > _rates(stump).wide * 1.5, "leg-side line risks wides")
	var rs := _rates(stump, 60000)
	var ro := _rates(off, 60000)
	var st_hit: float = float(rs.kinds.get("bowled", 0) + rs.kinds.get("lbw", 0)) / rs.wickets
	var of_hit: float = float(ro.kinds.get("bowled", 0) + ro.kinds.get("lbw", 0)) / ro.wickets
	t.ok(st_hit > of_hit, "stumps line wins more bowled/lbw share (%.2f vs %.2f)" % [st_hit, of_hit])
	var st_cb: float = float(rs.kinds.get("caught_behind", 0)) / rs.wickets
	var of_cb: float = float(ro.kinds.get("caught_behind", 0)) / ro.wickets
	t.ok(of_cb > st_cb, "off line wins more edges to the keeper (%.2f vs %.2f)" % [of_cb, st_cb])


func test_field_presets_change_boundary_risk(t) -> void:
	var protect := _base("good_length", 4)
	var attack := _base("good_length", 4)
	protect.field = "boundary_protection"
	attack.field = "attacking"
	var p := _rates(protect)
	var a := _rates(attack)
	t.ok(p.fours < a.fours * 0.8, "boundary protection saves fours (%.3f vs %.3f)" % [p.fours, a.fours])
	t.ok(a.wkt > p.wkt, "attacking field takes more wickets")


func test_no_variation_dominates_the_others(t) -> void:
	## Among the non-stock deliveries, none may be both the cheapest and the most
	## wicket-taking against (nearly) every batting intent. The stock good-length ball
	## is deliberately the safe default and is excluded here; it is tested for
	## predictability in test_stock_ball_loses_its_edge_when_repeated.
	for acc in [55, 70]:
		var wins := {}
		var reps: Array = []
		for d in nations.ind.players[8].bowling.repertoire:
			if d != "good_length":
				reps.append(d)
				wins[d] = 0
		for intent in [1, 2, 3, 4, 6]:
			var best_runs := 99.0
			var best_wkt := -1.0
			var rows := {}
			for d in reps:
				var ctx := _base(d, intent)
				ctx.bowler.bowling.accuracy = acc
				rows[d] = _rates(ctx, 16000, intent)
				best_runs = minf(best_runs, rows[d].runs)
				best_wkt = maxf(best_wkt, rows[d].wkt)
			for d in reps:
				if rows[d].runs <= best_runs + 0.02 and rows[d].wkt >= best_wkt - 0.004:
					wins[d] += 1
		for d in reps:
			t.ok(wins[d] < 4, "'%s' dominates %d/5 intents at accuracy %d" % [d, wins[d], acc])


func test_stock_ball_loses_its_edge_when_repeated(t) -> void:
	var fresh := _base("good_length", 4)
	var spammed := _base("good_length", 4)
	spammed.predict = 0.8
	var a := _rates(fresh)
	var b := _rates(spammed)
	t.ok(b.runs > a.runs * 1.1, "spamming the stock ball costs runs (%.2f vs %.2f)" % [b.runs, a.runs])
	var mixed := _base("slower_ball", 4)
	t.ok(_rates(mixed).runs < b.runs, "a fresh variation beats a spammed stock ball")


func test_matchups_matter(t) -> void:
	## A batter's weakness must make the matching delivery clearly better for the bowler.
	for pair in [["bouncer", "vs_short"], ["yorker", "vs_yorker"]]:
		var weak := _base(pair[0], 4)
		var strong := _base(pair[0], 4)
		weak.striker.batting[pair[1]] = 20
		strong.striker.batting[pair[1]] = 85
		var w := _rates(weak)
		var s := _rates(strong)
		t.ok(w.runs < s.runs * 0.9 or w.wkt > s.wkt * 1.2, "%s is better against a batter weak in %s (%.2f/%.3f vs %.2f/%.3f)" % [pair[0], pair[1], w.runs, w.wkt, s.runs, s.wkt])


func test_engine_records_line_mode_and_rejects_bad_input(t) -> void:
	var e = Engine_.new(rules, model, nations.ind, nations.aus, 3)
	e.do_toss(0, "bat")
	e.start_innings()
	e.set_bowler(e.legal_bowlers()[0])
	var d: String = e.legal_deliveries(e.bowler)[0]
	t.ok(e.play_ball(d, 4, "powerplay", "wide_off", "attack").has("error"), "unknown line rejected")
	t.ok(e.play_ball(d, 4, "powerplay", "off", "yolo").has("error"), "unknown mode rejected")
	var ev: Dictionary = e.play_ball(d, 4, "powerplay", "off", "attack")
	t.eq([ev.line, ev.mode], ["off", "attack"], "event records the bowling plan")
	t.eq(e.events.size(), 1, "rejected inputs did not change state")
	var snap: Dictionary = e.to_dict()
	snap.schema_version = 1
	t.ok(Engine_.from_dict(snap) == null, "unsupported snapshot schema is refused, not guessed")


func test_phase_shapes_scoring(t) -> void:
	var pp := _base()
	var mid := _base()
	var dth := _base()
	pp.phase = "powerplay"
	mid.phase = "middle"
	dth.phase = "death"
	var p_pp: Array = Resolver.expected_probs(model, pp)
	var p_mid: Array = Resolver.expected_probs(model, mid)
	var p_dth: Array = Resolver.expected_probs(model, dth)
	t.ok(p_dth[5] > p_mid[5] * 1.2, "death overs yield more sixes (%.3f vs %.3f)" % [p_dth[5], p_mid[5]])
	t.ok(p_pp[4] > p_mid[4], "powerplay yields more fours (%.3f vs %.3f)" % [p_pp[4], p_mid[4]])
	t.ok(p_mid[0] > p_dth[0], "middle overs have more dots than the death (%.3f vs %.3f)" % [p_mid[0], p_dth[0]])
