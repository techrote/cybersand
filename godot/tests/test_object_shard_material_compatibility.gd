extends SceneTree

const MaterialOwner = preload("res://scripts/object_shard_owned_session.gd")
var checks: int = 0
var failures: Array[String] = []

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures.append(label)
	return ok

func exact(p: Dictionary, material: int) -> bool:
	return p.get("ok",false) and p.get("owner","") == "World" and int(p.get("material",-1)) == material and int(p.get("state_a",-1)) == 847 and int(p.get("state_b",-1)) == 34 and int(p.get("temperature",-1)) == 213

func run() -> void:
	check(ProjectSettings.get_setting("physics/2d/physics_engine") == "Rapier2D","selected backend")
	var view := SubViewport.new()
	view.world_2d = World2D.new()
	root.add_child(view)
	PhysicsServer2D.space_set_active(view.world_2d.space,false)
	var host := Node2D.new()
	view.add_child(host)
	var world: Object = ClassDB.instantiate(&"CyberNativeCellWorld")
	check(world.diagnostic_reset({"extent":Vector2i(128,128),"workbench":true,"workers":1}),"same native World")
	world.set_simulation_window_enabled(false)
	check(world.diagnostic_fill_rect(Vector2i(0,100),Vector2i(128,4),1),"native floor")
	check(world.simulation_tick(),"completed initial boundary")
	var owner: RefCounted = MaterialOwner.new()
	var admitted: Dictionary = owner.initialize_material_owner(host,world,Rect2i(0,0,128,128),0.0)
	if check(admitted.get("accepted",false),"scene-backed native owner"):
		for material: int in range(167,198):
			var point := Vector2i(material-150,20)
			check(world.object_shard_edit_cell(point,material,847,34,213).get("ok",false),"native developmental write %d" % material)
			check(exact(world.object_shard_inspect_cell(point),material),"native developmental readback %d" % material)
		check(owner.synchronize_population().get("accepted",false),"native/physical admission synchronization")
		var snapshot: Dictionary = owner.material_snapshot()
		for material: int in range(167,198):
			check(int(snapshot.world_material_counts[material]) == 1,"native population %d" % material)
			check(exact(world.object_shard_inspect_cell(Vector2i(material-150,20)),material),"native custody %d" % material)
		for shard: Dictionary in snapshot.shards:
			if shard.owns_inventory:
				for material: int in shard.materials:
					check(material < 167 or material >= 198,"flora excluded from rigid inventory")
		var point := Vector2i(17,20)
		check(not world.object_shard_edit_cell(point,10,0,0,213).get("ok",false),"reserved ID refusal")
		check(not world.object_shard_edit_cell(point,235,0,0,213).get("ok",false),"out-of-catalogue refusal")
		check(not world.object_shard_edit_cell(point,7,256,0,213).get("ok",false),"unsupported ordinary state refusal")
		check(not world.object_shard_edit_cell(point,3,0,0,213).get("ok",false),"invalid Water tuple refusal")
		check(exact(world.object_shard_inspect_cell(point),167),"refusals preserve original payload")
		var after: Dictionary = owner.material_snapshot()
		check(after.world_material_counts == snapshot.world_material_counts,"refusals preserve native census")
		check(after.accounting == snapshot.accounting,"refusals preserve accounting")
		# Equal material IDs can change colour without changing the World
		# material plane. Burn state must remain fresh on every full read.
		var wood := Vector2i(53,27)
		var pixel := (wood.x+128*wood.y)*4
		check(world.object_shard_edit_cell(wood,7,71,0,200).get("ok",false),"unlit Wood")
		var first: Dictionary = owner.material_snapshot(true)
		var original: PackedByteArray = first.world_rgba.slice(pixel,pixel+4)
		check(original.size()==4 and original[3]==255,"opaque Wood")
		check(world.object_shard_edit_cell(wood,7,71,24,200).get("ok",false),"burning Wood")
		var lit: Dictionary = owner.material_snapshot(true)
		check(first.world_materials == lit.world_materials,"same World material IDs")
		check(lit.world_rgba.slice(pixel,pixel+4)==PackedByteArray([192,82,35,255]),"visible burn colour")
		check(first.world_rgba.slice(pixel,pixel+4)==original and lit.world_rgba!=first.world_rgba,"older publication intact")
		check(owner.material_snapshot().world_rgba.is_empty(),"no colour plane in synchronization read")
		check(world.object_shard_edit_cell(wood,7,71,0,200).get("ok",false),"extinguished Wood")
		check(first.world_rgba == owner.material_snapshot(true).world_rgba,"exact colour restoration")
	owner.shutdown()
	check(not world.simulation_tick(),"retirement fences continuation")
	check(world.diagnostic_reset({"extent":Vector2i(128,128),"workbench":true}),"generation replacement")
	view.free()
	print("OBJECT_SHARD_MATERIAL_COMPATIBILITY ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,"failures":failures,"flora_cases":31}))
	quit(0 if failures.is_empty() else 1)
