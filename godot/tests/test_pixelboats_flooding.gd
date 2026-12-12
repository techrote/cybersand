extends SceneTree

# Actual native owner transfers in a closed pool with a prescribed fixed hull.
# This witnesses integer Water ownership, not free Rapier vessel motion.
var world: Object
var checks := 0
var failures := 0
var serial := 0
var initial_quantity := 0
var center := Vector2(128,85)
var flood := {"version":1,"valve_mask":0,"bilge":false,"ingress_per_second":32.0,"bilge_per_second":64.0}
var latest: Dictionary = {}

func _expect(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		if failures < 24: push_error(message)

func _quantity() -> int:
	return int(world.call("get_wave_flow_status").get("water_quantity","-1"))

func _sample(settings: Dictionary) -> bool:
	serial += 1
	var states := PackedFloat64Array([1,center.x,center.y,0,40,12,0,0,0,3.5,serial,480,center.x,center.y,0.4,1.0/60.0,1])
	var geometry := PackedFloat64Array([0,0,40,12])
	var owner := {"id":1,"instance_id":101,"generation":1,"first_proxy":1,"count":1,"budget":20.0,"gravity":156.0,"external_drive":false,
		"dynamic_mass":true,"hydromechanical_com_offset":Vector2.ZERO,
		"hydromechanics":{"density":0.02,"drag":1.0,"slam":1.0},"hydromechanical_probe":Vector2(-23,3),"pixelboat_flood":settings}
	return bool(world.call("prepare_workbench_coupling",states,geometry,[owner],1,1,false))

func _step() -> void:
	_expect(_sample(flood),"native sample accepted")
	_expect(bool(world.call("simulation_tick")),"native semantic tick")
	var result: Dictionary = world.call("workbench_coupling_results")
	_expect(bool(result.get("valid",false)),"native response valid")
	if result.get("rows",[]).is_empty():
		_expect(false,"native hull receipt missing")
		return
	latest = result.rows[0].get("flooding",{})
	_expect(not latest.is_empty(),"compartment receipt exists")
	if latest.is_empty(): return
	_expect(_quantity()+int(latest.quantity)==initial_quantity,"external plus internal integer quantity conserved")
	_expect(is_finite(float(latest.mass)) and is_finite(float(latest.inertia)) and float(latest.inertia)>=0,"finite mass properties")
	_expect(is_equal_approx(float(latest.mass),float(latest.quantity)*0.02/float(latest.quantity_per_cell)),"absolute mass equals owned Water")

func _initialize() -> void:
	if not ClassDB.class_exists(&"CyberNativeCellWorld"):
		_expect(false,"rebuilt native extension required")
		_finish()
		return
	world = ClassDB.instantiate(&"CyberNativeCellWorld")
	if not world.has_method("get_pixelboat_flooding_state"):
		_expect(false,"native compartment binding required")
		_finish()
		return
	var accepted: bool = world.call("diagnostic_reset",{"extent":Vector2i(256,128),"workers":1,"wave_flow":true,"wave_substeps":2,"workbench":true,"telemetry":false})
	_expect(accepted,"closed native fixture")
	if not accepted:
		_finish()
		return
	_expect(bool(world.call("diagnostic_fill_rect",Vector2i(0,127),Vector2i(256,1),58,0)),"closed floor")
	_expect(bool(world.call("diagnostic_fill_rect",Vector2i(0,0),Vector2i(1,127),58,0)),"left wall")
	_expect(bool(world.call("diagnostic_fill_rect",Vector2i(255,0),Vector2i(1,127),58,0)),"right wall")
	_expect(bool(world.call("diagnostic_fill_rect",Vector2i(1,48),Vector2i(254,79),3,0)),"real external Water")
	initial_quantity = _quantity()
	_expect(_sample(flood),"fresh native compartment roster")
	var empty: Dictionary = world.call("get_pixelboat_flooding_state")
	for field: String in ["mass","inertia","center_of_mass_local","water_density","quantity"]:
		var malformed := empty.duplicate(true)
		if field=="center_of_mass_local": malformed.owners[0][field]=Vector2(0.25,0)
		elif field=="quantity": malformed.owners[0][field]=1
		else: malformed.owners[0][field]=0.25
		var refused: Dictionary = world.call("restore_pixelboat_flooding_state",malformed)
		_expect(not bool(refused.get("accepted",true)),"restore rejects loading inconsistent with actual cells: "+field)
		_expect(_quantity()==initial_quantity and int(world.call("get_pixelboat_flooding_state").quantity)==0,"malformed restore preserves both owners: "+field)
	var incorrect_total := empty.duplicate(true)
	incorrect_total.quantity=1
	_expect(not bool(world.call("restore_pixelboat_flooding_state",incorrect_total).get("accepted",true)),"restore rejects contradictory total quantity")
	_expect(bool(world.call("restore_pixelboat_flooding_state",empty).get("accepted",false)),"coherent fresh dry owner restore admitted")
	_step()
	_expect(int(latest.get("quantity",-1))==0,"closed dry hull")
	var before: Dictionary = world.call("get_pixelboat_flooding_state")
	for i: int in range(6):
		_expect(world.call("get_pixelboat_flooding_state")==before,"observation cannot transfer Water")
	flood.valve_mask = 1
	var partial: Dictionary = {}
	for i: int in range(420):
		_step()
		if i == 90: partial = latest.duplicate(true)
	var quantum := int(latest.get("quantity_per_cell",255))
	_expect(int(latest.quantity)==84*quantum,"one compartment full")
	_expect(int(latest.compartment_quantities[1])==0,"closed bow remains dry")
	_expect(float(latest.center_of_mass_local.x)<-6.0,"asymmetric Water shifts mass aft")
	flood.valve_mask = 3
	for i: int in range(420): _step()
	_expect(int(latest.quantity)==168*quantum,"both finite compartments full")
	_expect(absf(float(latest.center_of_mass_local.x))<0.01,"symmetric full mass")
	var full: Dictionary = latest.duplicate(true)
	for i: int in range(30): _step()
	_expect(int(latest.quantity)==168*quantum,"full compartments cannot duplicate Water")
	flood.valve_mask = 0
	flood.bilge = true
	for i: int in range(240): _step()
	_expect(int(latest.quantity)==0,"bilge fully recovers local inventory")
	_expect(_quantity()==initial_quantity,"bilge returns exact Water to world")
	_expect(int(latest.cumulative_ingress)==int(latest.cumulative_discharge),"transfer ledger closes")
	# Exercise a fresh asymmetric inventory, isolate both external ports and
	# run the actual native internal manifold, then isolate it again and bilge.
	flood.bilge=false
	flood.valve_mask=1
	for i: int in 120: _step()
	var asymmetric: Dictionary=latest.duplicate(true)
	_expect(int(asymmetric.quantity)>0 and int(asymmetric.compartment_quantities[1])==0,"manifold trial starts with actual aft Water")
	var external_before: int=_quantity()
	flood.valve_mask=4
	for i: int in 240: _step()
	var equalized: Dictionary=latest.duplicate(true)
	_expect(int(equalized.quantity)==int(asymmetric.quantity) and _quantity()==external_before,"isolated internal manifold conserves both owners")
	_expect(int(equalized.cumulative_ingress)==int(asymmetric.cumulative_ingress) and int(equalized.cumulative_discharge)==int(asymmetric.cumulative_discharge),"manifold does not manufacture external transfer receipts")
	_expect(int(equalized.compartment_quantities[1])>0 and absi(int(equalized.compartment_quantities[0])-int(equalized.compartment_quantities[1]))<=1,"metered manifold balances actual local inventory")
	_expect(is_equal_approx(float(equalized.mass),float(asymmetric.mass)) and float(equalized.center_of_mass_local.x)>float(asymmetric.center_of_mass_local.x)+1.0,"internal transfer shifts COM without changing mass")
	flood.valve_mask=0
	for i: int in 60: _step()
	_expect(latest.compartment_quantities==equalized.compartment_quantities,"closed internal manifold isolates retained quantities")
	flood.bilge=true
	for i: int in 240: _step()
	_expect(int(latest.quantity)==0 and _quantity()==initial_quantity,"manifold inventory recovered through existing conservative bilge")
	center.y = 22
	flood.bilge = false
	flood.valve_mask = 3
	for i: int in range(30): _step()
	_expect(int(latest.quantity)==0,"air intake cannot fabricate Water")
	var invalid := flood.duplicate()
	invalid.ingress_per_second = INF
	_expect(not _sample(invalid),"non-finite rate refused")
	invalid=flood.duplicate()
	invalid.valve_mask=8
	_expect(not _sample(invalid),"unknown valve bit refused")
	var after: Dictionary = world.call("get_pixelboat_flooding_state")
	_expect(int(after.quantity)==0,"refused command cannot alter inventory")
	var restore: Dictionary = world.call("restore_pixelboat_flooding_state",before)
	_expect(not bool(restore.get("accepted",true)),"live compartment overwrite refused")
	print(JSON.stringify({"partial_quantity":partial.get("quantity"),"partial_mass":partial.get("mass"),"full_quantity":full.get("quantity"),"full_mass":full.get("mass"),"recovered_quantity":latest.get("quantity"),"external_quantity":_quantity(),"fixture":"prescribed native hull; not Rapier motion"}))
	_finish()

func _finish() -> void:
	print(JSON.stringify({"suite":"pixelboats_flooding","checks":checks,"failures":failures,"semantic_ticks":int(world.call("get_tick_index")) if world != null else 0}))
	quit(1 if failures else 0)
