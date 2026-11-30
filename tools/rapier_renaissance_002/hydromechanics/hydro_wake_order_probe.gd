extends "res://adapter_common.gd"

# Exact same large solid. Ascending/descending columns have identical candidate
# surface-node positions, different traversal. The single rectangle also changes
# node spacing because the donor clamps each edge to at most 32 wake samples.
# Current controls disable wake; Wave controls expose bounded wake allocation.
# No native tick or Rapier step is executed. This measures the preparation and
# copied response transaction, not a complete momentum-conserving fluid model.
var fixtures := 0

func full_mask(world: Variant) -> Dictionary:
	var bytes := PackedByteArray()
	var occupied := 0
	for y: int in range(120,216):
		for x: int in range(48,208):
			var present: bool = world.rigid_body_id_at(x,y)>0
			bytes.append(int(present));occupied+=int(present)
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256);context.update(bytes)
	return {"region":[48,120,160,96],"occupied_cells":occupied,"sha256":context.finish().hex_encode()}

func flux_observation(world: Variant) -> Dictionary:
	var faces: Array = []
	var sum_flux: int = 0
	for y: int in range(120,216):
		for x: int in range(48,208):
			var value: Dictionary = world.inspect_wave_flow_cell(Vector2i(x,y))
			var flux: int = value.face_flux
			if flux!=0:
				faces.append([x,y,flux]);sum_flux+=flux
	return {"region":[48,120,160,96],"nonzero_faces":faces,"sum_flux":sum_flux}

func observation(name: String, rectangles: Array, wave: bool,
		dimensions: Vector2 = Vector2(128,64), motion_x: float = 20.0) -> void:
	fixtures+=1
	var world: Variant = ClassDB.instantiate(&"CyberNativeCellWorld")
	var initial := sample_at(Vector2(128,168),0,rectangles)
	for i: int in rectangles.size():
		initial.states[i*17+9]=20.0
		initial.states[i*17+11]=20.0*dimensions.length_squared()/12.0
	# Remove authoritative Water from the already occupied solid before the
	# measured transaction. This permits the normal overlap/wake path without
	# material ejection changing the exterior field or confounding proxy order.
	var cleared := [int(128-dimensions.x*.5),int(168-dimensions.y*.5),int(dimensions.x),int(dimensions.y),0]
	if not check(prepare(world,initial,[cleared],wave),name+" prepared"): return
	check(bool(world.get_water_driver().available)==wave,name+" actual Water law")
	var water: String = world.get_wave_flow_status().water_quantity
	var before := flux_observation(world)
	check(int(before.sum_flux)==0 and before.nonzero_faces.is_empty(),name+" initially stationary Water flux")
	var sample: Dictionary = initial.duplicate(true)
	for i: int in rectangles.size(): sample.states[i*17+6]=motion_x
	if not check(world.prepare_workbench_coupling(sample.states,sample.geometry,sample.bodies,1,1,true),name+" moving sample accepted"): return
	var packet: Dictionary = world.workbench_coupling_results()
	if not check(packet.get("valid",false) and packet.get("rows",[]).size()==1,name+" response valid"): return
	var hydro: Dictionary = packet.rows[0].hydromechanics
	check(int(packet.rows[0].displaced)==0 and int(packet.rows[0].unresolved)==0 and Vector2(packet.rows[0].correction)==Vector2.ZERO,name+" no overlap displacement or correction")
	check(float(hydro.capacity_scale)==1.0,name+" numerical capacity inactive")
	check(water==world.get_wave_flow_status().water_quantity,name+" Water quantity unchanged")
	var wake: Dictionary = world.get_water_driver().get("wake",{})
	check(int(wake.last_changed_faces)>0 if wave else int(wake.last_changed_faces)==0,name+" expected wake gate participation")
	var state_hash: String = world.get_physical_state_hash()
	check(world.workbench_coupling_results()==packet and state_hash==world.get_physical_state_hash(),name+" immutable response readback")
	print("RR002_RESULT ",JSON.stringify(plain({"fixture":name,"classification":"actual supplementary native preparation; no World tick or Rapier",
		"water_law":"Wave" if wave else "Current","rectangles":rectangles,"position":[128,168],"angle":0,
		"velocity":[motion_x,0],"omega":0,"mass":20,"inertia":sample.states[11],"dt":DT,"area":dimensions.x*dimensions.y,
		"union_mask":full_mask(world),"hydromechanics":hydro,"wake":wake,"total_response":packet.rows[0],
		"overlap_resolution":true,"initial_solid_cells_emptied":cleared,
		"water_quantity":water,"flux_before":before,"flux_after":flux_observation(world)})))

func run() -> void:
	if not check(ClassDB.class_exists(&"CyberDemoBridge") and ClassDB.class_exists(&"CyberNativeCellWorld"),"native loaded"):
		quit(1);return
	check(not ClassDB.class_exists(&"RapierPhysicsServer2D"),"no Rapier in wake-order controls")
	transport=Transport.resolve(Transport.preset(0));bridge=ClassDB.instantiate(&"CyberDemoBridge")
	var columns: Array = []
	for i: int in 8: columns.append([-56+i*16,0,16,64])
	var reverse: Array = columns.duplicate(true);reverse.reverse()
	for wave: bool in [false,true]:
		var law := "wave" if wave else "current"
		observation(law+"_single",[[0,0,128,64]],wave)
		observation(law+"_columns_ascending",columns,wave)
		observation(law+"_columns_descending",reverse,wave)
	var small_columns: Array = []
	for i: int in 8: small_columns.append([-14+i*4,0,4,16])
	var small_reverse: Array = small_columns.duplicate(true);small_reverse.reverse()
	for wave: bool in [false,true]:
		var law := "wave" if wave else "current"
		observation(law+"_small_columns_ascending",small_columns,wave,Vector2(32,16))
		observation(law+"_small_columns_descending",small_reverse,wave,Vector2(32,16))
	observation("wave_reverse_columns_ascending",columns,true,Vector2(128,64),-20)
	observation("wave_reverse_columns_descending",reverse,true,Vector2(128,64),-20)
	print("RR002_TERMINAL ",JSON.stringify({"checks":checks,"failures":failures,"fixtures":fixtures,"schema":"rr002.hydro-wake-order.v1"}))
	quit(1 if failures else 0)
