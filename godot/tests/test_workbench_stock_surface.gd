extends "res://tests/test_workbench_tracked_terrain.gd"

const Track = preload("res://scripts/pixeltanks/workbench_track_environment.gd")


# Use only the owner construction fixture. IDs 256, 259, 263 and 299 would
# alias Empty, Water, Wood and Red Brick if a sensor dropped the high byte.
func run() -> void:
	checked = Contract.validate(Contract.parse(FileAccess.get_file_as_string(DAM)).definition)
	world = ClassDB.instantiate(&"CyberNativeCellWorld")
	bridge = ClassDB.instantiate(&"CyberDemoBridge")
	var token := prepare(1)
	if token <= 0 or not bridge.commit_liquid_world(world, token):
		push_error(bridge.get_last_error())
		quit(1)
		return
	check(world.prepare_workbench_tracked_terrain(), "terrain owner")
	var ids := PackedInt32Array([255,256,259,260,263,278,299,301])
	for i: int in ids.size():
		world.emit_disc(110+i,95,0,ids[i],0)
	var occupied: PackedByteArray = world.get_cells()
	var actual: PackedInt32Array = world.get_cells16()
	var expected := ids.duplicate()
	expected[5] = 0 # ID 278 is a plant and cannot take a vehicle load.
	var crop := Rect2i(109,94,10,3)
	var support: PackedInt32Array = world.workbench_track_surface_crop16(crop.position,crop.size)
	var packet: Dictionary = world.take_render_snapshot(true,false)
	var captured: Dictionary = world.mechanical_terrain_snapshot(crop.position,crop.size)
	check(packet.get("channels") == 4, "wide snapshot auto-selected")
	check(captured.has("cells16") and support.size() == crop.get_area(), "full terrain IDs")
	if not failures.is_empty():
		quit(1)
		return
	for i: int in ids.size():
		var offset := 256*95 + 110 + i
		check(occupied[offset] == (255 if i == 0 else 10), "R8 sentinel")
		check(actual[offset] == ids[i], "full ID")
		check(captured.cells16[11+i] == ids[i], "terrain snapshot")
		check(support[11+i] == expected[i], "support crop")
		var probe: Dictionary = Track.probe({"rect":crop,"cells":support},
			Vector2(110+i,95), Vector2(110+i,95.9))
		check(int(probe.get("material_id",0)) == expected[i], "track sampler")
		check(packet.cells[offset*4]+packet.cells[offset*4+2]*256 == ids[i], "rendered ID")
	print("STOCK_SURFACE ", checks, " checks ", failures)
	quit(0 if failures.is_empty() else 1)
