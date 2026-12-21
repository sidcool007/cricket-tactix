extends RefCounted
## PCG32 (XSH-RR). Integer-only, so a seed yields the same stream on every
## platform and Godot version. The engine never uses Godot's global RNG.

const MULT := 6364136223846793005

var state: int = 0
var inc: int = 0


func _init(seed_value: int = 0, seq: int = 54) -> void:
	reseed(seed_value, seq)


func reseed(seed_value: int, seq: int = 54) -> void:
	state = 0
	inc = (seq << 1) | 1
	next_u32()
	state += seed_value
	next_u32()


static func _lsr(x: int, n: int) -> int:
	return (x >> n) & ((1 << (64 - n)) - 1)


func next_u32() -> int:
	var old := state
	state = old * MULT + inc  # int64 wrap-around is intentional
	var xorshifted := _lsr(_lsr(old, 18) ^ old, 27) & 0xFFFFFFFF
	var rot := _lsr(old, 59)
	return ((xorshifted >> rot) | (xorshifted << ((-rot) & 31))) & 0xFFFFFFFF


## Unbiased integer in [0, bound).
func rand_int(bound: int) -> int:
	assert(bound > 0)
	var threshold := (0x100000000 - bound) % bound
	while true:
		var r := next_u32()
		if r >= threshold:
			return r % bound
	return 0


## Index chosen proportionally to non-negative integer weights.
func weighted_index(weights: Array) -> int:
	var total := 0
	for w in weights:
		total += int(w)
	if total <= 0:
		return 0
	var r := rand_int(total)
	for i in weights.size():
		r -= int(weights[i])
		if r < 0:
			return i
	return weights.size() - 1


## True with probability p (resolution 1/1,000,000).
func chance(p: float) -> bool:
	return rand_int(1000000) < int(p * 1000000.0)


func to_dict() -> Dictionary:
	return {
		"hi": _lsr(state, 32), "lo": state & 0xFFFFFFFF,
		"ihi": _lsr(inc, 32), "ilo": inc & 0xFFFFFFFF,
	}


func from_dict(d: Dictionary) -> void:
	state = (int(d["hi"]) << 32) | int(d["lo"])
	inc = (int(d["ihi"]) << 32) | int(d["ilo"])
