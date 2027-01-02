#!/bin/bash
# Proves the QA checks in tests/qa_modules.gd can FAIL: re-introduces each defect that was fixed in the audit, one at a time, runs only the
# relevant section, and requires the named check to go red. Restores every file with git checkout, even on Ctrl-C.
# usage: tests/qa_mutation.sh [log-file]       (about 10 minutes)
cd "$(dirname "$0")/.." || exit 2
LOG=${1:-build/qa_mutation.log}; mkdir -p "$(dirname "$LOG")"; : > "$LOG"
FILES="src/app/game.gd src/app/streak.gd src/engine/content.gd src/engine/tournament.gd src/engine/ai.gd src/engine/save_store.gd src/ui/screens/setup_screen.gd src/engine/cricket_match.gd src/engine/commentary.gd src/ui/screens/match_screen.gd src/engine/resolver.gd src/engine/pl.gd src/ui/screens/result_screen.gd src/engine/roster.gd src/engine/career.gd src/engine/standing.gd src/engine/coach.gd src/engine/field.gd src/engine/field_geo.gd src/engine/cal.gd src/engine/rules.gd src/app/pacing.gd"
git diff --quiet -- $FILES || { echo "refusing: uncommitted changes in $FILES"; exit 2; }
trap 'git checkout -- $FILES' EXIT
FAILS=0
mut() { # id  file  python-replace-old  python-replace-new  section  check-that-must-fail
  local id=$1 file=$2 old=$3 new=$4 sec=$5 chk=$6
  [ -n "$ONLY" ] && [[ ",$ONLY," != *",${id%%-*},"* ]] && return     # ONLY=M04,M06 runs just those mutations
  local num=${id%%-*}; num=$((10#${num#M}))
  [ -n "$FROM" ] && [ "$num" -lt "$FROM" ] && return                  # FROM=90 TO=104 runs a numeric range (the gate runs the stage in two jobs)
  [ -n "$TO" ] && [ "$num" -gt "$TO" ] && return
  python3 - "$file" "$old" "$new" <<'PY'
import sys
p,old,new=sys.argv[1:4]
s=open(p).read()
if old not in s: print("PATTERN NOT FOUND"); sys.exit(3)
open(p,"w").write(s.replace(old,new,1))
PY
  if [ $? -ne 0 ]; then echo "MUTATION $id: SKIPPED (pattern not found: update this script)" | tee -a "$LOG"; FAILS=$((FAILS+1)); git checkout -- "$file"; return; fi
  out=$(XDG_DATA_HOME=$(mktemp -d) timeout 400 godot --headless --script tests/qa_modules.gd -- $sec 2>&1)
  if ! echo "$out" | grep -qE "^QA $chk (PASS|FAIL)"; then echo "MUTATION $id: BROKEN (the suite produced no result for $chk: the planted change does not compile or the section stopped; fix the mutation)" | tee -a "$LOG"; echo "$out" | grep -E "SCRIPT ERROR|Parse" | head -n 2 >> "$LOG"; FAILS=$((FAILS+1))
  elif echo "$out" | grep -qE "^QA $chk FAIL"; then echo "MUTATION $id: caught by $chk" | tee -a "$LOG"; else echo "MUTATION $id: MISSED ($chk stayed green)" | tee -a "$LOG"; echo "$out" | grep -E "^QA" | tail -n 3 >> "$LOG"; FAILS=$((FAILS+1)); fi
  git checkout -- "$file"
}
mut M01-nrr-divided-by-6   src/engine/tournament.gd "x.nrr = (f - a2) if x.bf > 0 and x.ba > 0 else 0.0" "x.nrr = (f - a2) / 6.0 if x.bf > 0 else 0.0" cup Q-CUP-03
mut M02-forfeit-adds-balls src/app/game.gd '"ra_balls": 0, "rb_runs": 0, "rb_balls": 0' '"ra_balls": 120, "rb_runs": 0, "rb_balls": 120' cup Q-CUP-08
mut M03-table-tiebreak     src/engine/tournament.gd "(p.nrr == q.nrr and p.team < q.team)" "(p.nrr == q.nrr and p.team > q.team)" cup Q-CUP-05
mut M04-semi-pairing       src/engine/tournament.gd 't.playoffs = [[top[0], top[3], "S1"], [top[1], top[2], "S2"]]' 't.playoffs = [[top[0], top[1], "S1"], [top[2], top[3], "S2"]]' cup Q-CUP-09
mut M05-daily-clock-back   src/app/game.gd "return int(profile.daily.done_day) >= today()" "return int(profile.daily.done_day) == today()" daily Q-DAILY-06
mut M06-streak-same-day    src/app/streak.gd "return streak if done_day >= day else" "return streak if done_day > day else" daily Q-DAILY-03
mut M07-utc-day            src/app/game.gd "return int(floor(unix_seconds / 86400.0))" "return int(floor(unix_seconds / 86400.0)) + 1" daily Q-DAILY-01
mut M08-xi-duplicates      src/engine/content.gd 'if seen.has(i):' 'if false:' data Q-DATA-04
mut M09-challenge-best     src/app/game.gd 'if m.s.scenario == "" and bc.runs > st.best:' 'if bc.runs > st.best:' career Q-CAR-06
mut M10-best-bowling       src/app/game.gd "return w > best_w or (w == best_w and r < best_r)" "return w > best_w or (w == best_w and r > best_r)" career Q-CAR-10
mut M11-reset-keeps-stats  src/app/game.gd "	profile = _default_profile()
	profile.settings = keep" "	profile.settings = keep" career Q-CAR-09
mut M12-profile-damage     src/app/game.gd "	elif SaveStore.has_files(\"profile\"):
		SaveStore.quarantine(\"profile\")
		profile_damaged = true" "	elif false:
		pass" profile Q-PROF-02
mut M13-wins-count         src/app/game.gd "st.wins += 1 if won else 0" "st.wins += 1" career Q-CAR-01
mut M14-history-cap        src/app/game.gd "if profile.history.size() > 40:" "if profile.history.size() > 400:" career Q-CAR-07
mut M15-star-no-downgrade  src/app/game.gd "	if stars > cur:
		profile.stars[id] = stars" "	profile.stars[id] = stars" career Q-ACH-04
mut M16-recover-does-nothing src/app/game.gd "	if not _align_with_ctx(cm_ctx):
		return {}
	return complete_match()" "	return {}" recovery Q-REC-01
mut M17-recover-twice        src/app/game.gd "	if _already_recorded(m):
		clear_match()           # killed after recording but before the file was cleared: nothing to count
		return {}" "	if false:
		return {}" recovery Q-REC-03
mut M18-ai-prep-random       src/engine/ai.gd "salt * 131) & 0x7fffffffffff
	return r" "salt * 131) & 0x7fffffffffff
	r.randomize()
	return r" recovery Q-REC-08
mut M19-torn-save-no-backup  src/engine/save_store.gd 'for p in [main + ".tmp", main, main + ".bak"]:' 'for p in [main + ".tmp", main]:' recovery Q-REC-07
mut M20-network-call         src/engine/content.gd "extends RefCounted" "extends RefCounted
var _planted = HTTPRequest.new()" arch Q-ARCH-01
mut M21-ui-in-engine         src/engine/content.gd "extends RefCounted" "extends RefCounted
var _planted = Tok.GOLD" arch Q-ARCH-02
mut M22-local-path           src/engine/content.gd "extends RefCounted" "extends RefCounted
const _PLANTED = \"/home/user/secret\"" arch Q-ARCH-06
mut M23-token-committed      src/engine/content.gd "extends RefCounted" "extends RefCounted
const _PLANTED = \"api_key = 'abcdefghijklmnop1234'\"" arch Q-ARCH-07
mut M24-keeper-lost          src/ui/screens/setup_screen.gd '"keeper_user": chosen.find(keeper_sq)' '"keeper_user": 0' setup Q-SETUP-05
mut M25-start-unvalidated    src/ui/screens/setup_screen.gd '	if err != "":
		msg.text = err' '	if false:
		msg.text = err' setup Q-SETUP-04
mut M26-xi-not-reset         src/ui/screens/setup_screen.gd "	xi_for = mine
	var team: Dictionary = Game.world[mine]
	chosen = Content.default_xi(team)" "	xi_for = mine
	var team: Dictionary = Game.world[mine]
	chosen = chosen if chosen.size() == 11 else Content.default_xi(team)" setup Q-SETUP-03
mut M27-maiden-counted-always src/engine/cricket_match.gd "			wcard.maidens += 1" "			wcard.maidens += 2" acc Q-ACC-04
mut M28-partnership-balls     src/engine/cricket_match.gd "		inn.part.balls += 1" "		inn.part.balls += 2" acc Q-ACC-06
mut M29-commentary-no-wicket  src/engine/commentary.gd '		if ev.extra == "noball":
			out = "NO BALL! %s Free hit next." % out' '		if false:
			pass' comm Q-COMM-01
mut M30-commentary-runout-runs src/engine/commentary.gd '		if w.kind == "run_out" and int(ev.bat_runs) > 0:' '		if false:' comm Q-COMM-01
mut M31-overlay-writes-early  src/ui/screens/match_screen.gd "				st.bowler = ki
				sel_b.call(ki)" "				st.bowler = ki
				m.cur().bowler = ki
				sel_b.call(ki)" overlay Q-OVL-01
mut M32-save-exit-no-write    src/ui/screens/match_screen.gd "	save_exit.pressed.connect(func():
		if not Game.save_match():" "	save_exit.pressed.connect(func():
		if false:" overlay Q-OVL-03
mut M33-odds-top3-sectors    src/engine/cricket_match.gd 'var p := Resolver.expected(ball_ctx(it, {"type": t, "line": "stumps", "tactic": "none"}))' 'var p := Resolver.probs(ball_ctx(it, {"type": t, "line": "stumps", "tactic": "none"}))' odds Q-ODDS-02
mut M34-no-mismatch-weight   src/engine/resolver.gd '"tail": 45.0,' '"tail": 0.0,' odds Q-ODDS-04
mut M35-tile-shows-wrong-odds src/ui/screens/match_screen.gd '"avg %.1f" % float(odds[int(it[0])].rpb)' '"avg %.1f" % float(odds[int(it[0])].boundary)' odds Q-ODDS-06
mut M36-picker-wrong-figure   src/ui/screens/match_screen.gd 'roundi(float(mu2.W) * 100.0)' 'roundi(float(mu2.W) * 50.0)' ux Q-UX-02
mut M37-possessive-wrong      src/engine/pl.gd 'if name.ends_with("s") or name.ends_with("S") else' 'if false else' ux Q-UX-01
mut M38-worm-skips-last-ball  src/ui/screens/result_screen.gd '			for b in ov:
				run += int(b.runs)' '			for b in ov.slice(0, maxi(ov.size() - 1, 0)):
				run += int(b.runs)' ux Q-UX-03
mut M39-paste-ignores-version src/engine/roster.gd 'if not parsed.has("v") or int(parsed.v) != VERSION:' 'if false:' roster Q-ROST-04
mut M40-reset-wipes-roster    src/app/game.gd '	profile.roster = keep_roster' '	pass' roster Q-ROST-05
mut M41-apply-edits-in-place  src/engine/roster.gd '	var out: Array = world.duplicate(true)
	var teams: Dictionary = ov.get("teams", {})' '	var out: Array = world
	var teams: Dictionary = ov.get("teams", {})' roster Q-ROST-02
mut M42-control-chars-kept    src/engine/roster.gd 'if code < 32 or code == 127 or (code >= 0x80 and code < 0xA0) or code == 0x200B or code == 0x202E or code == 0x2066 or code == 0x2067:' 'if code == 127:' roster Q-ROST-01
mut M43-youth-keeps-old-id     src/engine/career.gd '	y["id"] = "%s%02dg%d" % [team.id, slot, gen]' '	y["id"] = "%s%02d" % [team.id, slot]' life Q-LIFE-03
mut M44-veterans-never-decline src/engine/career.gd '		g = -rng.randf_range(0.2, 1.6)
	else:
		g = -rng.randf_range(1.0, 3.2)' '		g = rng.randf_range(0.2, 1.6)
	else:
		g = rng.randf_range(1.0, 3.2)' life Q-LIFE-04
mut M45-promoted-team-vanishes src/engine/career.gd '			c.levels[hi][down_i] = up_team' '			c.levels[hi][down_i] = down_team' life Q-LIFE-05
mut M46-profile-gets-career-cup src/app/game.gd '		profile.tournament = _cup_backup
		SaveStore.write("profile", profile)' '		SaveStore.write("profile", profile)' life Q-LIFE-10
mut M47-career-match-always-t20 src/app/game.gd '	o["overs"] = int(t.get("overs", 20))               # a career league has its own format (Club: T10)
	if t.has("format"):
		o["format"] = String(t.format)' '	o["overs"] = 20' life Q-LIFE-11
mut M48-focus-asks-every-ball  src/engine/cricket_match.gd '		return int(inn.striker) == focus_idx()' '		return true' life Q-LIFE-14
mut M49-focus-lost-after-season src/engine/career.gd '		c.player["focus"] = ""                 # the training chosen for this off-season has been applied by the rollover' '		pass' life Q-LIFE-17
mut M50-callup-threshold-ignored src/engine/career.gd '		var up: bool = int(ss.matches) >= 3 and level < 3 and not has_next and avg >= float(CALL_UP[role][level])' '		var up: bool = int(ss.matches) >= 3 and level < 3 and not has_next' life Q-LIFE-15b
mut M51-stats-read-wrong-card  src/engine/career.gd '					out["runs"] += int(bc.runs)' '					out["runs"] += int(bc.balls)' life Q-LIFE-15
mut M52-xi-without-bowler-guard src/engine/content.gd "		if n_bowl >= 5:
			break" "		if true:
			break" life Q-LIFE-23
mut M53-ratings-drift          src/engine/career.gd "	rebalance(c)
	for l2 in 4:" "	for l2 in 4:" life Q-LIFE-22
mut M54-signing-any-role       src/engine/career.gd "		best = replaceable_in(team, role)" "		best = -1" life Q-LIFE-24
mut M55-career-shape-unchecked src/app/game.gd "	if not d.is_empty() and d.has(\"c\") and Career.valid(d.c):" "	if not d.is_empty() and d.has(\"c\"):" life Q-LIFE-25
mut M56-profile-types-unchecked src/app/game.gd "		elif typeof(a) == typeof(b) or (typeof(a) in [TYPE_INT, TYPE_FLOAT] and typeof(b) in [TYPE_INT, TYPE_FLOAT]) or typeof(a) == TYPE_NIL:" "		elif true:" life Q-LIFE-25
mut M57-stance-ignored         src/engine/coach.gd '			return cost * 1.9' '			return cost' assist Q-ASSIST-01
mut M58-plan-ignored           src/engine/coach.gd '	if plan == "auto" or not PLANS.has(plan):' '	if true:' assist Q-ASSIST-03
mut M59-field-always-balanced  src/engine/coach.gd '	var base := Field.suggest_for(bw, over, inn.rules)' '	var base := "balanced"' assist Q-ASSIST-04
mut M60-xi-ignores-injury      src/engine/content.gd '	var idx: Array = range(sq.size()).filter(func(i): return not is_out(sq[i]))' '	var idx: Array = range(sq.size())' assist Q-ASSIST-06
mut M61-injury-never-heals     src/engine/career.gd '				p.inj.m = int(p.inj.m) - 1
				if int(p.inj.m) <= 0:
					p.erase("inj")
					if mine:' '				if int(p.inj.m) <= 0:
					p.erase("inj")
					if mine:' assist Q-ASSIST-07
mut M62-offseason-no-heal      src/engine/career.gd '					p.inj.m = int(p.inj.m) - 6' '					p.inj.m = int(p.inj.m) - 0' assist Q-ASSIST-10
mut M63-custom-limit-unchecked src/engine/field.gd '	if out > lim:' '	if false:' assist Q-ASSIST-11
mut M64-custom-field-unused    src/engine/cricket_match.gd '		if cust.size() == 9:' '		if false:' assist Q-ASSIST-11
mut M65-tap-mapping-mirrored   src/engine/field_geo.gd '	var sx := -1.0 if mirrored else 1.0' '	var sx := 1.0' assist Q-ASSIST-13
mut M66-never-sacked           src/engine/standing.gd '	if float(post.conf) <= SACK_AT:' '	if false:' jobs Q-JOB-06
mut M67-two-clubs-allowed      src/engine/standing.gd '		if slots.has(s):
			return false                         # one club and one country at a time, never more' '		if false:
			return false' jobs Q-JOB-03
mut M68-one-cup-a-season       src/engine/career.gd '	if int(c.get("win", 0)) + 1 < c.windows.size():' '	if false:' jobs Q-JOB-04
mut M69-upsets-count-the-same  src/engine/standing.gd 'weight * sgn * (1.4 + 3.4 * surprise))' 'weight * sgn * (1.4 + 3.4 * 0.5))' jobs Q-JOB-05
mut M70-country-needs-nothing  src/engine/standing.gd '	if nat_i < 0 and rep >= float(REP_REQ[3]) and int(c.get("coach_seasons", 0)) >= COUNTRY_MIN_SEASONS:' '	if nat_i < 0:' jobs Q-JOB-07
mut M71-nobody-gets-unhappy    src/engine/standing.gd '		if int(p.get("idle", 0)) >= 3 and float(Pl.overall(p)) >= mean - 3.0:' '		if false:' jobs Q-JOB-08
mut M72-empty-stands-ignored   src/engine/standing.gd '		d_conf -= 6.0                          # empty stands' '		d_conf -= 0.0' jobs Q-JOB-09
mut M73-old-saves-get-no-job   src/engine/standing.gd '			c.posts.append(new_post(c, int(c.level), int(c.user)))' '			pass' jobs Q-JOB-10
mut M74-captaincy-always-offered src/engine/standing.gd '	if rng.randf() >= CAP_CHANCE:' '	if false:' jobs Q-CAP-03
mut M75-temperament-ignored    src/engine/standing.gd '"ok": tmp >= CAP_TEMPERAMENT}' '"ok": true}' jobs Q-CAP-02
mut M76-captain-never-stripped src/engine/standing.gd '	if float(cp.conf) <= SACK_AT:
		out["stripped"] = true' '	if false:
		out["stripped"] = true' jobs Q-CAP-05
mut M77-captain-bowler-by-ai   src/engine/cricket_match.gd '(focus_mode() and not captain_mode())' '(focus_mode())' jobs Q-CAP-08
mut M78-state-slot-is-club     src/engine/standing.gd '{0: "club", 1: "state", 2: "club", 3: "country"}' '{0: "club", 1: "club", 2: "club", 3: "country"}' jobs Q-CAP-04
mut M79-fame-gains-the-same    src/engine/standing.gd '		d *= clampf(1.2 - float(c.rep) / 100.0, 0.3, 1.0)       # the better known you are, the less one more good season adds' '		d *= 1.0' jobs Q-CAP-07
mut M80-offers-ignore-rep      src/engine/standing.gd '		if rep < float(REP_REQ[l]):
			continue' '		if false:
			continue' jobs Q-JOB-07
mut M81-handover-keeps-armband src/engine/standing.gd '		if here.has(String(cp.team)):
			keep.append(cp)' '		if true:
			keep.append(cp)' jobs Q-CAP-06
# formats, calendar, dual duty, morale actions, speed
mut M82-duty-state-over-country src/engine/cal.gd 'const DUTY := {"country": 4, "league": 3, "state": 2, "club": 1}' 'const DUTY := {"country": 2, "league": 3, "state": 4, "club": 1}' calfmt Q-CAL-03
mut M83-clash-not-resolved   src/engine/cal.gd '		for k in range(1, group.size()):
			_auto_round(c, int(group[k]), best_w)' '		for k in range(1, 1):
			_auto_round(c, int(group[k]), best_w)' calfmt Q-CAL-04
mut M84-absence-not-recorded src/engine/cal.gd '	if last_k != "" and not res.is_empty():
		absent.append(last_k)' '	if false:
		absent.append(last_k)' calfmt Q-CAL-04
mut M85-person-plays-both    src/engine/cal.gd 'Tournament.auto_step(t, teams, [Career.ME] if player else [])' 'Tournament.auto_step(t, teams, [])' calfmt Q-CAL-04b
mut M86-club-slot-not-shared src/engine/cal.gd '	if level == 2:
		var club := member_index(c, 0)' '	if false:
		var club := member_index(c, 0)' calfmt Q-CAL-08
mut M87-follow-on-too-easy   src/engine/cricket_match.gd 'if lead >= int(r.get("follow_on", 200)):' 'if lead >= 100:' calfmt Q-FMT-07
mut M88-test-never-times-out src/engine/cricket_match.gd '		if balls_left(inn) <= 0:
			reason = "time"' '		if false:
			reason = "time"' calfmt Q-FMT-09
mut M89-hundred-six-ball-set src/engine/rules.gd '	r["bpo"] = 5' '	r["bpo"] = 6' calfmt Q-FMT-03
mut M90-odi-field-limit      src/engine/rules.gd '	r["mid_outside"] = 4' '	r["mid_outside"] = 5' calfmt Q-FMT-02
mut M91-action-is-free       src/engine/standing.gd '	h["mp"] = mp_of(h) - float(a.cost)' '	h["mp"] = mp_of(h)' calfmt Q-ACT-01
mut M92-full-stand-gains-all src/engine/standing.gd '			var room: float = clampf((100.0 - float(h.get(k, 50.0))) / 55.0, 0.15, 1.0)' '			var room: float = 1.0' calfmt Q-ACT-01
mut M93-3x-as-slow-as-2x     src/app/pacing.gd '	elif speed > 2.5:
		delay *= 0.4' '	elif speed > 2.5:
		delay *= 0.6' calfmt Q-SPD-01
mut M94-format-tempo-ignored src/engine/resolver.gd '	if not tp.is_empty():
		out["dot"] *= float(tp.dot)' '	if false:
		out["dot"] *= float(tp.dot)' calfmt Q-FMT-05
mut M95-innings-margin       src/engine/cricket_match.gd '"by": "innings", "margin": -lead2}' '"by": "innings", "margin": -lead2 + 1}' calfmt Q-FMT-08
mut M96-no-fall-back-team    src/engine/cal.gd '	if keep_one and c.player.mem.is_empty():' '	if false:' life Q-LIFE-15b
mut M97-board-brief-in-slide src/engine/standing.gd '				brief_mod = 0.35 if (f.size() >= 3 and f.slice(-3).count("L") == 3) else 1.0' '				brief_mod = 1.0' calfmt Q-ACT-03
mut M98-hundred-swaps-every-set src/engine/cricket_match.gd '		if inn.balls % Rules.end_balls(inn.rules) == 0:' '		if inn.balls % Rules.bpo(inn.rules) == 0:' calfmt Q-FMT-11
mut M99-hundred-three-sets-in-a-row src/engine/cricket_match.gd 'int(inn.get("consec", 1)) >= int(inn.rules.get("max_consecutive", 99)):' 'false:' calfmt Q-FMT-11
mut M100-wickets-need-no-batters src/engine/cricket_match.gd '		if outs != int(inn.wkts):' '		if false:' recovery Q-REC-09
mut M101-crease-state-unchecked src/engine/cricket_match.gd '			if String(inn.bc[int(inn.striker)].state) != "in" or String(inn.bc[int(inn.non)].state) != "in":' '			if false:' recovery Q-REC-09
mut M102-hundred-super-over-six-balls src/engine/rules.gd '	r["bpo"] = bpo(base)' '	r["bpo"] = 6' calfmt Q-FMT-12
mut M103-impossible-save-silent src/app/game.gd '	if d.is_empty() or not d.has("m") or not CricketMatch.valid_save(d.m):
		SaveStore.quarantine("match")
		notify("A saved match was found' '	if d.is_empty() or not d.has("m"):
		SaveStore.quarantine("match")
		notify("A saved match was found' recovery Q-REC-10
mut M104-batter-runs-unreconciled src/engine/cricket_match.gd '			if bat_runs + extra_total != int(inn.runs):' '			if false:' recovery Q-REC-09
mut M105-field-choice-absolute-temperature src/engine/ai.gd 'L.tau * 4.0 * spread / 0.74' 'L.tau * 3.0' calfmt Q-FMT-13
mut M106-checkpoint-not-compressed src/engine/save_store.gd '"body": body.compress(Z)}' '"body": body}' recovery Q-REC-11
mut M107-hint-reason-ignores-recommendation src/engine/ai.gd "	var attack: bool = best >= 4" "	var attack: bool = false" odds Q-HINT-01
mut M108-test-intent-ignores-level src/engine/ai.gd 'var habit: float = [1.5, 1.0, 0.75, 0.5][clampi(int(m.s.diff), 0, 3)]' 'var habit: float = 1.0' calfmt Q-FMT-14
echo; [ $FAILS -eq 0 ] && echo "ALL QA MUTATIONS CAUGHT" || echo "$FAILS NOT CAUGHT"; exit $((FAILS>0))
