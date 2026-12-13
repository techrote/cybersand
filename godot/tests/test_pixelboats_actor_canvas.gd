extends SceneTree

# Actual Rapier owner admission at each canvas's far end. No cellular-water
# or end-to-end-voyage claim: those have separate integrated witnesses.
const Session = preload("res://scripts/physical_actor_session.gd")
const Registry = preload("res://scripts/workbench_actor_catalog.gd")
const Boats = preload("res://scripts/pixelboat_profile.gd")
const Canvas = preload("res://scripts/pixelboats_canvas.gd")
const Effects = preload("res://scripts/physical_actor_effects.gd")
const RigEffects = preload("res://scripts/actor_rig_effects.gd")
var checks: int=0
var failures: int=0
var physics_ticks: int=0
var owner: Node2D

class SparseEffectWorld extends RefCounted:
	var cells: Dictionary={}
	var masks: Dictionary={}
	func material_at(x: int,y: int) -> int: return int(cells.get(Vector2i(x,y),0))
	func rigid_body_id_at(x: int,y: int) -> int: return int(masks.get(Vector2i(x,y),0))
	func emit_disc(x: int,y: int,radius: int,material: int) -> void:
		assert(radius==0)
		cells[Vector2i(x,y)]=material
	func has_failed() -> bool: return false

func _initialize() -> void: run.call_deferred()

func check(value: bool,label: String) -> bool:
	checks+=1
	if not value:
		failures+=1
		push_error("PIXELBOATS_ACTOR_CANVAS: "+label)
	return value

func actor(extent: Vector2i,model: StringName=Boats.ID) -> Dictionary:
	var control: Dictionary=Registry.default_control(str(model))
	control.source="human"
	return {"model":str(model),"instance_id":101,"position":Vector2(extent.x-96,extent.y*0.5),
		"producer":"human","usable_index":-1,"workbench_control":control,"canvas_extent":extent,
		"workbench_options":{"response":"LA-SELECTIVE","budget":20.0,"mass_multiplier":1.0,
			"inertia_multiplier":1.0,"thrust_multiplier":1.0,"torque_multiplier":1.0,"boost_multiplier":2.0}}

func admit(extent: Vector2i,model: StringName=Boats.ID) -> void:
	var definition:=actor(extent,model)
	if not check(Session.valid_definitions([definition]),"far-end actor validates "+str(extent)+" / "+str(model)): return
	var session=Session.new()
	owner.add_child(session)
	if check(session.configure([definition],owner.get_world_2d().space,11),"real Rapier session configures / "+session.last_error):
		check(session.bodies().size()==5,"hull and four equipment bodies exist")
		var packet: Dictionary=session.pack_workbench_sample()
		check(packet.get("bodies",[]).size()==5 and packet.get("states",PackedFloat64Array()).size()==170,
			"native sample carries ten actual hull/equipment proxies")
		if not packet.is_empty():
			check(float(packet.states[1])>extent.x-160,"actual proxy remains near selected canvas far end")
		for tick: int in 24:
			session.advance(1.0/60.0)
			session.bridge.step()
			session.complete_step()
			physics_ticks+=1
		check(session.bridge.manual_step_count()==24,"actual Rapier steps completed")
		for body: RigidBody2D in session.bodies():
			check(body.global_transform.is_finite() and body.linear_velocity.is_finite(),"finite actual body after stepping")
		session.close()
		check(not session.active() and session.bodies().is_empty() and session.bridge._body_rids.is_empty(),
			"close retires rig and bridge body ownership")
	else:
		session.close()
	session.free()
	check(owner.get_child_count()==0,"no retained session nodes")

func effects_at_far_end() -> void:
	var world:=SparseEffectWorld.new()
	world.cells[Vector2i(8000,400)]=2
	var tool=RigEffects.new()
	tool.apply(world,RigEffects.DIG,Vector2(8000.5,400.5),2,1.0,Vector2i(8192,1024))
	check(tool.kind==RigEffects.DIG and tool.writes_last==1 and world.cells[Vector2i(8000,400)]==0,
		"bounded rig effect reaches principal far end")
	check(tool.reads_last<=RigEffects.MAX_READS and tool.writes_last<=RigEffects.MAX_WRITES,"effect budgets retained")
	world.masks[Vector2i(8000,400)]=1
	var effects=Effects.new()
	var request: Dictionary={"actor_slot":0,"epoch":1,"sequence":1,"source_body_id":1,"source_part":0,
		"kind":"deposit","source":Vector2(8000.5,400.5),"origin":Vector2(8006.5,400.5),
		"radius":2,"strength":1.0,"material":2}
	var receipts: Array=effects.apply(world,[request],1,Vector2i(8192,1024))
	check(receipts.size()==1 and receipts[0].status=="applied" and receipts[0].changed_cells==13,
		"exclusive physical effects owner accepts principal extent and bounded writes")
	check(effects.apply(world,[],1,Vector2i(8192,2048))[0].reason=="world_extent","effects refuse excessive canvas area")

func run() -> void:
	if not check(ClassDB.class_exists(&"RapierPhysicsServer2D"),"accepted real Rapier present"):
		quit(1)
		return
	owner=Node2D.new()
	root.add_child(owner)
	var admitted_principal: int=0
	check(Boats.IDS.size()==9,"all nine successor vessel identities are present")
	for preset: Dictionary in Canvas.presets():
		var previous_failures: int=failures
		admit(preset.extent)
		if preset.extent==Vector2i(8192,1024) and failures==previous_failures:
			admitted_principal+=1
	for model: StringName in Boats.IDS:
		if model==Boats.ID: continue
		var previous_failures: int=failures
		admit(Vector2i(8192,1024),model)
		if failures==previous_failures: admitted_principal+=1
	check(admitted_principal==9,"nine actual principal-canvas vessel admissions completed")
	admit(Vector2i(384,256)) # historical positive-lower-bound compatibility
	for extent: Vector2i in [Vector2i(8193,1024),Vector2i(8192,2048)]:
		check(not Session.valid_definitions([actor(extent)]),"actor admission refuses side or area overflow")
	effects_at_far_end()
	owner.free()
	print("PIXELBOATS_ACTOR_CANVAS ","PASS" if failures==0 else "FAIL"," checks=",checks,
		" actual_physics_ticks=",physics_ticks," ordinary_canvas_presets=7 principal_vessel_types=",admitted_principal)
	quit(0 if failures==0 else 1)
