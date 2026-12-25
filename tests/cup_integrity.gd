extends SceneTree
## Tactix Cup integrity: an unfinished Cup match can never be escaped for a free retry.
## Run with an isolated data dir: XDG_DATA_HOME=$(mktemp -d) godot --headless --script tests/cup_integrity.gd
var fails := 0
func ok(c: bool, msg: String) -> void:
	if not c:
		fails += 1
		print("  FAIL: ", msg)

func _initialize() -> void:
	await process_frame
	var G = root.get_node_or_null("Game")
	if G == null:
		print("CUP FAIL: Game autoload not available")
		quit(1)
		return
	var stub := Control.new()
	stub.set_script(load("res://tests/stub_main.gd"))
	G.main = stub                                      # Game.go() needs a screen host; the test does not render
	for path in ["start_quick_over_save", "restart_same_fixture"]:
		G.profile.tournament = Tournament.create(0, 1, 5)
		G.profile["recorded"] = []
		G.discard_match()
		var t: Dictionary = G.profile.tournament
		var f0: Array = Tournament.user_fixture(t)
		var played0: int = str(t).length()
		G.start_tournament_match({})
		ok(G.has_saved_match(), "cup match saved after start (%s)" % path)
		if path == "start_quick_over_save":
			var q: CricketMatch = G.new_match_for(2, 3, {"seed": 9, "diff": 1})
			G.start_match(q, {"mode": "quick"})          # what Quick Match / a challenge does
		else:
			G.start_tournament_match({})                   # PLAY MATCH again on the same fixture
		var f1: Array = Tournament.user_fixture(G.profile.tournament)
		ok(f1 != f0 or G.profile.tournament.stage != t.stage or str(G.profile.tournament).length() != played0,
			"unfinished cup match was settled as a forfeit, fixture advanced (%s)" % path)
		ok(G.profile.recorded.size() >= 1, "forfeit was recorded once (%s)" % path)
		if path == "start_quick_over_save":        # saved match is now a quick match: settling again must be a no-op
			var n: int = G.profile.recorded.size()
			ok(not G.settle_unfinished_cup_match() and G.profile.recorded.size() == n, "settling again does nothing (%s)" % path)
	G.discard_match()
	print("CUP INTEGRITY ", "FAIL" if fails > 0 else "OK")
	quit(1 if fails > 0 else 0)
