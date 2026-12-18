extends SceneTree
## Test the actual editor, preset JSON and exported scene with a custom face.
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _run() -> void:
	var old := CharacterParams.parse({"version": 3, "eye_color": "227744ff"})
	_check(old.eye_color == Color("227744") and old.face_shape == "classic"
		and old.mouth_style == "smile" and old.eye_size == 1.0, "Legacy face defaults")
	var bad := CharacterParams.parse({"brow_style": "invalid", "eye_size": 30, "mouth_width": "wide"})
	_check(bad.brow_style == "soft" and is_equal_approx(bad.eye_size, 1.2)
		and bad.mouth_width == 1.0, "Invalid face controls")

	var main := preload("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	var ui: CreatorUI = main.get_node("Overlay/UI")
	var character: Character = main.get_node("CharacterRoot")
	var head := character._head
	var original: Mesh = head.get_node("Face").mesh
	var base := CharacterParams.new()
	base.accessory = "glasses"
	base.outfit = "astral"
	base.facial_hair = "trimmed"
	base.hair_style = "bob"
	base.height = 1.91
	ui.set_params(base)
	ui._edit_face()
	_check(ui._pages["Face"].get_parent().visible and not ui._pages["Wardrobe"].get_parent().visible, "Face panel not open")
	ui._cycle("face_shape", 1)
	ui._cycle("eye_shape", 2)
	ui._cycle("mouth_style", 4)
	ui._cycle("brow_style", 2)
	for prop in CharacterParams.FACE_RANGES:
		ui._sliders[prop].value = ui._sliders[prop].max_value
	ui._on_swatch("eye_color", Color("3377bb"))
	await process_frame
	await process_frame
	var p := ui.get_params()
	_check(p.face_shape == "round" and p.eye_shape == "almond" and p.mouth_style == "laugh"
		and p.brow_style == "arched", "Selectors did not apply")
	for prop in CharacterParams.FACE_RANGES:
		_check(is_equal_approx(p.get(prop), CharacterParams.FACE_RANGES[prop].y), "Slider " + prop)
	var face: Mesh = head.get_node("Face").mesh
	_check(face != original and face.get_aabb() != original.get_aabb(), "Head profile unchanged")
	var left: Node3D = head.get_node("Eyes/Left")
	_check(left.position.x < -0.40 and left.scale.x > 1.3 and left.rotation.z < -0.3, "Eye transform")
	_check(head.get_node("Eyes/Left/Iris").material_override.albedo_color == p.eye_color, "Iris colour")
	_check(head.get_node("Teeth").visible and head.get_node("Tongue").visible, "Laugh details")
	_check(head.get_node("BrowLeft").mesh != null and head.get_node("Glasses").visible, "Brows and glasses")
	var slot := "face_test_%d" % Time.get_ticks_usec()
	if PresetStore.save(slot, p):
		var restored := PresetStore.load(slot)
		_check(restored != null and restored.to_dict() == p.to_dict(), "Preset round trip")
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PresetStore.slot_path(slot)))
	else:
		_check(false, "Could not save face preset")

	character._eye_group.scale.y = 0.08
	_check_export(character, "user://" + slot + ".tscn")
	ui._cycle("brow_style", 3)
	ui._cycle("mouth_style", -4)
	await process_frame
	await process_frame
	_check(not head.get_node("BrowRight").visible and not head.get_node("Teeth").visible
		and not head.get_node("Tongue").visible, "Hidden features remained visible")
	_check(head.get_node("Face").mesh == face, "Expression rebuilt the head")
	ui._reset_face()
	_check(ui.get_params().to_dict() == base.to_dict(), "Face reset affected other selections")
	await process_frame
	await process_frame
	var jaw: MeshInstance3D = head.get_node("FacialHair/Jaw")
	var width := jaw.mesh.get_aabb().size.x
	ui._cycle("face_shape", 3)
	ui._sliders.jaw_width.value = 1.16
	await process_frame
	await process_frame
	var wider: MeshInstance3D = head.get_node("FacialHair/Jaw")
	_check(wider.mesh.get_aabb().size.x > width, "Beard did not follow the wider jaw")
	ui.reset_view_requested.emit()
	_check(not ui._pages["Face"].get_parent().visible and ui._pages["Wardrobe"].get_parent().visible, "Did not return to wardrobe")
	print("Face checks finished with %d failures" % failures)
	quit(1 if failures else 0)


func _check_export(character: Character, path: String) -> void:
	var avatar := character.export_copy()
	for child in avatar.find_children("*", "", true, false):
		child.owner = avatar
	var packed := PackedScene.new()
	var error := packed.pack(avatar)
	avatar.free()
	if error != OK or ResourceSaver.save(packed, path) != OK:
		_check(false, "Could not save scene")
		return
	var scene := ResourceLoader.load(path, "PackedScene", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if not scene:
		_check(false, "Could not reopen scene")
		return
	var model := scene.instantiate()
	var head := model.get_node(Character.Motion.NECK + "/Head")
	for part in ["Face", "Mouth", "Teeth", "Tongue", "BrowLeft", "BrowRight"]:
		var node: MeshInstance3D = head.get_node(part)
		var live: MeshInstance3D = character._head.get_node(part)
		_check(node.visible and node.mesh.get_aabb().is_equal_approx(live.mesh.get_aabb()), "Exported " + part)
	_check(head.get_node("Eyes").scale.y == 1.0 and head.get_node("Eyes/Left").transform.is_equal_approx(
		character._head.get_node("Eyes/Left").transform), "Blink changed exported eyes")
	model.free()
