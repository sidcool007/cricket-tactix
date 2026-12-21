extends RefCounted
## Crash-safe checkpoints. Only fully resolved deliveries are ever saved.
## File = header line "CTX<schema> <sha256-of-payload>\n" + var_to_str payload.
## var_to_str keeps int/float types exact (JSON would not). Writes go to a temp
## file, the previous good file is kept as .bak, then the temp is renamed in.

const MAGIC := "CTX"


static func save(path: String, snapshot: Dictionary) -> bool:
	var payload := var_to_str(snapshot)
	var header := "%s%d %s\n" % [MAGIC, int(snapshot.get("schema_version", 0)), payload.sha256_text()]
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(header + payload)
	f.flush()
	f.close()
	if FileAccess.file_exists(path):
		DirAccess.rename_absolute(path, path + ".bak")
	return DirAccess.rename_absolute(tmp, path) == OK


## Returns {} if the file is missing, truncated or tampered with.
static func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var text := FileAccess.get_file_as_string(path)
	var nl := text.find("\n")
	if nl < 0 or not text.begins_with(MAGIC):
		return {}
	var parts := text.substr(0, nl).split(" ")
	var payload := text.substr(nl + 1)
	if parts.size() != 2 or parts[1] != payload.sha256_text():
		return {}
	var v = str_to_var(payload)
	return v if v is Dictionary else {}


## Loads the newest valid checkpoint, falling back to the previous one.
static func load_latest(path: String) -> Dictionary:
	var d := _read(path)
	if d.is_empty():
		d = _read(path + ".bak")
	return d


static func delete(path: String) -> void:
	for p in [path, path + ".bak", path + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
