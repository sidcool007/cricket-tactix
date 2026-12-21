class_name DevSetup
extends RefCounted
## Developer-only helpers for automated screenshots (no effect unless --devsetup is passed).

static func run(kind: String, args: Dictionary) -> void:
	if kind == "match":
		var m := Game.new_match_for(args.get("a", 0), args.get("b", 1), {"seed": args.get("seed", 12), "diff": args.get("diff", 1)})
		m.toss(true)
		if m.s.phase == "toss":
			m.elect(args.get("elect", "bat"))
		var n: int = args.get("balls", 0)
		for i in n:
			if m.s.phase != "play":
				break
			m.ai_prepare()
			var inn := m.cur()
			if inn.bowler < 0:
				m.set_bowler(AI.quick_bowler(m, RandomNumberGenerator.new()))
				if inn.field_stale: m.set_field(AI.quick_field(m))
			m.step_quick()
		Game.cm = m
		Game.cm_ctx = {"mode": "quick"}

static func after(kind: String, main: Node) -> void:
	await main.get_tree().process_frame
