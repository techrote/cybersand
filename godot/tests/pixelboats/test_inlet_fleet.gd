extends "res://tests/test_pixelboats_hydromechanics.gd"

const Inlet = preload("res://scripts/pixelboat_inlet.gd")
const Scenes = preload("res://scripts/pixelboats_scenes.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const Config = preload("res://scripts/pixelboats_config.gd")
const EXTENT := Vector2i(768,512)
var recipe: Dictionary
var requested: Dictionary
var controls: Dictionary
var changes: Dictionary
var chosen := &"pixelboat_motor"
var feel := "balanced"
var sea := "flotation"
var output := ""

func actor(_mass: float = 1.0, position: Vector2 = Vector2(354,290), angle: float = 0.0) -> Dictionary:
	var value := super.actor(1.0,position,angle)
	value.model = str(chosen)
	value.canvas_extent = EXTENT
	value.workbench_control = Registry.default_control(str(chosen))
	value.workbench_control.source = "human"
	value.workbench_options.merge(controls,true)
	return value

func prepare(sample: Dictionary, _wave: bool = true) -> bool:
	var generic := PackedFloat32Array()
	for member: Dictionary in sample.bodies:
		var offset := (int(member.first_proxy)-1)*17
		var values: PackedFloat64Array = sample.states
		var center := Vector2(values[offset+12],values[offset+13])-Vector2(member.get("hydromechanical_com_offset",Vector2.ZERO)).rotated(values[offset+3])
		generic.append_array(PackedFloat32Array([member.id,center.x,center.y,values[offset+3],values[offset+4],values[offset+5],values[offset+6],values[offset+7],values[offset+8],values[offset+9],values[offset+10]]))
	var options: Dictionary = ClassDB.class_call_static(&"CyberNativeCellWorld",&"gameplay_water_options")
	options.merge({"workbench_extent":EXTENT,"workbench_response":"LA-SELECTIVE","workbench_sample":sample,
		"region":PackedInt32Array([0,0,EXTENT.x,EXTENT.y]),"intent":"exploratory","definition_hash":checked.hash,
		"initial_bodies":generic,"workbench_worker_threads":1,"workbench_wave_flow":true,"workbench_wave_substeps":2,"workbench_ballistic":true},true)
	options.merge(changes,true)
	var cells: PackedInt32Array = Setup.rectangles(recipe).runs
	var token: int = bridge.prepare_liquid_world(world,cells,checked.transport.packed,
		PackedInt32Array(checked.definition.water_semantics),PackedInt32Array(),bridge.default_liquid_policy(),options)
	if token <= 0 or not bridge.commit_liquid_world(world,token):
		printerr(bridge.get_last_error())
		return false
	var settings := {"enabled":true,"launch_scale":1.4,"threshold":0.25,"budget":96,"upward_bias":0.65,"reaction_gain":0.0,"jet_enabled":false}
	return bool(world.set_water_spray(settings).get("accepted",false)) and bool(world.set_water_driver(Config.driver(requested,EXTENT,true)).get("accepted",false))

func drive(t: int) -> Vector2:
	if t < 600: return Vector2.ZERO
	if t < 840: return Vector2.UP
	if t < 930: return Vector2.ZERO
	if t < 1170: return Vector2.DOWN
	if t < 1230: return Vector2.RIGHT
	if t < 1350: return Vector2.LEFT
	return Vector2.ZERO

func test_case() -> void:
	recipe = Scenes.create(sea,bridge.default_liquid_policy(),EXTENT)
	requested = recipe.pixelboats.duplicate(true)
	requested.feel = feel
	var trial := OS.get_environment("CYBERSAND_BOAT_TRIAL") == "1"
	controls = Inlet.options(feel,chosen,trial)
	changes = {}
	if trial: changes[Inlet.PUSH] = 0
	var spawn: Array = recipe.actors[0].spawn
	if not start_boat(1.0, Vector2(spawn[0],spawn[1])): return
	var initial: String = world.get_wave_flow_status().water_quantity
	var path := output + "/" + str(chosen)+"_"+feel+"_"+sea
	var f := FileAccess.open(path+".csv",FileAccess.WRITE)
	f.store_line("tick,x,y,vx,vy,pitch,wet,area,propwet,us")
	for t: int in 1500:
		var before := Time.get_ticks_usec()
		if not step_action({"move":drive(t),"effort":1.0,"boat":{}}): break
		var cost := Time.get_ticks_usec() - before
		var pose: Dictionary = session.observation(0)
		var row: Dictionary = world.workbench_coupling_results().rows[0].get("hydromechanics",{})
		f.store_line("%d,%.6f,%.6f,%.6f,%.6f,%.6f,%.6f,%.6f,%.6f,%d"%[t+1,pose.position.x,pose.position.y,pose.velocity.x,pose.velocity.y,rad_to_deg(wrapf(pose.rotation,-PI,PI)),row.get("wet_area",0),row.get("area",0),row.get("propulsor_wetness",0),cost])
	f.close()
	var wf: Dictionary = world.get_wave_flow_status()
	check(wf.water_quantity == initial and session.tick == 1500 and world.get_tick_index()==session.tick,"conserved and complete "+path)
	var result := {"model":str(chosen),"feel":feel,"sea":sea,"spawn":spawn,"water_start":initial,"ticks":session.tick,
		"native_tick":world.get_tick_index(),"wave":wf,"spray":world.get_water_spray(),"driver":world.get_water_driver(),"options":controls}
	f=FileAccess.open(path+".json",FileAccess.WRITE)
	f.store_string(JSON.stringify(result,"  "))
	f.close()
	print("INLET ",path," ",session.tick," ",wf.water_quantity," ",initial)

func run() -> void:
	output = OS.get_environment("BOATS_OUTPUT")
	if output.is_empty(): quit(1); return
	DirAccess.make_dir_recursive_absolute(output)
	checked = Contract.validate(Contract.parse(FileAccess.get_file_as_string("res://tests/fixtures/lcb/lcb.dam.water.freemass.reference.v1.json")).definition)
	bridge = ClassDB.instantiate(&"CyberDemoBridge")
	host = Node2D.new()
	root.add_child(host)
	for item: String in OS.get_environment("BOATS_LIST").split(",",false):
		var parts := item.split(":")
		chosen = StringName("pixelboat_"+parts[0])
		feel = parts[1] if parts.size() > 1 else "balanced"
		sea = parts[2] if parts.size() > 2 else "flotation"
		test_case()
		if failures > 0: break
	if session != null:
		session.close()
		session.free()
	host.free()
	print("INLET_DONE ",checks," checks ",failures," failures")
	quit(1 if failures else 0)
