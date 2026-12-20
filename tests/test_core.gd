extends RefCounted
## RNG and data-file sanity.

const Rng = preload("res://engine/core/rng.gd")
const Data = preload("res://engine/core/data.gd")


func test_pcg32_reference_vectors(t) -> void:
	var r = Rng.new(42, 54)
	var expect := [0xa15c02b7, 0x7b47f409, 0xba1d3330, 0x83d2f293, 0xbfa4784b, 0xcbed606e]
	for v in expect:
		t.eq(r.next_u32(), v, "PCG32 reference output")


func test_rng_bounds_and_distribution(t) -> void:
	var r = Rng.new(7)
	var counts := [0, 0, 0, 0, 0, 0]
	for i in 60000:
		var v: int = r.rand_int(6)
		t.ok(v >= 0 and v < 6, "rand_int within bound")
		counts[v] += 1
	for c in counts:
		t.ok(c > 9400 and c < 10600, "roughly uniform (%d)" % c)
	var w := [0, 0]
	for i in 20000:
		w[r.weighted_index([1, 3])] += 1
	t.ok(w[1] > w[0] * 2.7 and w[1] < w[0] * 3.3, "weighted_index ratio ~3:1")


func test_rng_state_roundtrip(t) -> void:
	var a = Rng.new(99)
	for i in 10:
		a.next_u32()
	var b = Rng.new(0)
	b.from_dict(a.to_dict())
	for i in 20:
		t.eq(a.next_u32(), b.next_u32(), "restored stream continues identically")


func test_data_files_valid(t) -> void:
	var n: Dictionary = Data.nations()
	t.eq(n.size(), 10, "ten sample nations")
	for id in n:
		var team: Dictionary = n[id]
		t.eq(team.xi.size(), 11, id + " has an XI of 11")
		var bowlers := 0
		var keepers := 0
		var ids := {}
		for p in team.players:
			ids[p.id] = true
			if p.bowling.style != "none":
				bowlers += 1
				t.ok(p.bowling.repertoire.size() > 0, p.id + " has deliveries")
			if p.keeper:
				keepers += 1
		for x in team.xi:
			t.ok(ids.has(x), "XI member exists: " + x)
		t.ok(bowlers >= 5, id + " has >=5 bowlers in squad")
		t.eq(keepers, 1, id + " has one keeper")
