extends RefCounted

# The cellular owner holds the only live quantities. Water uses the native
# session's integer quantity, including overfill. Other entries are cell slots.
const MATERIALS := {
	2:"Sand", 3:"Water", 7:"Wood", 8:"Lava", 9:"Ice", 11:"Plant", 12:"Acid",
	13:"Stone", 14:"Dust", 16:"Oil", 19:"Seed", 20:"Paste", 21:"Slush", 22:"Steam",
	23:"Salt", 24:"Brine", 26:"Gunpowder", 27:"Coal", 28:"Metal", 29:"Rust",
	30:"Cement", 31:"Concrete", 32:"Toxic Sludge", 33:"Mercury", 35:"Glass",
	36:"Molten Glass", 37:"Foam", 55:"Stained Glass", 57:"Industrial Brick",
	62:"Steel Plate", 71:"Chemical Glass", 72:"Dark Glass", 146:"Synaptech",
	214:"Rich Loam", 215:"Spent Loam", 216:"Thirst Moss", 224:"Moist Cell",
	231:"Signal Lamp", 233:"Swell Clay", 236:"Trellis Bud", 238:"Lime Mortar",
}
# A freshly emitted slot would replenish used nutrient stores or turn a stem
# fragment into a new root. Only unspent native states are recoverable here.
const FRESH_A := {214:240,216:28,236:0}
const ABSORBENT := [2,14,26] # Sand, Dust and Gunpowder own native wetness.
const WATER := 3
const COAL := 27
const METAL := 28
const FLAGS := ["charge","materials","devices"]
const MODES := ["creative","legacy","finite"]

var water_unit := 0
var _owners := {}
var _cargo := {}


static func defaults() -> Dictionary:
	return {"charge":true,"materials":true,"devices":true,"capacity":100,"initial":100,
		"recharge":0.0,"hold":256,"start":{}}


# An unlimited service life cannot create an endless source of Water.
# A mounted Firewarden has a sealed pulse supply, separate from its timer.
static func batch_limited(stock: Dictionary, id: StringName) -> bool:
	return stock.get("devices",true) or (id == &"firewarden" and stock.get("materials",false))


static func fields() -> Array[Dictionary]:
	return [
		{"key":"capacity","label":"Battery","min":1,"max":100,"step":1,"tip":"Maximum shared charge. Heads use the same battery.","choices":{}},
		{"key":"initial","label":"Start charge","min":0,"max":100,"step":1,"tip":"Initial charge, at most the battery capacity.","choices":{}},
		{"key":"recharge","label":"Charge / s","min":0,"max":30,"step":0.1,"tip":"Passive recharge per simulated second. Zero requires Coal.","choices":{}},
		{"key":"hold","label":"Cells / bin","min":1,"max":8192,"step":1,"tip":"Per material. Water includes partial cells and pressure overfill.","choices":{}},
	]


static func number(value: Variant, low: float, high: float, integer: bool = true) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value) >= low \
		and float(value) <= high and (not integer or floorf(value) == value)


static func problem(value: Variant) -> String:
	if not value is Dictionary or value.size() != defaults().size() or not value.has_all(defaults().keys()):
		return "Stock needs battery, material and processor settings."
	for key: String in FLAGS:
		if not value[key] is bool: return "Invalid resource switch: " + key
	for field: Dictionary in fields():
		if not number(value[field.key],field.min,field.max,field.step == 1): return "Check " + field.label
	if value.initial > value.capacity: return "Initial charge exceeds battery capacity."
	if not value.start is Dictionary or value.start.size() > MATERIALS.size(): return "Invalid starting bins."
	for key: Variant in value.start:
		if not key is String or key.length() > 3 or not key.is_valid_int() \
				or str(int(key)) != key or not MATERIALS.has(int(key)):
			return "Unsupported material bin."
		if not number(value.start[key],0,value.hold): return "Starting bin exceeds capacity."
	return ""


static func canonical(value: Dictionary) -> Dictionary:
	var result := value.duplicate(true)
	for field: Dictionary in fields():
		if field.step == 1: result[field.key] = int(value[field.key])
		else: result[field.key] = float(value[field.key])
	for key: String in result.start: result.start[key] = int(result.start[key])
	return result


# One admission per owner. A later action or copied pose cannot restock it.
func install(owner: int, tools: Dictionary, world: Object) -> bool:
	if _owners.has(owner) or not world.has_method(&"get_water_experiment_policy"): return false
	var unit := int(world.get_water_experiment_policy().get("maximum",0))
	if unit < 1 or (water_unit != 0 and water_unit != unit): return false
	water_unit = unit
	var row: Dictionary = canonical(tools.stock)
	row["mode"] = tools.mode
	row["amounts"] = {}
	row["in_flight"] = {}
	row["water_unit"] = water_unit
	if tools.mode == "finite":
		for key: String in row.start:
			row.amounts[int(key)] = int(row.start[key]) * units(int(key))
	else:
		row.charge = tools.mode == "legacy"
		row.materials = false
		row.devices = tools.mode == "legacy"
		row.capacity = 100
		row.initial = 100
		row.recharge = 6.0
	row.erase("start")
	_owners[owner] = row
	return true


func units(material: int) -> int:
	return water_unit if material == WATER else 1


func limited(owner: int, flag: String) -> bool:
	return _owners.get(owner,{}).get(flag, flag != "materials")


func creative(owner: int) -> bool:
	return not limited(owner, "materials")


func get_amount(owner: int, material: int) -> int:
	return _owners.get(owner,{}).get("amounts",{}).get(material,0)


func room(owner: int, material: int) -> int:
	if not MATERIALS.has(material) or not _owners.has(owner): return 0
	return int(_owners[owner].hold) * units(material) - get_amount(owner,material) - int(_owners[owner].in_flight.get(material,0))


func deposit(owner: int, material: int, count: int) -> bool:
	if count <= 0 or count > room(owner,material): return false
	_owners[owner].amounts[material] = get_amount(owner,material) + count
	return true


func withdraw(owner: int, material: int, count: int) -> bool:
	if count <= 0 or count > get_amount(owner,material): return false
	_owners[owner].amounts[material] = get_amount(owner,material) - count
	return true


# Reserve cargo on launch. Until impact a pod owns these units and the pack
# keeps space for any unused remainder. Only successful material writes spend it.
func pack(owner: int, material: int, id: int, radius: int) -> void:
	var places := 0
	for dy: int in range(-radius,radius+1):
		for dx: int in range(-radius,radius+1):
			if Vector2(dx,dy).length() <= float(radius) + 0.25: places += 1
	var unit := units(material)
	var slots := mini(places, floori(float(get_amount(owner,material)) / unit))
	var amount := slots * unit
	if not withdraw(owner,material,amount): return
	var transit: Dictionary = _owners[owner].in_flight
	transit[material] = int(transit.get(material,0)) + amount
	_cargo[id] = {"material":material,"owner":owner,"amount":amount}


func unpack(id: int) -> int:
	if not _cargo.has(id): return 0
	var packet: Dictionary = _cargo[id]
	_cargo.erase(id)
	var transit: Dictionary = _owners[packet.owner].in_flight
	transit[packet.material] -= packet.amount
	if transit[packet.material] == 0: transit.erase(packet.material)
	deposit(packet.owner,packet.material,packet.amount)
	return floori(float(packet.amount) / units(packet.material))


func release_missing(projectiles: Array) -> void:
	if _cargo.is_empty(): return
	# Expiry, foreign-body contact and departure from the World leave no payload.
	var missing := _cargo.duplicate()
	for projectile: Dictionary in projectiles: missing.erase(projectile.entity_id)
	for id: int in missing: unpack(id)


func snapshot(owner: int) -> Dictionary:
	return _owners.get(owner,{}).duplicate(true)
