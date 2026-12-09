extends SceneTree

var checks := 0
var failures: Array[String] = []
var records: Array = []

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok: failures.append(label)

func packet(count: int, serial: int = 1, high_owner: bool = false) -> Dictionary:
	var states := PackedFloat64Array()
	var geometry := PackedFloat64Array()
	var owners: Array[Dictionary] = []
	for index in range(count):
		var center := Vector2(50.5+index*24.0,50.5)
		states.append_array(PackedFloat64Array([index+1,center.x,center.y,0,9,9,0,0,0,2,serial,27,center.x,center.y,0,1.0/60.0,1]))
		geometry.append_array(PackedFloat64Array([0,0,9,9]))
		owners.append({"id":4096 if high_owner else index+1,"first_proxy":index+1,"count":1,
			"instance_id":7000+index,"generation":1,"budget":20.0,"gravity":0.0,
			"external_drive":false,"local_com":Vector2.ZERO})
	return {"states":states,"geometry":geometry,"owners":owners}

func prepare(native: Variant, value: Dictionary) -> bool:
	return native.prepare_workbench_coupling(value.states,value.geometry,value.owners,1,1,true)

func world() -> Variant:
	var native = ClassDB.instantiate(&"CyberNativeCellWorld")
	check(native.diagnostic_reset({"workbench":true,"extent":Vector2i(128,128),"workers":1,
		"displacement":0.0,"boundary":0.19,"contact":0.0,"cap":3.0}),"fresh authored native World")
	return native

func partial_refusal(kind: String) -> void:
	var native = world()
	check(native.diagnostic_fill_rect(Vector2i(53,55),Vector2i.ONE,3,7),kind+":Water authored")
	var hash_before: String = native.get_physical_state_hash()
	var bad := packet(1 if kind.begins_with("owner") else 64,1,kind.begins_with("owner"))
	match kind:
		"owner_mass": bad.states[9]=0
		"owner_geometry": bad.geometry[2]=-1
		"owner_nonfinite": bad.states[11]=NAN
		"proxy_tail_mass": bad.states[(64-1)*17+9]=0
		"proxy_tail_geometry": bad.geometry[(64-1)*4+2]=-1
		"proxy_duplicate_instance": bad.owners[63].instance_id=bad.owners[0].instance_id
	check(not prepare(native,bad),kind+":partial candidate refused")
	check(native.get_physical_state_hash()==hash_before and native.get_tick_index()==0,
		kind+":refusal preserves native material and tick")
	check(not native.workbench_coupling_results().get("valid",true),kind+":refusal cannot publish valid response")
	var good := packet(1)
	check(prepare(native,good),kind+":clean low-identity retry admitted")
	var result: Dictionary = native.workbench_coupling_results()
	check(result.valid and result.active_bodies==1 and result.active_proxies==1 and result.rows.size()==1,
		kind+":no high owner or proxy survives retry")
	if result.rows.size()==1:
		check(result.rows[0].id==1 and Vector2(result.rows[0].impulse).length()>0.00002,
			kind+":actual fresh Water reaction belongs to low owner")
	check(native.simulation_tick() and native.get_tick_index()==1,kind+":continued native step")
	records.append({"case":kind,"physical_hash":native.get_physical_state_hash(),"rows":result.rows})
	native=null

func run() -> void:
	for kind in ["owner_mass","owner_geometry","owner_nonfinite","proxy_tail_mass","proxy_tail_geometry","proxy_duplicate_instance"]:
		partial_refusal(kind)
	for count in [0,1,64,4096]:
		var native = world()
		var input := packet(count)
		check(prepare(native,input),"full retained bound admitted%d"%count)
		var result: Dictionary = native.workbench_coupling_results()
		check(result.valid and result.active_bodies==count and result.active_proxies==count
			and result.rows.size()==count,"exact full-bound roster%d"%count)
		check(native.simulation_tick(),"full-bound World advances%d"%count)
		check(native.diagnostic_reset({"workbench":true,"extent":Vector2i(128,128),"workers":4}),"bound reset%d"%count)
		check(prepare(native,packet(0)),"empty successor after bound%d"%count)
		result=native.workbench_coupling_results()
		check(result.valid and result.rows.is_empty() and result.active_bodies==0 and result.active_proxies==0,
			"all observations retired%d"%count)
		native=null
	var high = world()
	check(prepare(high,packet(1,1,true)),"sparse coherent owner4096 admitted")
	check(not prepare(high,packet(1,2,false)),"live owner cannot be silently replaced")
	check(prepare(high,packet(1,2,true)),"exact original high owner retry")
	var high_result: Dictionary = high.workbench_coupling_results()
	check(high_result.valid and high_result.rows.size()==1 and high_result.rows[0].id==4096,
		"sparse coherent owner identity preserved")
	check(high.simulation_tick(),"sparse coherent owner continues")
	high=null
	var report := {"ok":failures.is_empty(),"checks":checks,"failures":failures,"records":records}
	print("WORKBENCH_PENDING_ROSTER_BOUNDS ",JSON.stringify(report))
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--output="):
			var file:=FileAccess.open(argument.trim_prefix("--output="),FileAccess.WRITE)
			file.store_string(JSON.stringify(report));file.close()
	quit(0 if failures.is_empty() else 1)
