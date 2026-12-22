extends SceneTree
# Writes one grid as an ordinary named Workbench setup and proves it reads back unchanged.
# user args: plane.u16 width height sha256 label out_folder [surveys.json]
const Setup = preload("res://scripts/workbench_setup.gd")
const Baseline = preload("res://scripts/workbench_material_baseline.gd")
func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var size := Vector2i(int(a[1]),int(a[2]))
	var raw := FileAccess.get_file_as_bytes(a[0])
	var bridge: Object = ClassDB.instantiate(&"CyberDemoBridge")
	var setup: Dictionary = Setup.fresh(bridge.default_liquid_policy(),size)
	if a.size() > 6:
		var rows: Array = JSON.parse_string(FileAccess.get_file_as_string(a[6]))
		for r: Dictionary in rows:
			for k: String in ["material","change","ink"]: r[k] = int(r[k])
			for k: String in ["region","gate"]: r[k] = r[k].map(func(v: float) -> int: return int(v))
		setup["surveys"] = rows
	var err: String = Baseline.write_named(a[4],setup,{"schema":1,"extent":size,"cells":raw,"sha256":a[3]})
	if err.is_empty():
		var back: Dictionary = Baseline.read_named(a[4])
		if not back.get("flattened",false) or back.baseline.cells != raw: err = "round trip changed the plane: "+str(back.get("error",""))
	if err.is_empty():
		var from := ProjectSettings.globalize_path("user://workbench/setup-"+a[4]+".json")
		if DirAccess.copy_absolute(from,a[5].path_join("setup-"+a[4]+".json")) != OK: err = "copy failed"
	print("RA SAVE ",a[4]," ","ok" if err.is_empty() else "FAIL "+err)
	quit(0 if err.is_empty() else 1)
