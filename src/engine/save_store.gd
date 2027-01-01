class_name SaveStore
extends RefCounted
## Atomic, checksummed, versioned persistence. A match is saved after every fully resolved delivery.

const VERSION := 3          # v2: SHA-256 checksum (v1 used the engine's hash(), which is not guaranteed stable across engine versions); v3: the body is zstd-compressed
const Z := FileAccess.COMPRESSION_ZSTD
# Why v3: a match is saved after every ball and most of a long match's state is the repetitive per-ball log, so a five-day Test checkpoint reached 1.3 MB
# (about 1.5 GB of writes over one match). Compressed it is about a tenth of that. The checksum stays over the uncompressed body, so it still proves the
# state itself; v1 and v2 files still load.
const MAGIC := "CTX1"

static func _path(slot: String) -> String:
	return "user://%s.sav" % slot

static func _sha(body: PackedByteArray) -> String:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(body)
	return h.finish().hex_encode()

static func digest(data: Dictionary) -> String:
	## SHA-256 of a state, for tests and traces: equal digests mean byte-identical state.
	return _sha(var_to_bytes(data))

static func pack(data: Dictionary) -> PackedByteArray:
	var body := var_to_bytes(data)
	var wrapped := {"magic": MAGIC, "version": VERSION, "sha": _sha(body), "len": body.size(), "body": body.compress(Z)}
	return var_to_bytes(wrapped)

static func unpack(bytes: PackedByteArray) -> Dictionary:
	## Returns {} for anything that is not a complete, intact save: truncated, bit-flipped, foreign, or from a newer build.
	if bytes.size() < 16 or (bytes.decode_u32(0) & 0xFF) != TYPE_DICTIONARY:
		return {}   # cheap header check first: random bytes never reach the variant decoder
	var w = bytes_to_var(bytes)
	if typeof(w) != TYPE_DICTIONARY or w.get("magic", "") != MAGIC:
		return {}
	var ver := int(w.get("version", 0))
	if ver < 1 or ver > VERSION:
		return {}
	if ver >= 3 and var_to_bytes(w).size() != bytes.size():
		return {}      # the compressed body is padded to a multiple of four, and the decoder accepts a file cut inside that padding: refuse any file that is not exactly what it decodes to
	var body = w.get("body", PackedByteArray())
	if typeof(body) != TYPE_PACKED_BYTE_ARRAY:
		return {}
	if ver >= 3:
		var plain_len := int(w.get("len", -1))
		if plain_len < 8 or plain_len > 64 * 1024 * 1024 or body.size() < 1:
			return {}                      # a size that cannot be a match save: never hand it to the decompressor
		body = body.decompress(plain_len, Z)
	if body.size() != int(w.get("len", -1)):
		return {}
	if ver == 1:
		if hash(body) != int(w.get("crc", 0)):
			return {}
	elif _sha(body) != String(w.get("sha", "")):
		return {}
	if body.size() < 8 or (body.decode_u32(0) & 0xFF) != TYPE_DICTIONARY:
		return {}
	var d = bytes_to_var(body)
	return d if typeof(d) == TYPE_DICTIONARY else {}

static func roundtrip_ok(data: Dictionary) -> bool:
	return var_to_bytes(unpack(pack(data))) == var_to_bytes(data)

static func _read_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var bytes := f.get_buffer(f.get_length())
	f.close()
	return unpack(bytes)

static func write(slot: String, data: Dictionary) -> bool:
	## Write to .tmp, verify it reads back, keep the previous good file as .bak, then atomically rename over the live file.
	## A kill at any point leaves at least one complete save (read() tries .tmp, the live file, then .bak).
	var main := _path(slot)
	var tmp := main + ".tmp"
	var bak := main + ".bak"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_buffer(pack(data))
	f.flush()
	var werr := f.get_error()
	f.close()
	if werr != OK or _read_file(tmp).is_empty():
		DirAccess.remove_absolute(tmp)   # disk full or short write: the live save is untouched
		return false
	var dir := DirAccess.open("user://")
	if dir == null:
		return false
	if FileAccess.file_exists(main) and not _read_file(main).is_empty():
		dir.copy(main, bak)
	if dir.rename(tmp.get_file(), main.get_file()) != OK:
		# some platforms refuse to overwrite: fall back to remove-then-rename (read() can still recover from .tmp/.bak)
		dir.remove(main.get_file())
		return dir.rename(tmp.get_file(), main.get_file()) == OK
	return true

static func read(slot: String) -> Dictionary:
	var main := _path(slot)
	# .tmp is only ever left behind by an interrupted write and is always newer than the live file
	for p in [main + ".tmp", main, main + ".bak"]:
		var d := _read_file(p)
		if not d.is_empty():
			return d
	return {}

static func exists(slot: String) -> bool:
	return not read(slot).is_empty()

static func has_files(slot: String) -> bool:
	## True if any save file for the slot is on disk, readable or not. exists() answers "is there a usable save".
	for suffix in ["", ".tmp", ".bak"]:
		if FileAccess.file_exists(_path(slot) + suffix):
			return true
	return false

static func quarantine(slot: String) -> void:
	## Sets damaged save files aside as <slot>.sav.corrupt (kept for support; never silently deleted) and clears the live slot.
	var main := _path(slot)
	var dir := DirAccess.open("user://")
	if dir == null:
		return
	if FileAccess.file_exists(main):
		dir.copy(main, main + ".corrupt")
	remove(slot)

static func remove(slot: String) -> void:
	for suffix in ["", ".tmp", ".bak"]:
		if FileAccess.file_exists(_path(slot) + suffix):
			DirAccess.remove_absolute(_path(slot) + suffix)
