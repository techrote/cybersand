extends RefCounted

# Ordinary material construction and real actor rosters. Buildings use the
# material atlas; no text, decorative ocean or scripted outcome enters World.
const Setup = preload("res://scripts/workbench_setup.gd")
const Maritime = preload("res://scripts/pixelboat_maritime_profile.gd")
const ROUTES := ["archipelago","coastal_trench","reef_passage","cargo_route"]
const INDUSTRIAL_BRICK := 57
const STEEL_PLATE := 62
const RUSTED_STEEL := 65
const STEEL_GRATING := 66
const STEEL_PIPE := 68
const LIMESTONE := 38
const MOSSY_STONE := 42

static func _box(data: Dictionary, size: Vector2i, x: int, y: int, width: int, height: int, material: int) -> void:
	var area := Rect2i(x,y,width,height).intersection(Rect2i(Vector2i.ZERO,size))
	if area.size.x > 0 and area.size.y > 0:
		data.edits.append([area.position.x,area.position.y,area.size.x,area.size.y,material])

static func _quay(data: Dictionary, size: Vector2i, x: int, sea: int, mirrored: bool = false) -> void:
	# Facilities stay outside the continuous sailing band. The submerged sill
	# is a real grounding obstacle, below the inherited surface transit route.
	var direction := -1 if mirrored else 1
	var base := x-88 if mirrored else x
	_box(data,size,base,sea-62,88,6,STEEL_GRATING)
	_box(data,size,base+8,sea-110,60,48,INDUSTRIAL_BRICK)
	_box(data,size,base+16,sea-102,18,18,Setup.GLASS_BLOCK)
	_box(data,size,base+42,sea-102,18,18,Setup.GLASS_BLOCK)
	_box(data,size,base+4,sea-116,68,6,STEEL_PLATE)
	_box(data,size,base+70,sea-134,8,72,STEEL_PIPE)
	_box(data,size,base+78,sea-138,18,6,RUSTED_STEEL)
	for offset: int in [8,40,72]: _box(data,size,base+offset,sea-56,4,36,STEEL_PLATE)
	var sill := x+direction*48
	_box(data,size,sill-12,sea+30,24,30,LIMESTONE)
	_box(data,size,sill-16,sea+26,32,4,MOSSY_STONE)

static func _ruin(data: Dictionary, size: Vector2i, center: int, top: int, width: int, height: int) -> void:
	# Open side entrances and a broken roof admit real bodies and Water.
	var left := center-width/2
	_box(data,size,left,top,width,height,Setup.WATER)
	_box(data,size,left,top+height-8,width,8,INDUSTRIAL_BRICK)
	_box(data,size,left,top,8,height,INDUSTRIAL_BRICK)
	_box(data,size,left+width-8,top,8,height,INDUSTRIAL_BRICK)
	_box(data,size,left-8,top,width/3,8,RUSTED_STEEL)
	_box(data,size,left+width*2/3,top,width/3+8,8,RUSTED_STEEL)
	_box(data,size,left,top+22,8,42,Setup.WATER)
	_box(data,size,left+width-8,top+22,8,42,Setup.WATER)
	for offset: int in range(28,width-16,40): _box(data,size,left+offset,top+height-26,4,18,STEEL_PIPE)
	_box(data,size,center-10,top+height-16,20,8,STEEL_GRATING)

static func _boat(data: Dictionary, model: String, id: int, position: Vector2, parameters: Dictionary) -> void:
	var actor := Setup.instance(model,id,position)
	actor.control.source = "passive"
	actor.options["boat"] = {"thrust_multiplier":0.0,"throttle_slew":2.4}
	actor.options.boat.merge(parameters,true)
	actor.options["hydromechanics"] = Maritime.hydro(StringName(model))
	data.actors.append(actor)

static func _cargo(data: Dictionary, id: int, position: Vector2, mass_multiplier: float = 2.6) -> void:
	var actor := Setup.instance(Setup.BARREL,id,position)
	actor.options.mass_multiplier = mass_multiplier
	# Original salvage bodies share the geometry-based maritime Water law.
	actor.options["hydromechanics"] = Maritime.hydro(&"reference_barrel")
	data.actors.append(actor)

static func rescue_x(size: Vector2i) -> int:
	return clampi(int(round(float(size.x)*0.10)),320,size.x-112)

static func salvage_x(size: Vector2i) -> int:
	return clampi(int(round(float(size.x)*0.44)),240,size.x-112)

static func apply(id: String, data: Dictionary, size: Vector2i, sea: int) -> void:
	if id not in ROUTES: return
	_quay(data,size,12,sea)
	_quay(data,size,size.x-12,sea,true)
	match id:
		"archipelago":
			var x := rescue_x(size)
			# Damage fills from the actual exterior after Play; no initial
			# reservoir Water or successful rescue is fabricated.
			_box(data,size,x-60,sea+92,120,8,MOSSY_STONE)
			_boat(data,"pixelboat_survey",2,Vector2(x,sea+20),{"ballast":0.8,"trim":0.35,"initial_breach_a":0.75})
			_cargo(data,3,Vector2(mini(x+100,size.x-32),sea+62))
		"coastal_trench":
			var x := salvage_x(size)
			var top := mini(sea+180,size.y-142)
			_ruin(data,size,x,top,176,112)
			_cargo(data,2,Vector2(x-26,top+76))
			_cargo(data,3,Vector2(x+26,top+76),1.6)
			_box(data,size,x-128,top-18,64,12,Setup.BASALT)
			_box(data,size,x+64,top-18,64,12,Setup.BASALT)
		"reef_passage":
			var x := rescue_x(size)
			_box(data,size,x-48,sea+38,96,10,LIMESTONE)
			# The damaged skiff must actually settle on the shelf: 4.07 dry
			# assembly + 3 solid ballast + up to 1.68 in the breached tank
			# exceeds its 7.932 full displacement. Pumping restores reserve.
			# The exposed fore plate sample sits outside the bow and above its
			# carried anchor, retaining an observed vertical Water-head column.
			_boat(data,"pixelboat_skiff",2,Vector2(x,sea+25),{"ballast":3.0,"initial_breach_b":0.45,
				"initial_breach_b_x":23.0,"initial_breach_b_y":-4.5})
			# This original salvage body is negatively buoyant (2.24 displaced
			# mass). A floating 1.5 load obstructed the one-plane sailing lane.
			_cargo(data,3,Vector2(mini(x+96,size.x-32),sea+32),2.6)
		"cargo_route":
			var x := rescue_x(size)
			_boat(data,"pixelboat_barge",2,Vector2(x,sea-3),{})
			_cargo(data,3,Vector2(mini(x+100,size.x-56),sea+70))
			_cargo(data,4,Vector2(mini(x+130,size.x-28),sea+70))
			_box(data,size,x+72,sea+100,90,8,STEEL_GRATING)
			_box(data,size,size.x-216,sea+48,96,8,STEEL_GRATING)
			_box(data,size,size.x-216,sea+28,6,20,STEEL_PLATE)
			_box(data,size,size.x-126,sea+28,6,20,STEEL_PLATE)
	data.next_id = data.actors.size()+1

static func guidance(id: String, size: Vector2i) -> String:
	match id:
		"archipelago": return "Rescue: a breached survey launch waits near x %d. Approach slowly, attach with T, and tow into harbour. Select the casualty to inspect its breach and run its bilge." % rescue_x(size)
		"coastal_trench": return "Survey and salvage: a flooded works at x %d contains two original cargo bodies. Use Water ballast to descend, attach to cargo, and recover it to harbour." % salvage_x(size)
		"reef_passage": return "Refloat: a damaged skiff rests near x %d. Reduce its loading or pump while pulling with a tow line. Watch the shallow shelves and actual line tension." % rescue_x(size)
		"cargo_route": return "Working passage: an unpowered barge and submerged cargo wait near x %d. Approach submerged cargo with the bow closest, attach through F9 Equipment, and hoist it clear of the stern propeller. Carry it to the receiving cradle at x %d; release with T." % [rescue_x(size),size.x-168]
		_: return "T attaches or releases a nearby vessel or object. Hold Z to shorten the line; Y pays it out. H recovers your own released payload."
