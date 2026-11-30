extends SceneTree

# RR002 research reconstruction after the temporary executor was lost.
# Actual supplementary native adapter; no Rapier is loaded or stepped.
const Transport = preload("res://transport_profiles.gd")
const SIZE := Vector2i(384, 256)
const DT := 1.0 / 60.0
var failures := 0
var checks := 0
var bridge: Variant
var transport: Dictionary

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		push_error("RR002_HYDRO: " + label)
	return ok

func plain(value: Variant) -> Variant:
	if value is Vector2 or value is Vector2i: return [value.x, value.y]
	if value is Dictionary:
		var result := {}
		for key: Variant in value: result[str(key)] = plain(value[key])
		return result
	if value is Array or value is PackedInt32Array or value is PackedFloat64Array:
		var result: Array = []
		for item: Variant in value: result.append(plain(item))
		return result
	return value

func sample_at(position: Vector2, angle: float, rectangles: Array) -> Dictionary:
	var states := PackedFloat64Array()
	var geometry := PackedFloat64Array()
	for i: int in rectangles.size():
		var r: Array = rectangles[i]
		var center := position + Vector2(r[0], r[1]).rotated(angle)
		states.append_array(PackedFloat64Array([i + 1, center.x, center.y, angle, r[2], r[3], 0, 0, 0, 3.5, 1, 210, position.x, position.y, .4, DT, 1]))
		geometry.append_array(PackedFloat64Array(r))
	return {"session":1, "epoch":1, "states":states, "geometry":geometry,
		"bodies":[{"id":1, "instance_id":1, "generation":1, "first_proxy":1, "count":rectangles.size(), "budget":20.0,
			"gravity":156.0, "external_drive":false, "hydromechanics":{"density":.02,"drag":1.0,"slam":1.0},
			"hydromechanical_probe":Vector2(-14,3)}]}

func prepare(world: Variant, sample: Dictionary, extra: Array, wave_enabled: bool = true) -> bool:
	var s: PackedFloat64Array = sample.states
	var generic := PackedFloat32Array([1,s[12],s[13],s[3],24,12,s[6],s[7],s[8],s[9],1])
	var options := {"workbench_extent":SIZE, "workbench_response":"LA-SELECTIVE", "workbench_sample":sample,
		"region":PackedInt32Array([0,0,SIZE.x,SIZE.y]), "intent":"exploratory", "definition_hash":"rr002-hydro-adapter-recovered-v1".sha256_text(),
		"initial_bodies":generic,"workbench_worker_threads":1}
	if wave_enabled: options.workbench_wave_flow=true
	var cells := PackedInt32Array([0,252,384,4,1,0,0,4,252,1,380,0,4,252,1,4,96,376,156,3])
	for r: Array in extra: cells.append_array(PackedInt32Array(r))
	var token: int = bridge.prepare_liquid_world(world,cells,transport.packed,PackedInt32Array([1,8,12,0]),PackedInt32Array(),bridge.default_liquid_policy(),options)
	if token <= 0: print("RR002_PREPARATION ", bridge.get_last_error())
	return token > 0 and bridge.commit_liquid_world(world,token)

func census(world: Variant) -> Dictionary:
	var result := {"left_water":0,"right_water":0,"above_water":0,"below_water":0,"cavity_water":0,"cavity_empty":0}
	for y: int in range(114,126):
		result.left_water += int(world.stored_material_at(115,y)==3)
		result.right_water += int(world.stored_material_at(140,y)==3)
	for x: int in range(116,140):
		result.above_water += int(world.stored_material_at(x,113)==3)
		result.below_water += int(world.stored_material_at(x,126)==3)
	for y: int in range(116,124):
		for x: int in range(118,138):
			result.cavity_water += int(world.stored_material_at(x,y)==3)
			result.cavity_empty += int(world.stored_material_at(x,y)==0)
	return result

func union_mask(world: Variant, count: int) -> Dictionary:
	var bytes := PackedByteArray()
	var counts: Array = []
	counts.resize(count)
	counts.fill(0)
	for y: int in range(64,160):
		for x: int in range(96,160):
			var id: int = world.rigid_body_id_at(x,y)
			bytes.append(int(id>0))
			if id>0 and id<=count: counts[id-1] += 1
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(bytes)
	return {"region":[96,64,64,96],"boolean_sha256":context.finish().hex_encode(),"per_proxy_centres":counts}

func fixture(name: String, extra: Array = [], position: Vector2 = Vector2(128,120), angle: float = 0.0,
		rectangles: Array = [[0,0,24,12]], resolve_overlap: bool = false) -> void:
	var world: Variant = ClassDB.instantiate(&"CyberNativeCellWorld")
	var sample := sample_at(position,angle,rectangles)
	if not check(prepare(world,sample,extra),name+" prepared"): return
	var before: String = world.get_wave_flow_status().get("water_quantity", "unavailable")
	if not check(world.prepare_workbench_coupling(sample.states,sample.geometry,sample.bodies,1,1,resolve_overlap),name+" coupling accepted"): return
	var packet: Dictionary = world.workbench_coupling_results()
	if not check(packet.get("valid",false) and packet.get("rows",[]).size()==1 and packet.rows[0].has("hydromechanics"),name+" hydro receipt"): return
	var hash_before: String = world.get_physical_state_hash()
	var repeated: Dictionary = world.workbench_coupling_results()
	var pure: bool = repeated==packet and world.get_physical_state_hash()==hash_before
	check(pure,name+" immutable readback")
	var after: String = world.get_wave_flow_status().get("water_quantity", "unavailable")
	check(before==after,name+" Water conserved")
	var nodes: Array = []
	for r: Array in rectangles: nodes.append(int(ceil(float(r[2])/2.0))*int(ceil(float(r[3])/2.0)))
	print("RR002_RESULT ", JSON.stringify(plain({"fixture":name,"classification":"actual supplementary native adapter; no Rapier",
		"position":position,"angle":angle,"mass":3.5,"inertia":210,"dt":DT,"rectangles":rectangles,"extra_material_rectangles":extra,
		"resolve_overlap":resolve_overlap,"water_before":before,"water_after":after,"readback_pure":pure,
		"local_material_census":census(world),"union_mask":union_mask(world,rectangles.size()),"volume_nodes_per_proxy":nodes,
		"hydromechanics":packet.rows[0].hydromechanics,"total_response":packet.rows[0]})))

func run() -> void:
	if not check(ClassDB.class_exists(&"CyberDemoBridge") and ClassDB.class_exists(&"CyberNativeCellWorld"),"native classes loaded"):
		quit(1); return
	check(not ClassDB.class_exists(&"RapierPhysicsServer2D"),"Rapier absent from isolated adapter probe")
	transport = Transport.resolve(Transport.preset(0))
	bridge = ClassDB.instantiate(&"CyberDemoBridge")
	fixture("open_submerged")
	for x: int in [140,141,142,144]: fixture("right_wall_x%d" % x,[[x,110,1,20,1]])
	for x: int in [115,114,113,111]: fixture("left_wall_x%d" % x,[[x,110,1,20,1]])
	fixture("bilateral_gauges_left_touching",[[115,110,1,20,1],[141,110,1,20,1]])
	fixture("bilateral_noncontact",[[114,110,1,20,1],[141,110,1,20,1]])
	fixture("right_upper_half",[[141,110,1,10,1]])
	fixture("right_lower_half",[[141,120,1,10,1]])
	fixture("right_wall_above",[[141,96,1,14,1]])
	fixture("right_wall_below",[[141,130,1,20,1]])
	fixture("horizontal_baffle_above",[[110,110,36,1,1]])
	fixture("closed_corridor_control",[[115,96,1,156,1],[141,96,1,156,1]])
	fixture("lava_gauge_static",[[141,110,1,20,8]])
	fixture("oil_gauge_static",[[141,110,1,20,16]])
	var frame: Array = [[0,-5,24,2],[0,5,24,2],[-11,0,2,8],[11,0,2,8]]
	fixture("frame_water_cavity",[],Vector2(128,120),0,frame)
	fixture("frame_empty_cavity",[[118,116,20,8,0]],Vector2(128,120),0,frame)
	var covers := {"single":[[0,0,24,12]],"horizontal_1_11":[[0,-5.5,24,1],[0,.5,24,11]],
		"horizontal_3_9":[[0,-4.5,24,3],[0,1.5,24,9]],"vertical_1_23":[[-11.5,0,1,12],[.5,0,23,12]]}
	for phase: float in [0.0,.25,.5,.75]:
		for angle: float in [0.0,.3]:
			for name: String in covers:
				fixture("cover_%s_phase%.2f_angle%.2f" % [name,phase,angle],[],Vector2(128,96+phase),angle,covers[name])
	fixture("open_submerged_resolve",[],Vector2(128,120),0,[[0,0,24,12]],true)
	fixture("right_wall_x141_resolve",[[141,110,1,20,1]],Vector2(128,120),0,[[0,0,24,12]],true)
	print("RR002_TERMINAL ",JSON.stringify({"checks":checks,"failures":failures,"fixtures":55,"schema":"rr002.native-adapter.v2"}))
	quit(1 if failures else 0)
