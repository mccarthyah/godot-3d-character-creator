class_name PresetStore
extends RefCounted
## Reads and writes character presets as small JSON files inside user://.
##
## Presets are stored per slot (A/B/C) so they survive editor restarts and
## work the same way in exported builds.

const SLOTS: Array[String] = ["A", "B", "C"]


static func slot_path(slot: String) -> String:
	return "user://presets/slot_%s.json" % slot


static func exists(slot: String) -> bool:
	return FileAccess.file_exists(slot_path(slot))


static func save(slot: String, params: CharacterParams) -> bool:
	var root := DirAccess.open("user://")
	if root == null:
		return false
	if not root.dir_exists("presets"):
		if root.make_dir("presets") != OK:
			return false
	var file := FileAccess.open(slot_path(slot), FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(params.to_dict(), "", true, true))
	file.close()
	return true


static func load(slot: String) -> CharacterParams:
	var path := slot_path(slot)
	if not FileAccess.file_exists(path):
		return null
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return null
	var text := file.get_as_text()
	file.close()
	var json := JSON.new()
	if json.parse(text) != OK or not json.data is Dictionary:
		return null
	return CharacterParams.parse(json.data)
