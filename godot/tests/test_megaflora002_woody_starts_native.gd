extends SceneTree

# Exercises the actual legacy setup boundary and disk persistence using the
# loaded bridge policy. Descriptor selection is a separate Workbench concern.
const Starts = preload("res://scripts/megaflora002_woody_starts.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
var checks := 0
var failures: Array[String] = []

func check(condition: bool,message: String) -> void:
	checks += 1
	if not condition: failures.append(message)

func _initialize() -> void:
	var bridge: Variant = ClassDB.instantiate(&"CyberDemoBridge")
	if bridge == null:
		printerr("WOODY_NATIVE_STARTS requires the real CyberDemoBridge extension")
		quit(1)
		return
	var policy: PackedInt32Array = bridge.default_liquid_policy()
	var provider_sha := FileAccess.get_sha256("res://scripts/megaflora002_woody_starts.gd")
	var setup_sha := FileAccess.get_sha256("res://scripts/workbench_setup.gd")
	print("WOODY_NATIVE_STARTS_INPUTS ",JSON.stringify({"provider_sha256":provider_sha,"setup_sha256":setup_sha,"policy":Array(policy)}))
	var index := 0
	for descriptor: Dictionary in Starts.descriptions():
		var id := str(descriptor.id)
		var start: Dictionary = Starts.create(id,policy)
		var error := Setup.validate(start)
		check(error.is_empty(),id+": real Setup.validate: "+error)
		check(int(start.material) == 2 and int(start.brush) == 2,id+": legacy selection fields")
		check(int(descriptor.brush) == 0 and int(descriptor.selected_material) >= 167,id+": botanical descriptor")
		var invalid_brush: Dictionary = start.duplicate(true)
		invalid_brush.brush = 0
		check(not Setup.validate(invalid_brush).is_empty(),id+": legacy zero brush must be rejected")
		var invalid_material: Dictionary = start.duplicate(true)
		invalid_material.material = int(descriptor.selected_material)
		check(not Setup.validate(invalid_material).is_empty(),id+": descriptor ID is not legacy selected material")
		var label := "mf002-woody-%d-%d" % [OS.get_process_id(),index]
		var path := Setup.DIRECTORY+"/setup-"+label+".json"
		check(not FileAccess.file_exists(path),id+": fresh isolated save path")
		if not FileAccess.file_exists(path):
			var saved := Setup.write_named(label,start)
			check(saved.is_empty(),id+": ordinary Save start: "+saved)
			if saved.is_empty():
				var reopened := Setup.read_named(label)
				check(reopened.has("setup") and not reopened.has("error"),id+": ordinary reopen")
				check(reopened.get("setup",{}) == start,id+": authored start roundtrip equality")
				check(DirAccess.remove_absolute(path) == OK,id+": remove only this test's saved start")
		print("WOODY_NATIVE_START ",JSON.stringify({"id":id,"validation_error":error,"rectangles":start.edits.size(),"descriptor_material":descriptor.selected_material,"legacy_material":start.material,"legacy_brush":start.brush}))
		index += 1
	bridge = null
	check(FileAccess.get_sha256("res://scripts/megaflora002_woody_starts.gd") == provider_sha,"provider source stable during qualification")
	check(FileAccess.get_sha256("res://scripts/workbench_setup.gd") == setup_sha,"setup source stable during qualification")
	print("WOODY_NATIVE_STARTS_RESULT ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,"failures":failures}))
	quit(0 if failures.is_empty() else 1)
