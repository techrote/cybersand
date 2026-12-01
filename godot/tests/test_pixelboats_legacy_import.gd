extends SceneTree

const Import = preload("res://scripts/pixelboats_legacy_import.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const Catalog = preload("res://scripts/workbench_actor_catalog.gd")
const Session = preload("res://scripts/physical_actor_session.gd")
var checks := 0
var failures := 0
var actual_physics_ticks := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool,label: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		push_error("PIXELBOATS LEGACY IMPORT: "+label)
	return ok

func run() -> void:
	if not check(ClassDB.class_exists(&"CyberDemoBridge"),"native policy interface installed"):
		quit(1)
		return
	var bridge: Object = ClassDB.instantiate(&"CyberDemoBridge")
	var policy: PackedInt32Array = bridge.call(&"default_liquid_policy")
	var authored := Setup.fresh(policy,Vector2i(512,512))
	var actor := Setup.instance("pixelboat_motor",1,Vector2(256.25,211.75))
	actor.hash = Import.predecessor_hash()
	actor.options.boat = {"thrust_multiplier":1.25,"throttle_slew":3.1}
	actor.options.hydromechanics = {"density":0.025,"drag":0.8,"slam":1.3}
	actor.options.mass_multiplier = 1.2
	actor.spawn_rotation_degrees = 7.25
	authored.actors = [actor]
	authored.next_id = 2
	authored.selected = 1
	authored.edits = [[0,400,512,112,Setup.WALL],[10,280,492,120,Setup.WATER]]
	var original := JSON.stringify(authored,"",true,true)
	check(Import.predecessor_hash()!=Catalog.definition_hash("pixelboat_motor"),"predecessor identity differs from current rig")
	check(not Setup.validate(authored).is_empty(),"ordinary load still refuses old identity")
	var result := Import.convert_authored_start(authored)
	if not check(not result.has("error"),"known predecessor imports / "+str(result.get("error",""))):
		quit(1)
		return
	check(int(result.converted_actors)==1 and Setup.validate(result.setup).is_empty(),"all current setup validation retained")
	check(JSON.stringify(authored,"",true,true)==original,"source object unchanged")
	var expected: Dictionary = authored.duplicate(true)
	expected.actors[0].hash = Catalog.definition_hash("pixelboat_motor")
	check(JSON.stringify(result.setup,"",true,true)==JSON.stringify(expected,"",true,true),"only known hash changes; authored values preserved")
	check(Catalog.part_count("pixelboat_motor")==5 and Catalog.proxy_count("pixelboat_motor")==10,"current five-body ten-proxy model selected")
	var unknown: Dictionary = authored.duplicate(true)
	unknown.actors[0].hash = "wb-physical-v1:"+("0".repeat(64))
	check(Import.convert_authored_start(unknown).has("error"),"unknown hash refused")
	var bad_model: Dictionary = authored.duplicate(true)
	bad_model.actors[0].model = "unknown_historical_boat"
	check(Import.convert_authored_start(bad_model).has("error"),"unknown model refused")
	check(Import.convert_authored_start({"version":1,"capsule":{},"actors":authored.actors}).has("error"),"live snapshot shape refused")
	var mixed: Dictionary = authored.duplicate(true)
	mixed["capsule"] = {}
	check(Import.convert_authored_start(mixed).has("error"),"live snapshot fields rejected")
	var outside: Dictionary = authored.duplicate(true)
	outside.actors[0].spawn = [1,1]
	check(Import.convert_authored_start(outside).has("error"),"current geometry bounds enforced")
	var capacity: Dictionary = authored.duplicate(true)
	capacity.sandbox_capacity = Setup.SandboxCapacity.defaults()
	capacity.sandbox_capacity.body_limit = 1
	check(Import.convert_authored_start(capacity).has("error"),"old one-body budget cannot admit five bodies")
	check(Import.convert_authored_start(expected).has("error"),"current setup is not mislabeled as imported")

	var label := "legacy-witness-"+Crypto.new().generate_random_bytes(6).hex_encode()
	var source := Setup._path(label)
	DirAccess.make_dir_recursive_absolute(Setup.DIRECTORY)
	var bytes := ("\n"+JSON.stringify(authored,"\t",true,true)+"\n").to_utf8_buffer()
	var file := FileAccess.open(source,FileAccess.WRITE)
	if check(file!=null,"fixture source created"):
		file.store_buffer(bytes)
		file.close()
		var before := FileAccess.get_sha256(source)
		var loaded := Import.read_named(label)
		check(not loaded.has("error"),"named import admitted / "+str(loaded.get("error","")))
		check(FileAccess.get_file_as_bytes(source)==bytes and FileAccess.get_sha256(source)==before,"original bytes preserved")
		if not loaded.has("error"):
			check(str(loaded.source_sha256)==before,"receipt hashes actual original bytes")
			check(loaded.suggested_name!=label and not FileAccess.file_exists(Setup._path(loaded.suggested_name)),"distinct unused Save-start destination")
			check(Setup.write_named(loaded.suggested_name,loaded.setup).is_empty(),"normal Save succeeds")
			check(not Setup.read_named(loaded.suggested_name).has("error"),"ordinary strict reopen succeeds")
			check(FileAccess.get_file_as_bytes(source)==bytes,"saving import preserves original")
			DirAccess.remove_absolute(Setup._path(loaded.suggested_name))
		DirAccess.remove_absolute(source)

	if check(ClassDB.class_exists(&"RapierPhysicsServer2D"),"actual accepted Rapier installed"):
		var owner := Node2D.new()
		root.add_child(owner)
		var definitions: Array = Setup.physical_definitions(result.setup)
		check(Session.valid_definitions(definitions),"imported physical definitions validate")
		var session = Session.new()
		owner.add_child(session)
		if check(session.configure(definitions,owner.get_world_2d().space,31),"actual current construction / "+session.last_error):
			check(session.bodies().size()==5,"five actual bodies constructed")
			var sample: Dictionary = session.pack_workbench_sample()
			check(sample.get("bodies",[]).size()==5 and sample.get("states",PackedFloat64Array()).size()==170,"ten actual native occupancy proxies")
			for tick: int in 12:
				session.advance(1.0/60.0)
				session.bridge.step()
				session.complete_step()
				actual_physics_ticks += 1
			for body: RigidBody2D in session.bodies():
				check(body.global_transform.is_finite() and body.linear_velocity.is_finite(),"finite current body")
		session.close()
		check(session.bodies().is_empty() and session.bridge._body_rids.is_empty(),"body ownership retired")
		session.free()
		owner.free()
	print("PIXELBOATS_LEGACY_IMPORT ","PASS" if failures==0 else "FAIL"," checks=",checks," actual_physics_ticks=",actual_physics_ticks," source_commit=",Import.PREDECESSOR_COMMIT)
	quit(0 if failures==0 else 1)
