extends RefCounted

# Sole-owner whole-cell material inventory. The caller must own the native
# World exclusively between ticks. Native write + readback transfers ownership;
# failed/blocked writes never consume cargo. Water collection refuses partial
# and overfilled cells. Emitted cells begin at rest: internal fluid momentum,
# pressure and temperature continuation are deliberately outside this contract.
const VERSION := 1
const MAX_CAPACITY := 32768
const MAX_TRANSFER := 32
const MAX_COUNTER := 1000000000
const WATER := 3
const MATERIALS := [2,3,13,14,19,23,27,29]
const MATERIAL_NAMES := {2:"Sand",3:"Water",13:"Stone",14:"Dust",19:"Seed",23:"Salt",27:"Coal",29:"Rust"}
var configured := false
var material := WATER
var capacity := 0
var stock := 0
var mass_per_cell := 0.02
var local_offset := Vector2.ZERO
var supplied := 0
var collected := 0
var released := 0
var revision := 0
var _water_unit := 0
var _world_id := 0
var _policy_generation := -1
var last_receipt := {}

static func _integer(value: Variant, low: int, high: int) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and floorf(float(value)) == float(value) \
		and float(value) >= low and float(value) <= high

static func _point(value: Variant) -> Vector2:
	if value is Vector2: return value
	if value is Array and value.size() == 2 and (value[0] is int or value[0] is float) \
			and (value[1] is int or value[1] is float):
		return Vector2(float(value[0]),float(value[1]))
	return Vector2(INF,INF)

func configure(value: Dictionary) -> String:
	var allowed := ["version","material","capacity","stock","mass_per_cell","local_offset"]
	for key: Variant in value:
		if not key in allowed: return "Unknown compartment property: %s" % str(key)
	if not _integer(value.get("version",VERSION),VERSION,VERSION): return "Unsupported payload version."
	if not _integer(value.get("material",WATER),0,255) or not int(value.get("material",WATER)) in MATERIALS:
		return "Unsupported transported material."
	if not _integer(value.get("capacity",0),0,MAX_CAPACITY): return "Payload capacity outside admission."
	if not _integer(value.get("stock",0),0,int(value.get("capacity",0))): return "Payload stock exceeds capacity."
	var unit_mass: Variant = value.get("mass_per_cell",0.02)
	if not (unit_mass is int or unit_mass is float) or not is_finite(float(unit_mass)) \
			or float(unit_mass) <= 0.0 or float(unit_mass) > 100.0: return "Invalid material mass per cell."
	var offset := _point(value.get("local_offset",Vector2.ZERO))
	if not offset.is_finite() or offset.length() > 128.0: return "Compartment centre outside the aircraft."
	material = int(value.get("material",WATER))
	capacity = int(value.get("capacity",0))
	stock = int(value.get("stock",0))
	mass_per_cell = float(unit_mass)
	local_offset = offset
	supplied = stock
	collected = 0
	released = 0
	revision += 1
	rebind_world()
	last_receipt = {}
	configured = true
	return ""

# Explicit authoring/depot source, never reported as collection from the World.
func provision(count: int) -> Dictionary:
	if not configured or count < 0 or count > MAX_CAPACITY or supplied + count > MAX_COUNTER:
		return _receipt("provision",0,count,"invalid_request")
	var accepted := mini(count,capacity-stock)
	stock += accepted
	supplied += accepted
	if accepted > 0: revision += 1
	return _receipt("provision",accepted,count,"capacity" if accepted<count else "")

func _bind(world: Object, extent: Vector2i) -> String:
	if not configured: return "unconfigured"
	if world == null or not is_instance_valid(world) or not world.has_method(&"has_failed") or world.has_failed():
		return "native_world_unavailable"
	for method: StringName in [&"material_at",&"rigid_body_id_at",&"emit_disc"]:
		if not world.has_method(method): return "native_world_api"
	if extent.x < 1 or extent.y < 1 or extent.x > 8192 or extent.y > 2048: return "extent"
	if _world_id != 0 and _world_id != world.get_instance_id(): return "world_replaced"
	if material == WATER:
		if not world.has_method(&"get_water_experiment_policy") or not world.has_method(&"inspect_pressure_cell"):
			return "water_quantity_unavailable"
		var current_unit := int(world.get_water_experiment_policy().get("maximum",0))
		var generation := int(world.get_liquid_policy_session_generation()) if world.has_method(&"get_liquid_policy_session_generation") else 0
		if current_unit <= 0: return "water_quantity_unavailable"
		if _water_unit != 0 and (_water_unit != current_unit or _policy_generation != generation): return "water_policy_changed"
		_water_unit = current_unit
		_policy_generation = generation
	_world_id = world.get_instance_id()
	return ""

# A deliberate new-World reconstruction may rebind without refilling inventory.
func rebind_world() -> void:
	_world_id = 0
	_water_unit = 0
	_policy_generation = -1

func _inside(cell: Vector2i, extent: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < extent.x and cell.y < extent.y

func _quantity(world: Object, cell: Vector2i) -> int:
	if material != WATER: return 1
	# This is a local copied inspection. water_experiment_observation hashes the
	# entire World and must not be used for each transferred cell.
	var observed: Dictionary = world.inspect_pressure_cell(cell)
	if int(observed.get("material",-1)) != WATER: return 0
	return int(observed.get("state_a",0)) + int(observed.get("overfill",0))

func release_cells(world: Object, extent: Vector2i, destinations: Array) -> Dictionary:
	var problem := _bind(world,extent)
	if not problem.is_empty(): return _receipt("release",0,destinations.size(),problem)
	if destinations.size() > MAX_TRANSFER: return _receipt("release",0,destinations.size(),"transfer_budget")
	for value: Variant in destinations:
		if not value is Vector2i: return _receipt("release",0,destinations.size(),"cell_type")
	var accepted := 0
	var refused := ""
	for cell: Vector2i in destinations:
		if stock == 0:
			refused = "empty"
			break
		if released >= MAX_COUNTER:
			refused = "counter_capacity"
			break
		if not _inside(cell,extent):
			refused = "bounds"
			continue
		if int(world.rigid_body_id_at(cell.x,cell.y)) != 0 or int(world.material_at(cell.x,cell.y)) != 0:
			refused = "occupied"
			continue
		world.emit_disc(cell.x,cell.y,0,material)
		if world.has_failed(): return _receipt("release",accepted,destinations.size(),"native_failure")
		if int(world.material_at(cell.x,cell.y)) != material:
			refused = "write_refused"
			continue
		if material == WATER and _quantity(world,cell) != _water_unit:
			return _receipt("release",accepted,destinations.size(),"water_quantity_mismatch")
		stock -= 1
		released += 1
		accepted += 1
	if accepted > 0: revision += 1
	return _receipt("release",accepted,destinations.size(),refused)

func dispense(world: Object, extent: Vector2i, outlet: Vector2, count: int = 4) -> Dictionary:
	if not outlet.is_finite() or count < 1 or count > MAX_TRANSFER:
		return _receipt("release",0,count,"invalid_outlet")
	# A compact outlet aperture; blocked destinations stay blocked. No search
	# through terrain for a distant empty cell, and no fabricated projectile.
	var centre := Vector2i(outlet.floor())
	var points: Array = []
	for i: int in count:
		var column := i%8
		var horizontal := int((column+1)/2) * (-1 if column%2==1 else 1)
		points.append(centre+Vector2i(horizontal,int(i/8)))
	return release_cells(world,extent,points)

func collect_cells(world: Object, extent: Vector2i, sources: Array) -> Dictionary:
	var problem := _bind(world,extent)
	if not problem.is_empty(): return _receipt("collect",0,sources.size(),problem)
	if sources.size() > MAX_TRANSFER: return _receipt("collect",0,sources.size(),"transfer_budget")
	for value: Variant in sources:
		if not value is Vector2i: return _receipt("collect",0,sources.size(),"cell_type")
	var accepted := 0
	var refused := ""
	for cell: Vector2i in sources:
		if stock >= capacity:
			refused = "capacity"
			break
		if collected >= MAX_COUNTER:
			refused = "counter_capacity"
			break
		if not _inside(cell,extent):
			refused = "bounds"
			continue
		if int(world.rigid_body_id_at(cell.x,cell.y)) != 0:
			refused = "masked"
			continue
		if int(world.material_at(cell.x,cell.y)) != material:
			refused = "material"
			continue
		if material == WATER and _quantity(world,cell) != _water_unit:
			refused = "partial_or_overfilled_water"
			continue
		world.emit_disc(cell.x,cell.y,0,0)
		if world.has_failed(): return _receipt("collect",accepted,sources.size(),"native_failure")
		if int(world.material_at(cell.x,cell.y)) != 0:
			refused = "write_refused"
			continue
		stock += 1
		collected += 1
		accepted += 1
	if accepted > 0: revision += 1
	return _receipt("collect",accepted,sources.size(),refused)

func mass_properties() -> Dictionary:
	var mass := float(stock)*mass_per_cell
	return {"mass":mass,"center_of_mass":local_offset,"inertia":mass/6.0,
		"mass_at_body_origin":mass*local_offset.length_squared()+mass/6.0,
		"model":"whole-cell inventory concentrated at compartment centre"}

func _receipt(operation: String, accepted: int, requested: int, refusal: String) -> Dictionary:
	last_receipt = {"operation":operation,"accepted":accepted,"requested":requested,
		"remaining":stock,"material":material,"refusal":refusal,"revision":revision,
		"ledger_closed":stock == supplied+collected-released,
		"native_water_quantity":accepted*_water_unit if material==WATER else 0,
		"halt_required":refusal in ["native_failure","water_quantity_mismatch"]}
	return last_receipt.duplicate(true)

func telemetry() -> Dictionary:
	return {"configured":configured,"material":material,"capacity":capacity,"stock":stock,
		"mass":float(stock)*mass_per_cell,"supplied":supplied,"collected":collected,"released":released,
		"ledger_closed":stock==supplied+collected-released,"revision":revision,
		"water_unit":_water_unit,"last":last_receipt.duplicate(true)}

func snapshot() -> Dictionary:
	return {"version":VERSION,"material":material,"capacity":capacity,"stock":stock,
		"mass_per_cell":mass_per_cell,"local_offset":[local_offset.x,local_offset.y],
		"supplied":supplied,"collected":collected,"released":released,"revision":revision}

func restore(value: Dictionary) -> String:
	var required := ["version","material","capacity","stock","mass_per_cell","local_offset","supplied","collected","released","revision"]
	if value.size()!=required.size() or not value.has_all(required): return "Incomplete payload state."
	for key: String in ["supplied","collected","released","revision"]:
		if not _integer(value[key],0,MAX_COUNTER): return "Invalid payload ledger."
	if not _integer(value.stock,0,MAX_CAPACITY) or int(value.stock)!=int(value.supplied)+int(value.collected)-int(value.released):
		return "Payload material ledger does not close."
	var config := {}
	for key: String in ["version","material","capacity","stock","mass_per_cell","local_offset"]: config[key] = value[key]
	var candidate = get_script().new()
	var error: String = candidate.configure(config)
	if not error.is_empty(): return error
	error = configure(config)
	if not error.is_empty(): return error
	supplied = int(value.supplied)
	collected = int(value.collected)
	released = int(value.released)
	revision = int(value.revision)
	return ""
