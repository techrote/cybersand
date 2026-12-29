extends SceneTree

# Read-only inspection of the actual committed native runtime. This probe is
# not an application screenshot or a material interaction experiment.
func _initialize() -> void:
	var output := OS.get_environment("MIG001_CATALOGUE_OUTPUT")
	if output.is_empty() or not ClassDB.class_exists(&"CyberDemoBridge"):
		push_error("MIG001: output path and actual native bridge are required")
		quit(1)
		return
	var bridge: Variant = ClassDB.instantiate(&"CyberDemoBridge")
	var catalogue: Dictionary = bridge.inspect_material_catalogue()
	var paint: PackedInt32Array = preload("res://scripts/workbench_paint_editor_executor.gd").native_materials()
	var native_path := "res://addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll" if OS.get_name() == "Windows" else "res://addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so"
	var record := {"schema":"cybersand-material-gameplay-catalogue-v1",
		"application_source":OS.get_environment("MIG001_SOURCE"),
		"scope":"read-only compiled native catalogue and admitted PAINT identities; no behavior execution",
		"godot":Engine.get_version_info().string,"os":OS.get_name(),
		"native_sha256":FileAccess.get_sha256(native_path),"paint_ids":Array(paint),
		"catalogue":catalogue}
	var file := FileAccess.open(output,FileAccess.WRITE)
	if file == null:
		push_error("MIG001: cannot retain native catalogue")
		quit(1)
		return
	file.store_string(JSON.stringify(record,"\t")+"\n")
	print("MIG001_CATALOGUE allocated=",catalogue.get("allocated_slots",-1),
		" paint_ids=",paint.size()," nonempty=",paint.size()-1,
		" sha256=",FileAccess.get_sha256(output))
	var expected := preload("res://tests/district_catalogue.gd").expected_paint_palette()
	quit(0 if catalogue.get("allocated_slots",0)==329 and catalogue.get("materials",[]).size()==329 and paint==expected else 1)
