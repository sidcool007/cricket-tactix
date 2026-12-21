class_name SaveStore
extends RefCounted
## Atomic, checksummed, versioned persistence. A match is saved after every fully resolved delivery.

const VERSION := 1
const MAGIC := "CTX1"

static func _path(slot: String) -> String:
	return "user://%s.sav" % slot

static func pack(data: Dictionary) -> PackedByteArray:
	var body := var_to_bytes(data)
	var wrapped := {"magic": MAGIC, "version": VERSION, "crc": hash(body), "len": body.size(), "body": body}
	return var_to_bytes(wrapped)

static func unpack(bytes: PackedByteArray) -> Dictionary:
	var w = bytes_to_var(bytes)
	if typeof(w) != TYPE_DICTIONARY or w.get("magic", "") != MAGIC:
		return {}
	var body: PackedByteArray = w.get("body", PackedByteArray())
	if body.size() != int(w.get("len", -1)) or hash(body) != int(w.get("crc", 0)):
		return {}
	var d = bytes_to_var(body)
	return d if typeof(d) == TYPE_DICTIONARY else {}

static func roundtrip_ok(data: Dictionary) -> bool:
	return var_to_bytes(unpack(pack(data))) == var_to_bytes(data)

static func write(slot: String, data: Dictionary) -> bool:
	var tmp := _path(slot) + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_buffer(pack(data))
	f.close()
	var dir := DirAccess.open("user://")
	if dir == null:
		return false
	if FileAccess.file_exists(_path(slot)):
		dir.remove(_path(slot).get_file())
	return dir.rename(tmp.get_file(), _path(slot).get_file()) == OK

static func read(slot: String) -> Dictionary:
	if not FileAccess.file_exists(_path(slot)):
		return {}
	var f := FileAccess.open(_path(slot), FileAccess.READ)
	if f == null:
		return {}
	var d := unpack(f.get_buffer(f.get_length()))
	f.close()
	return d

static func exists(slot: String) -> bool:
	return FileAccess.file_exists(_path(slot))

static func remove(slot: String) -> void:
	if FileAccess.file_exists(_path(slot)):
		DirAccess.open("user://").remove(_path(slot).get_file())
