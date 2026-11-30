extends "res://adapter_common.gd"

# A fixed eight-body physical workload with either one or eight exact rectangle
# proxies per body. All exterior wake candidate positions are the same; internal
# seams consume candidate attempts. No World tick or Rapier step is executed.
const POSITIONS := [Vector2(64,136),Vector2(144,136),Vector2(224,136),Vector2(304,136),
	Vector2(64,184),Vector2(144,184),Vector2(224,184),Vector2(304,184)]
var fixtures := 0
var reference_mask := ""
var reference_quantity := ""

func composite_sample(split: bool, reverse_ids: bool, speed: float, stationary_prefix: bool = false) -> Dictionary:
	var rectangles: Array = []
	if split:
		for i: int in 8: rectangles.append([-14+i*4,0,4,16])
	else: rectangles=[[0,0,32,16]]
	var states := PackedFloat64Array()
	var geometry := PackedFloat64Array()
	var bodies: Array = []
	var logical_by_owner: Array = []
	for order: int in 8:
		var logical: int = 7-order if reverse_ids else order
		var position: Vector2 = POSITIONS[logical]
		var body_speed: float = 0.0 if stationary_prefix and logical<6 else speed
		var first_proxy: int = states.size()/17+1
		for r: Array in rectangles:
			var proxy_id: int = states.size()/17+1
			var centre: Vector2 = position+Vector2(r[0],r[1])
			states.append_array(PackedFloat64Array([proxy_id,centre.x,centre.y,0,r[2],r[3],body_speed,0,0,
				20,1,20.0*(32*32+16*16)/12.0,position.x,position.y,.4,DT,1]))
			geometry.append_array(PackedFloat64Array(r))
		bodies.append({"id":order+1,"instance_id":1001+logical,"generation":1,"first_proxy":first_proxy,
			"count":rectangles.size(),"budget":20.0,"gravity":156.0,"external_drive":false,
			"hydromechanics":{"density":.02,"drag":1.0,"slam":1.0},"hydromechanical_probe":Vector2(-18,0)})
		logical_by_owner.append(logical)
	return {"session":1,"epoch":1,"states":states,"geometry":geometry,"bodies":bodies,
		"logical_by_owner":logical_by_owner,"rectangles":rectangles}

func local_observations(world: Variant) -> Dictionary:
	var bytes := PackedByteArray()
	var total_occupied := 0
	var fields: Array = []
	for logical: int in 8:
		var centre: Vector2 = POSITIONS[logical]
		var occupied := 0
		var flux: Array = []
		var flux_sum: int = 0
		for y: int in range(int(centre.y)-12,int(centre.y)+12):
			for x: int in range(int(centre.x)-20,int(centre.x)+20):
				var present: bool = world.rigid_body_id_at(x,y)>0
				bytes.append(int(present));occupied+=int(present)
				var cell: Dictionary = world.inspect_wave_flow_cell(Vector2i(x,y))
				var value: int = cell.face_flux
				if value!=0: flux.append([x,y,value]);flux_sum+=value
		total_occupied+=occupied
		fields.append({"logical":logical,"position":centre,"occupied_cells":occupied,"face_flux":flux,"sum_flux":flux_sum})
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256);context.update(bytes)
	return {"union_mask_sha256":context.finish().hex_encode(),"total_occupied_cells":total_occupied,"bodies":fields}

func observation(name: String, split: bool, reverse_ids: bool, wave: bool, stationary_prefix: bool = false) -> void:
	fixtures+=1
	var world: Variant = ClassDB.instantiate(&"CyberNativeCellWorld")
	var initial: Dictionary = composite_sample(split,reverse_ids,0)
	var cleared: Array = []
	for position: Vector2 in POSITIONS: cleared.append([int(position.x)-16,int(position.y)-8,32,16,0])
	if not check(prepare(world,initial,cleared,wave),name+" prepared"): return
	check(bool(world.get_water_driver().available)==wave,name+" actual Water law")
	var quantity: String = world.get_wave_flow_status().water_quantity
	var before := local_observations(world)
	for value: Dictionary in before.bodies:
		check(value.face_flux.is_empty(),name+" initial flux empty "+str(value.logical))
	var sample: Dictionary = composite_sample(split,reverse_ids,20,stationary_prefix)
	if not check(world.prepare_workbench_coupling(sample.states,sample.geometry,sample.bodies,1,1,true),name+" moving sample accepted"): return
	var packet: Dictionary = world.workbench_coupling_results()
	if not check(packet.get("valid",false) and packet.get("rows",[]).size()==8,name+" eight responses"): return
	var bodies: Array = []
	for row: Dictionary in packet.rows:
		var logical: int = int(row.instance_id)-1001
		check(logical>=0 and logical<8,name+" physical identity mapped")
		check(int(row.displaced)==0 and int(row.unresolved)==0 and Vector2(row.correction)==Vector2.ZERO,name+" no displacement/correction "+str(logical))
		check(float(row.hydromechanics.capacity_scale)==1.0,name+" capacity inactive "+str(logical))
		bodies.append({"logical":logical,"owner_id":row.id,"instance_id":row.instance_id,"position":POSITIONS[logical],
			"velocity":[0 if stationary_prefix and logical<6 else 20,0],"hydromechanics":row.hydromechanics,"response":row})
	var after := local_observations(world)
	check(after.total_occupied_cells==4096,name+" exact eight-body occupancy")
	check(quantity==world.get_wave_flow_status().water_quantity,name+" quantity unchanged")
	if reference_mask.is_empty(): reference_mask=after.union_mask_sha256;reference_quantity=quantity
	check(after.union_mask_sha256==reference_mask and quantity==reference_quantity,name+" equivalent physical occupancy/quantity")
	var wake: Dictionary = world.get_water_driver().get("wake",{})
	check(int(wake.last_sample_points)<=1024,name+" original global work bound")
	check(int(wake.last_sample_points)>0 if wave else int(wake.last_sample_points)==0,name+" wake participation")
	var hash_before: String = world.get_physical_state_hash()
	check(world.workbench_coupling_results()==packet and hash_before==world.get_physical_state_hash(),name+" pure repeated response")
	print("RR002_RESULT ",JSON.stringify(plain({"fixture":name,"classification":"actual supplementary native multi-owner preparation; no World tick or Rapier",
		"body_count":8,"proxy_count":sample.states.size()/17,"rectangles_per_body":sample.rectangles,
		"water_law":"Wave" if wave else "Current","reverse_owner_ids":reverse_ids,"stationary_first_six_logical_bodies":stationary_prefix,"omega":0,"dt":DT,
		"mass_per_body":20,"inertia_per_body":20.0*(32*32+16*16)/12.0,"water_quantity":quantity,
		"initial_solid_cells_emptied":cleared,"before":before,"after":after,"bodies":bodies,"wake":wake})))

func run() -> void:
	if not check(ClassDB.class_exists(&"CyberDemoBridge") and ClassDB.class_exists(&"CyberNativeCellWorld"),"native loaded"):
		quit(1);return
	check(not ClassDB.class_exists(&"RapierPhysicsServer2D"),"no Rapier in multi-owner witness")
	transport=Transport.resolve(Transport.preset(0));bridge=ClassDB.instantiate(&"CyberDemoBridge")
	observation("current_single",false,false,false)
	observation("current_split",true,false,false)
	observation("wave_single",false,false,true)
	observation("wave_split",true,false,true)
	observation("wave_split_reverse_ids",true,true,true)
	observation("wave_split_six_stationary",true,false,true,true)
	observation("wave_split_six_stationary_reverse_ids",true,true,true,true)
	print("RR002_TERMINAL ",JSON.stringify({"checks":checks,"failures":failures,"fixtures":fixtures,"schema":"rr002.hydro-multi-owner-wake.v1"}))
	quit(1 if failures else 0)
