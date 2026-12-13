extends SceneTree

## Controlled published poses qualify the actual native adapter, not flight/CCD.
const Contract = preload("res://scripts/microscenario_contract.gd")
const Aircraft = preload("res://scripts/pixelflyers/catalogue.gd")
const Structure = preload("res://scripts/pixelflyers/aircraft_structure.gd")
const DT := 1.0 / 60.0
var checks := 0
var failures := 0
var bridge: Variant
var world: Variant
var checked: Dictionary
var observations: Array[Dictionary] = []
var stress_result: Dictionary = {}
var tiny_inertia_result: Dictionary = {}

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		push_error("AIRCRAFT_NATIVE: " + label)
	return ok

func sample(count: int, material: bool, serial: int = 1, origin := Vector2(180,80),
		com_local := Vector2.ZERO, mass: float = 5.0, inertia: float = 1000.0, angle: float = 0.0) -> Dictionary:
	var value := {"session":711,"epoch":711,"states":PackedFloat64Array(),
		"geometry":PackedFloat64Array(),"bodies":[],"generic":PackedFloat32Array()}
	var centers: Array[Vector2] = []
	var mean := Vector2.ZERO
	for index: int in count:
		var point := Vector2((index % 16)*2,(index / 16)*2)
		centers.append(point)
		mean += point
	mean /= count
	for index: int in count:
		var local: Vector2 = centers[index]-mean
		var position: Vector2 = origin+local.rotated(angle)
		var com: Vector2 = origin+com_local.rotated(angle)
		value.states.append_array(PackedFloat64Array([index+1,position.x,position.y,angle,
			1,1,80,0,0,mass,serial,inertia,com.x,com.y,0.4,DT,711]))
		value.geometry.append_array(PackedFloat64Array([local.x-com_local.x,local.y-com_local.y,1,1]))
	# Current native preparation keeps the separate physical packet at the
	# rigid origin. Custom COM is explicit in the compound hull sample above.
	value.generic = PackedFloat32Array([1,origin.x,origin.y,angle,32,16,80,0,0,mass,serial])
	value.bodies.append({"id":1,"instance_id":711,"generation":711,"first_proxy":1,"count":count,
		"budget":20.0,"gravity":92.0,"external_drive":false,"local_com":com_local})
	if material: value.bodies[0].material_geometry = true
	return value

func prepare(value: Dictionary, rects := PackedInt32Array([0,240,512,8,1])) -> int:
	return bridge.prepare_liquid_world(world,rects,checked.transport.packed,
		PackedInt32Array(checked.definition.water_semantics),PackedInt32Array(),
		bridge.default_liquid_policy(),{"workbench_extent":Vector2i(512,256),
			"workbench_response":"LA-SELECTIVE","workbench_sample":value,
			"region":PackedInt32Array([0,0,512,256]),"intent":"exploratory",
			"definition_hash":checked.hash,"initial_bodies":value.generic,"workbench_worker_threads":1})

func live(value: Dictionary, resolve: bool = true) -> bool:
	return world.prepare_workbench_coupling(value.states,value.geometry,value.bodies,value.session,value.epoch,resolve)

func install(value: Dictionary, rects := PackedInt32Array([0,240,512,8,1])) -> bool:
	var token := prepare(value,rects)
	return token > 0 and bridge.commit_liquid_world(world,token)

func admission() -> void:
	for entry: Array in [[8,false,true],[9,false,false],[128,true,true],[129,true,false]]:
		var value := sample(entry[0],entry[1])
		var previous_revision: int = world.get_revision()
		var previous_result: Dictionary = world.workbench_coupling_results()
		var token := prepare(value)
		check((token > 0) == bool(entry[2]),"count=%d material=%s admission=%s" % entry)
		check(world.get_revision() == previous_revision and world.workbench_coupling_results() == previous_result,
			"prepare preserves the prior live native World")
		if token > 0:
			check(bridge.commit_liquid_world(world,token),"admitted owner commits")
			check(live(value),"admitted full proxy roster reaches actual contact solver")
			var result: Dictionary = world.workbench_coupling_results()
			check(result.active_proxies == entry[0] and result.rows.size() == 1,
				"every proxy retains one physical response owner")
			check(int(result.get("material_rectangle_limit",0)) == 128,"native reports explicit material rectangle limit")
	var malformed := sample(9,true)
	malformed.bodies[0].material_geometry = 1
	check(prepare(malformed) == 0,"numeric opt-in rejected")
	malformed = sample(9,true)
	malformed.bodies[0].dynamic_mass = true
	check(prepare(malformed) == 0,"aircraft cargo cannot claim boat flooding ownership")

func changing_mass() -> void:
	var initial := sample(12,true,1,Vector2(180,80),Vector2(2.25,-1.75))
	var wrong_origin: Dictionary = initial.duplicate(true)
	wrong_origin.generic[1] += 2.25
	wrong_origin.generic[2] -= 1.75
	var prior_world_revision: int = world.get_revision()
	check(prepare(wrong_origin)==0,"COM substituted for current physical origin is refused")
	check(world.get_revision()==prior_world_revision,"wrong bootstrap origin preserves the running native World")
	if not check(install(initial) and live(initial),"non-area-centroid material COM is admitted"): return
	var changed := sample(12,true,2,Vector2(181,81),Vector2(-3.0,2.5),4.0,900.0)
	if not check(live(changed),"payload mass/inertia and common COM shift accepted"): return
	var accepted: Dictionary = world.workbench_coupling_results()
	check(accepted.rows[0].mass == 4.0 and accepted.rows[0].inertia == 900.0,
		"actual accepted response uses new mass and inertia")
	check(accepted.rows[0].com == Vector2(178,83.5),"actual new COM retained")
	var bad := sample(12,true,3,Vector2(181,81),Vector2(-3,2.5),4,900)
	bad.geometry[4] += 0.5
	bad.states[18] += 0.5
	var prior_mask: int = world.rigid_body_id_at(170,81)
	var prior_revision: int = world.get_revision()
	check(not live(bad),"single-proxy layout mutation refused until reconstruction")
	check(prior_mask > 0 and world.rigid_body_id_at(170,81) == prior_mask and world.get_revision() == prior_revision,
		"refusal preserves the accepted actual occupancy and material revision")
	check(world.workbench_coupling_results().rows.is_empty(),"invalid publication exposes no reusable stale impulses")
	check(live(sample(12,true,3,Vector2(181,81),Vector2(-3,2.5),4,900)),"valid sample recovers after refusal")
	for kind: String in ["mass","inertia","offset","flag"]:
		bad = sample(12,true,4,Vector2(181,81),Vector2(-3,2.5),4,900)
		if kind == "mass":
			for offset: int in range(0,bad.states.size(),17): bad.states[offset+9] = 1001.0
		elif kind == "inertia":
			for offset: int in range(0,bad.states.size(),17): bad.states[offset+11] = 1e9+1.0
		elif kind == "offset":
			bad = sample(12,true,4,Vector2(181,81),Vector2(-65,2.5),4,900)
		else: bad.bodies[0].material_geometry = false
		check(not live(bad),kind+" bound or immutable opt-in refused atomically")
	check(not world.has_failed(),"refused input leaves native owner recoverable")
	var legacy := sample(8,false)
	check(install(legacy) and live(legacy),"legacy owner remains admitted")
	check(not live(sample(8,false,2,Vector2(180,80),Vector2.ZERO,4,900)),
		"legacy immutable mass/inertia contract remains enforced")

func tiny_inertia_admission() -> void:
	var source := Aircraft.initial_state("pxf_wisp")
	var material := Structure.new()
	if not check(bool(material.configure(Vector2i(2,2),PackedByteArray([7,7,7,7]),[],
			float(source.structure.mass_scale)).get("accepted",false)),"actual tiny Wood geometry configures"): return
	var geometry := material.snapshot()
	var mass := float(PackedFloat32Array([geometry.mass])[0])
	var inertia := float(PackedFloat32Array([geometry.inertia])[0])
	if not check(mass>=0.000000001 and inertia>=0.000000001 and inertia<0.01,
			"native material fixture lies within real admission and below the former floor"): return
	var value := sample(1,true,1,Vector2(180,80),Vector2.ZERO,mass,inertia)
	value.states[4] = 2.0
	value.states[5] = 2.0
	value.geometry[2] = 2.0
	value.geometry[3] = 2.0
	value.generic[4] = 2.0
	value.generic[5] = 2.0
	if not check(install(value) and live(value),"actual native coupling accepts the tiny material mass and inertia"): return
	var result: Dictionary = world.workbench_coupling_results()
	check(result.rows.size()==1 and float(result.rows[0].mass)==mass and float(result.rows[0].inertia)==inertia,
		"native response preserves tiny physical values without a 0.01 substitution")
	var serial := 2
	for property: String in ["mass","inertia"]:
		var invalid: Dictionary = value.duplicate(true)
		invalid.states[10] = serial
		invalid.states[9 if property=="mass" else 11] = 0.0000000005
		var revision: int = world.get_revision()
		check(not live(invalid) and not world.has_failed() and world.get_revision()==revision,
			"native "+property+" minimum of 1e-9 remains enforced atomically")
		var valid: Dictionary = value.duplicate(true)
		valid.states[10] = serial
		check(live(valid),"tiny material owner remains usable after "+property+" refusal")
		serial += 1
	tiny_inertia_result = {"material":7,"occupied_cells":4,"mass":mass,"inertia":inertia,
		"native_minimum":0.000000001,"accepted":true,"scope":"actual native preparation/live response and minimum-bound refusal"}

func count_sand() -> int:
	var count := 0
	for y: int in range(60,140):
		for x: int in range(60,300): count += int(world.stored_material_at(x,y) == 2)
	return count

func fast_sweep() -> void:
	for material: bool in [false,true]:
		var initial := sample(1,material,1,Vector2(80.5,100.5))
		var rects := PackedInt32Array([0,240,512,8,1,109,98,4,6,2])
		if not check(install(initial,rects) and live(initial),"sweep native cells and proxy admitted"): continue
		var before := count_sand()
		check(before == 24,"controlled native Sand witness exists")
		var next := sample(1,material,2,Vector2(144.5,100.5))
		var start := Time.get_ticks_usec()
		var accepted := live(next)
		var elapsed := Time.get_ticks_usec()-start
		if not check(accepted,"64-cell traversal accepted"): continue
		var result: Dictionary = world.workbench_coupling_results()
		var displaced: int = result.rows[0].displaced
		check(displaced > 0 if material else displaced == 0,
			"material path reconciles swept mid-path cells; legacy endpoint behaviour remains")
		check(count_sand() == before,"sweep conserves actual stored Sand count")
		check(world.rigid_body_id_at(144,100) == 1 and world.rigid_body_id_at(110,100) == 0,
			"published occupancy retains only endpoint after reconciliation")
		observations.append({"material_geometry":material,"distance_cells":64,"displaced":displaced,
			"sand_before":before,"sand_after":count_sand(),"coupling_us":elapsed})
		if material:
			check(not live(sample(1,true,3,Vector2(273.5,100.5))) and not world.has_failed(),
				"129-cell live sweep rejected before native mutation")
			check(live(sample(1,true,3,Vector2(272.5,100.5))),"exact 128-cell boundary accepted")
	check(install(sample(1,true,1,Vector2(80.5,100.5))),"initial owner for first-sample boundary")
	check(not live(sample(1,true,2,Vector2(210.5,100.5))) and not world.has_failed(),
		"first live over-budget sweep refuses without poisoning World")
	check(live(sample(1,true,2,Vector2(81.5,100.5))),"first-sample refusal permits bounded retry")

func repeated_publication() -> void:
	var count := clampi(int(OS.get_environment("PIXELFLYERS_COUPLING_STRESS")),0,16384)
	if count == 0: return
	var initial := sample(128,true,1,Vector2(256,140),Vector2(0,0.3),4.0,1000.0)
	if not check(install(initial,PackedInt32Array([0,240,512,8,1,150,80,30,60,2])),
		"maximum proxy stress prepares actual native World"): return
	var durations: Array[int] = []
	var tick_us := 0
	var completed := 0
	var largest_impulse := 0.0
	var started := Time.get_ticks_usec()
	for step: int in count:
		var phase := float(step)*TAU/512.0
		var center := Vector2(256+100*sin(phase),100+40*cos(phase))
		var local := Vector2(0.7*sin(2*phase),0.3*cos(phase))
		var value := sample(128,true,step+2,center,local,4+0.3*sin(phase),1000+10*cos(phase),0.25*sin(phase))
		var began := Time.get_ticks_usec()
		if not check(live(value),"stress sample admission at "+str(step)): break
		durations.append(Time.get_ticks_usec()-began)
		var rows: Array = world.workbench_coupling_results().rows
		if not check(rows.size()==1 and Vector2(rows[0].impulse).is_finite() and is_finite(float(rows[0].torque)),
			"finite maximum-proxy response at "+str(step)): break
		largest_impulse = maxf(largest_impulse,Vector2(rows[0].impulse).length())
		began = Time.get_ticks_usec()
		if not check(world.simulation_tick(),"real semantic World tick at "+str(step)): break
		tick_us += Time.get_ticks_usec()-began
		completed += 1
	var elapsed := Time.get_ticks_usec()-started
	durations.sort()
	check(completed==count and world.get_tick_index()==count,"exact requested native semantic steps completed")
	stress_result = {"requested_steps":count,"completed_native_steps":completed,
		"physical_owners":1,"collider_proxies":128,"wall_seconds":float(elapsed)/1000000.0,
		"native_steps_per_wall_second":float(completed)*1000000.0/maxi(1,elapsed),
		"native_tick_seconds":float(tick_us)/1000000.0,"largest_contact_impulse":largest_impulse,
		"coupling_p50_us":durations[durations.size()/2] if not durations.is_empty() else -1,
		"coupling_p95_us":durations[int(durations.size()*0.95)] if not durations.is_empty() else -1,
		"coupling_max_us":durations.back() if not durations.is_empty() else -1,
		"scope":"controlled native publication stress with actual material ticks; no Rapier flight/render/soak claim"}

func run() -> void:
	if not check(ClassDB.class_exists("CyberDemoBridge"),"actual native extension present"):
		quit(1)
		return
	checked = Contract.validate(Contract.parse(FileAccess.get_file_as_string(
		"res://tests/fixtures/lcb/lcb.dam.water.freemass.reference.v1.json")).definition)
	bridge = ClassDB.instantiate(&"CyberDemoBridge")
	world = ClassDB.instantiate(&"CyberNativeCellWorld")
	admission()
	changing_mass()
	tiny_inertia_admission()
	fast_sweep()
	repeated_publication()
	var evidence := {"checks":checks,"failures":failures,"godot":Engine.get_version_info().string,
		"native_sha256":FileAccess.get_sha256("res://addons/cybersand_native/bin/"+("cybersand_native.windows.x86_64.dll" if OS.get_name()=="Windows" else "libcybersand_native.linux.x86_64.so")),
		"sweeps":observations,"stress":stress_result,"tiny_inertia":tiny_inertia_result,"scope":"controlled actual native coupling; no flight or desktop claims"}
	print("PIXELFLYERS_NATIVE_COUPLING ",JSON.stringify(evidence))
	var path := OS.get_environment("PIXELFLYERS_COUPLING_EVIDENCE")
	if not path.is_empty():
		var file := FileAccess.open(path,FileAccess.WRITE)
		if file != null: file.store_string(JSON.stringify(evidence,"  ")+"\n")
	quit(0 if failures == 0 else 1)
