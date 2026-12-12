extends "res://tests/test_pixelboats_marine_flooding.gd"

# Actual prescribed native owners isolate the exact passive aperture. Adjacent
# Empty cells remain available, so an obstructed opening cannot pass by merely
# finding capacity elsewhere in the transfer stencil.
var aperture_records: Array[Dictionary] = []
var bulk_profile := false
var aperture_native_sha256 := ""

func fixture(pressure: bool) -> bool:
	if not bulk_profile: return super.fixture(pressure)
	# Exact admitted B2 construction from the existing bulk-flooding fixture.
	world=ClassDB.instantiate(&"CyberNativeCellWorld")
	var bridge: Object=ClassDB.instantiate(&"CyberDemoBridge")
	var policy: PackedInt32Array=bridge.default_liquid_policy()
	policy[21]=3
	policy[22]=2
	if not bool(world.diagnostic_reset({"extent":Vector2i(256,128),"workers":1,"wave_flow":false,
		"pressure_bulk_transport":true,"wave_substeps":2,"workbench":true,"telemetry":false,"liquid_policy":policy})): return false
	world.diagnostic_fill_rect(Vector2i(0,127),Vector2i(256,1),58,0)
	world.diagnostic_fill_rect(Vector2i(0,0),Vector2i(1,127),58,0)
	world.diagnostic_fill_rect(Vector2i(255,0),Vector2i(1,127),58,0)
	world.diagnostic_fill_rect(Vector2i(1,48),Vector2i(254,79),3,0)
	center=Vector2(128,55)
	serial=0
	flood=marine_defaults()
	initial_quantity=_quantity()
	# This diagnostic construction does not enable ballistics or signed IN.
	# It retains CYPS2/hash2; prepared ballistic voyages separately use CYPS4.
	_expect(world.get_physical_state_hash_version()==2 and world.get_physical_state_format_version()==2,
		"bulk aperture fixture retains its admitted CYPS2/hash2 native identity")
	_expect(world.get_liquid_solver_policy().get("effective_water_solver","")=="pressure_bulk_b2_maritime_v1","bulk aperture fixture admits actual B2 Water law")
	return _sample(flood)

func aperture_witness(pressure: bool,obstruction: String) -> void:
	_expect(fixture(pressure),"fresh native aperture fixture / "+obstruction)
	if initial_quantity<=0: return
	if obstruction=="solid":
		_expect(bool(world.diagnostic_fill_rect(Vector2i(150,25),Vector2i.ONE,58,0)),"solid covers exact future aperture with adjacent air")
	elif obstruction=="outside":
		_expect(bool(world.diagnostic_fill_rect(Vector2i(0,24),Vector2i(1,3),0,0)),"out-of-bounds aperture has real adjacent receiving capacity")
	flood.tank_fill=0.5
	flood.tank_trim=-1.0
	for tick: int in 120: _step()
	var owned: int=latest.quantity
	_expect(owned==84*int(latest.quantity_per_cell),"aperture witness fills one actual tank from external Water")
	flood.tank_fill=-1.0
	flood.breach_a=1.0
	center.y=22
	match obstruction:
		"mask": flood.breach_a_x=19.0 # Within hull mask; x=148 beside it is free.
		"solid": flood.breach_a_x=22.0
		"outside":
			center.x=22
			flood.breach_a_x=-23.0 # Exact x=-1, neighbouring x=0 remains real air.
	var external: int=_quantity()
	var before: Dictionary=latest.transfer_ledger.duplicate(true)
	for tick: int in 12: _step()
	var blocked: Dictionary=latest.duplicate(true)
	var blocked_external: int=_quantity()
	_expect(int(latest.quantity)==owned,"obstructed exact aperture retains all tank Water / "+obstruction)
	_expect(_quantity()==external,"obstructed aperture does not exchange through adjacent air / "+obstruction)
	_expect(latest.transfer_ledger.breach_ingress==before.breach_ingress and latest.transfer_ledger.breach_discharge==before.breach_discharge,"blocked passive ledger remains unchanged / "+obstruction)
	# A genuine air-exposed opening still permits signed passive discharge.
	center=Vector2(128,22)
	flood.breach_a_x=-22.0
	for tick: int in 60: _step()
	var drained: Dictionary=latest.duplicate(true)
	_expect(int(latest.quantity)<owned and int(latest.transfer_ledger.breach_discharge)>int(before.breach_discharge),"actual Empty aperture still discharges owned Water")
	# Returning that same opening to actual Water retains its positive head.
	center.y=95
	for tick: int in 30: _step()
	_expect(int(latest.quantity)>int(drained.quantity) and int(latest.transfer_ledger.breach_ingress)>int(drained.transfer_ledger.breach_ingress),"actual submerged Water aperture still admits conservative ingress")
	var policy: Dictionary=world.get_liquid_solver_policy()
	var actual_solver: String=str(policy.get("effective_water_solver",""))
	# Ordinary PF predates the optional Wave/B2 override field. Its native
	# admitted Water assignment is authoritative when that override is absent.
	if actual_solver.is_empty():
		for assignment: Dictionary in policy.get("assignments",[]):
			if int(assignment.get("material",-1))==3: actual_solver=str(assignment.get("applied_family",""))
	aperture_records.append({"solver":"pressure_bulk_b2_maritime_v1" if bulk_profile else "pressure_flow_v1" if pressure else "wave_flow_v1","obstruction":obstruction,
		"observed_solver":actual_solver,"quantity_per_cell":latest.quantity_per_cell,
		"owned_before":owned,"blocked_quantity":blocked.quantity,"blocked_ledger":blocked.transfer_ledger,
		"before_ledger":before,"air_ledger":drained.transfer_ledger,"water_ledger":latest.transfer_ledger,
		"external_before":external,"blocked_external":blocked_external,
		"air_quantity":drained.quantity,"water_quantity":latest.quantity,"external":_quantity(),"total":initial_quantity,
		"ticks":world.get_tick_index(),"exact_water":_quantity()+int(latest.quantity)==initial_quantity})

func _initialize() -> void:
	var native_path := "res://addons/cybersand_native/bin/" + ("cybersand_native.windows.x86_64.dll" if OS.get_name()=="Windows" else "libcybersand_native.linux.x86_64.so")
	aperture_native_sha256=FileAccess.get_sha256(native_path)
	if not ClassDB.class_exists(&"CyberNativeCellWorld"):
		_expect(false,"rebuilt native aperture runtime required")
		_finish();return
	for pressure: bool in [false,true]:
		for obstruction: String in ["mask","solid","outside"]: aperture_witness(pressure,obstruction)
	bulk_profile=true
	for obstruction: String in ["mask","solid","outside"]: aperture_witness(true,obstruction)
	print("PIXELBOATS_BREACH_APERTURE_RESULT ",JSON.stringify({"suite":"pixelboats_breach_aperture",
		"checks":checks,"failures":failures,"passed":failures==0,"completed":aperture_records.size()==9,
		"source_revision":OS.get_environment("CYBERSAND_SOURCE_REVISION"),"native_sha256":aperture_native_sha256,"records":aperture_records,
		"scope":"prescribed native Water owners; freely moving Reef recovery is qualified separately"}))
	print("PIXELBOATS_BREACH_APERTURE: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
