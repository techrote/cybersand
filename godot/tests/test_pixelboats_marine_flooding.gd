extends "res://tests/test_pixelboats_flooding.gd"

# Prescribed native owners isolate conservative machinery laws. Freely
# moving damage and depth control have separate actual Rapier witnesses.
var records: Array[Dictionary]=[]

func _step() -> void:
	super._step()
	var ledger: Dictionary=latest.get("transfer_ledger",{})
	if ledger.is_empty():
		_expect(false,"native machinery exposes its conservative mechanism ledger")
		return
	var incoming: int=int(ledger.legacy_ingress)+int(ledger.valve_ingress)+int(ledger.ballast_ingress)+int(ledger.breach_ingress)
	var outgoing: int=int(ledger.legacy_discharge)+int(ledger.ballast_discharge)+int(ledger.bilge_discharge)+int(ledger.emergency_discharge)+int(ledger.breach_discharge)
	_expect(incoming==int(latest.cumulative_ingress),"every ingress mechanism sums to authoritative custody")
	_expect(outgoing==int(latest.cumulative_discharge),"every discharge mechanism sums to authoritative custody")

func marine_defaults() -> Dictionary:
	return {"version":2,"valve_mask":0,"bilge":false,"ingress_per_second":32.0,"bilge_per_second":64.0,
		"breach_a":0.0,"breach_b":0.0,"breach_a_x":-22.0,"breach_a_y":3.0,"breach_b_x":22.0,"breach_b_y":3.0,
		"tank_fill":-1.0,"tank_trim":0.0,"tank_rate":64.0,"emergency_blow":false,"damage_enabled":false,
		"depth_hold":false,"depth_target":0.0}

func fixture(pressure: bool) -> bool:
	world=ClassDB.instantiate(&"CyberNativeCellWorld")
	var options: Dictionary={"extent":Vector2i(256,128),"workers":1,"wave_flow":not pressure,"wave_substeps":2,"workbench":true,"telemetry":false}
	if pressure:
		var bridge: Object=ClassDB.instantiate(&"CyberDemoBridge")
		var policy: PackedInt32Array=bridge.default_liquid_policy()
		policy[21]=3
		options.liquid_policy=policy
	if not bool(world.diagnostic_reset(options)): return false
	world.diagnostic_fill_rect(Vector2i(0,127),Vector2i(256,1),58,0)
	world.diagnostic_fill_rect(Vector2i(0,0),Vector2i(1,127),58,0)
	world.diagnostic_fill_rect(Vector2i(255,0),Vector2i(1,127),58,0)
	world.diagnostic_fill_rect(Vector2i(1,48),Vector2i(254,79),3,0)
	center=Vector2(128,55)
	serial=0
	flood=marine_defaults()
	initial_quantity=_quantity()
	return _sample(flood)

func law_witness(pressure: bool) -> void:
	_expect(fixture(pressure),"v2 marine fixture prepares selected Water law")
	if initial_quantity<=0: return
	var empty: Dictionary=world.get_pixelboat_flooding_state()
	var malformed: Dictionary=empty.duplicate(true)
	malformed.owners[0].transfer_ledger.ballast_ingress=1
	_expect(not bool(world.restore_pixelboat_flooding_state(malformed).accepted),"contradictory per-mechanism custody refuses before adoption")
	_expect(world.get_pixelboat_flooding_state()==empty,"refused mechanism ledger leaves both owners unchanged")
	malformed=empty.duplicate(true)
	malformed.owners[0].tank_credit=INF
	_expect(not bool(world.restore_pixelboat_flooding_state(malformed).accepted),"nonfinite retained pump credit refuses")
	var legacy: Dictionary=empty.duplicate(true)
	legacy.owners[0].erase("transfer_ledger")
	legacy.owners[0].erase("tank_credit")
	# Public unpaired restore now admits only the exact live dry value. Legacy
	# migration belongs to the paired native checkpoint and is exercised in
	# test_mechanical_boat_boundaries with actual withdrawn Water.
	_expect(not bool(world.restore_pixelboat_flooding_state(legacy).accepted)
		and world.get_pixelboat_flooding_state()==empty,
		"unpaired legacy value refuses without rewriting live mechanism history")
	_expect(bool(world.restore_pixelboat_flooding_state(empty).accepted)
		and world.get_pixelboat_flooding_state()==empty,
		"exact current dry initialization remains admitted without mutation")
	_step()
	_expect(int(latest.quantity)==0,"closed v2 tanks start dry")
	flood.tank_fill=0.5
	for tick: int in 240: _step()
	var quantum: int=latest.quantity_per_cell
	_expect(int(latest.quantity)==84*quantum,"target fill reaches exact owned Water quantity")
	_expect(int(latest.compartment_quantities[0])==42*quantum and int(latest.compartment_quantities[1])==42*quantum,"level target divides between independent tanks")
	var filled: Dictionary=latest.duplicate(true)
	var external_before: int=_quantity()
	# Both PF outlets are now deep in full Water. Trim must use the installed
	# internal circuit, whose custody does not require exterior receiving room.
	center.y=95
	flood.tank_trim=1.0
	for tick: int in 300: _step()
	_expect(int(latest.quantity)==84*quantum,"trim retains exact target total")
	_expect(int(latest.compartment_quantities[0])==0 and int(latest.compartment_quantities[1])==84*quantum,"controlled plumbing physically transfers loading forward")
	_expect(float(latest.center_of_mass_local.x)>6.0,"actual owned cells determine forward center of mass")
	_expect(_quantity()==external_before and latest.cumulative_ingress==filled.cumulative_ingress \
		and latest.cumulative_discharge==filled.cumulative_discharge,"submerged trim moves no external Water")
	_expect(int(latest.transfer_ledger.trim_transfer)==42*quantum,"internal pump ledger records the actual tank-to-tank quantity")
	center.y=55
	flood.emergency_blow=true
	for tick: int in 240: _step()
	_expect(int(latest.quantity)==0 and _quantity()==initial_quantity,"emergency pump returns every unit to the real exterior")
	flood.emergency_blow=false
	flood.tank_fill=-1.0
	flood.breach_a=0.8
	for tick: int in 300: _step()
	_expect(int(latest.compartment_quantities[0])>5*quantum and int(latest.compartment_quantities[1])==0,"submerged breach floods only its isolated tank")
	var breached: Dictionary=latest.duplicate(true)
	flood.breach_a=0.0
	flood.bilge=true
	for tick: int in 240: _step()
	_expect(int(latest.quantity)==0,"sealed damaged tank recovers through actual bilge")
	center.y=22
	flood.bilge=false
	flood.breach_a=1.0
	for tick: int in 60: _step()
	_expect(int(latest.quantity)==0 and _quantity()==initial_quantity,"air-exposed breach cannot invent Water")
	var bad: Dictionary=flood.duplicate(true)
	bad.breach_a=INF
	_expect(not _sample(bad),"nonfinite damage cannot mutate machinery")
	bad=flood.duplicate(true)
	bad.tank_fill=-0.5
	_expect(not _sample(bad),"invalid ballast target cannot mutate machinery")
	records.append({"solver":"pressure_flow_v1" if pressure else "wave_flow_v1","filled":filled,"breached":breached,
		"final_quantity":latest.quantity,"external":_quantity(),"ticks":world.get_tick_index()})

func _initialize() -> void:
	if not ClassDB.class_exists(&"CyberNativeCellWorld"):
		_expect(false,"rebuilt marine native runtime required")
		_finish();return
	law_witness(false)
	law_witness(true)
	print("PIXELBOATS_MARINE_FLOODING_METRICS ",var_to_str(records))
	print("PIXELBOATS_MARINE_FLOODING: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
