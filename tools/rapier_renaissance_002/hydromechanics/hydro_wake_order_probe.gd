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

func observation(name: String, rectangles: Array, wave: bool) -> void:
	fixtures+=1
	var world: Variant = ClassDB.instantiate(&"CyberNativeCellWorld")
	var initial := sample_at(Vector2(128,168),0,rectangles)
	for i: int in rectangles.size():
		initial.states[i*17+9]=20.0
		initial.states[i*17+11]=20.0*(128.0*128.0+64.0*64.0)/12.0
	if not check(prepare(world,initial,[],wave),name+" prepared"): return
	var water: String = world.get_wave_flow_status().water_quantity
	var before := flux_observation(world)
	check(int(before.sum_flux)==0 and before.nonzero_faces.is_empty(),name+" initially stationary Water flux")
	var sample: Dictionary = initial.duplicate(true)
	for i: int in rectangles.size(): sample.states[i*17+6]=20.0
	if not check(world.prepare_workbench_coupling(sample.states,sample.geometry,sample.bodies,1,1,false),name+" moving sample accepted"): return
	var packet: Dictionary = world.workbench_coupling_results()
	if not check(packet.get("valid",false) and packet.get("rows",[]).size()==1,name+" response valid"): return
	var hydro: Dictionary = packet.rows[0].hydromechanics
	check(float(hydro.capacity_scale)==1.0,name+" numerical capacity inactive")
	check(water==world.get_wave_flow_status().water_quantity,name+" Water quantity unchanged")
	var state_hash: String = world.get_physical_state_hash()
	check(world.workbench_coupling_results()==packet and state_hash==world.get_physical_state_hash(),name+" immutable response readback")
	print("RR002_RESULT ",JSON.stringify(plain({"fixture":name,"classification":"actual supplementary native preparation; no World tick or Rapier",
		"water_law":"Wave" if wave else "Current","rectangles":rectangles,"position":[128,168],"angle":0,
		"velocity":[20,0],"omega":0,"mass":20,"inertia":sample.states[11],"dt":DT,"area":8192,
		"union_mask":full_mask(world),"hydromechanics":hydro,"wake":world.get_water_driver().get("wake",{}),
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
	print("RR002_TERMINAL ",JSON.stringify({"checks":checks,"failures":failures,"fixtures":fixtures,"schema":"rr002.hydro-wake-order.v1"}))
	quit(1 if failures else 0)
