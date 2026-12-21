extends RefCounted

# A single Setup-v2 canvas. The gantries, dry galleries and drowned viaduct
# are solid native paint. No scenery nodes, tick callbacks or landing pads.
const Setup = preload("res://scripts/workbench_setup.gd")
const Cell = preload("res://scripts/cell_world.gd")
const Ferry = preload("res://scripts/workbench_ferry.gd")
const AirDeck = preload("res://scripts/workbench_air_deck.gd")
const Freight = preload("res://scripts/workbench_lift_dock.gd")
const Inlet = preload("res://scripts/pixelboat_inlet.gd")
const EXTENT := Vector2i(1024,512)
const VIEW := Rect2i(0,126,436,270)
const EAST := Rect2i(556,106,468,290)
const RESCUE := Rect2i(340,128,464,272)
const SEA := Ferry.WATERLINE
const BED := 384
const QUAY := 782
const LANDING := Vector2(640,SEA-4)
const ATLAS := Vector2(896,224)


static func build(policy: Variant) -> Dictionary:
	# Air Deck selects the admitted FreeMass carrier for the Wave Flow setting
	# in Ferry. Both propellers work in that same finite body of Water.
	var air := AirDeck.build(policy)
	if air.is_empty(): return {}
	var doc := _harbour(air.liquid_policy)
	doc.rule_radius = air.rule_radius
	# Reuse the actual authored actors, including tuning and controller
	# choices. Only their starting positions and document-local IDs change.
	_pair(doc,air,LANDING)
	_pair(doc,Freight.build(PackedInt32Array(doc.liquid_policy)),ATLAS)
	return doc


static func recovery(policy: Variant) -> Dictionary:
	var doc := _harbour(policy)
	_beacon_and_sill(doc.edits)
	# The tug's aft fitting and skiff's bow are about 56 cells apart with
	# a clear cast (96 max). No pre-attached line or initial velocity.
	var tug := Setup.instance("pixelboat_tug",1,Vector2(540,SEA-3))
	tug.options = Inlet.options("balanced",&"pixelboat_tug",true)
	var skiff := Setup.instance("pixelboat_skiff",2,Vector2(448,SEA-3))
	skiff.control.source = "passive"
	skiff.options = Inlet.options("balanced",&"pixelboat_skiff",true)
	skiff.options.boat.thrust_multiplier = 0.0
	doc.actors = [tug,skiff]
	doc.selected = 1
	doc.next_id = 5 # Keep the same freight identities at the east pier.
	_pair(doc,Freight.build(PackedInt32Array(doc.liquid_policy)),ATLAS)
	return doc


static func _harbour(policy: Variant) -> Dictionary:
	var doc := Ferry.build(policy)
	doc.extent = [EXTENT.x,EXTENT.y]
	var edits: Array = []
	# Preserve the original west pier right through the open water. Drop the
	# former receiving dock and east barrier, extending the channel instead.
	for stamp: Array in doc.edits:
		if stamp[0] >= 435: continue
		var width := mini(int(stamp[2]),435-int(stamp[0]))
		edits.append([stamp[0],stamp[1],width,stamp[3],stamp[4]])
	edits.append([435,BED,EXTENT.x-435,EXTENT.y-BED,Setup.WALL])
	edits.append([435,SEA,QUAY-435,BED-SEA,Setup.WATER])
	_viaduct(edits)
	_terminal(edits)
	# Crane coordinates are local to each bank. The west tower bears on the
	# shed roof. The shorter east boom leaves the air approach open.
	_gantry(edits,6,150,226,1,10,Cell.NEON_AMBER)
	_gantry(edits,848,126,246,-1,6,Cell.NEON_CYAN)
	doc.edits = edits
	return doc


static func _pair(doc: Dictionary, source: Dictionary, origin: Vector2) -> void:
	var offset := origin-Setup.point(source.actors[0].spawn)
	for i: int in 2:
		var actor: Dictionary = source.actors[i].duplicate(true)
		var point := Setup.point(actor.spawn)+offset
		actor.spawn = [point.x,point.y]
		actor.id = doc.next_id
		doc.next_id += 1
		doc.actors.append(actor)


static func _viaduct(e: Array) -> void:
	# Three flooded arches. Even the highest cap leaves 59 cells of Water.
	e.append([443,350,122,6,Cell.INDUSTRIAL_BRICK])
	e.append([443,348,122,2,Cell.STEEL_PLATE])
	for x: int in [447,483,519,555]:
		e.append([x,356,6,28,Cell.INDUSTRIAL_BRICK])
		e.append([x-3,377,12,7,Cell.GRANITE_BLOCK])
		e.append([x-2,347,10,4,Cell.STEEL_PLATE])
		e.append([x,348,6,2,Cell.NEON_CYAN])
		for i: int in 3:
			e.append([x-7+2*i,356+3*i,20-4*i,3,Cell.INDUSTRIAL_BRICK])


static func _beacon_and_sill(e: Array) -> void:
	# Striped light on the rock behind the stranded skiff. Its plinth reaches
	# the bed. The east face stops short of the skiff's stowed drogue.
	for i: int in 5:
		e.append([350+4*i,364-20*i,68-8*i,20,Cell.GRANITE_BLOCK])
	for i: int in 6:
		e.append([366+i,266-18*i,36-2*i,18,Cell.CERAMIC_TILE if i%2==0 else Cell.RED_BRICK])
		e.append([382,270-18*i,4,9,Cell.DARK_GLASS])
	e.append([360,171,48,6,Cell.PAINTED_STEEL])
	e.append([369,151,30,20,Cell.PAINTED_STEEL])
	e.append([372,154,24,16,Cell.CHEMICAL_GLASS])
	e.append([380,155,8,14,Cell.NEON_AMBER])
	for i: int in 4:
		e.append([365+4*i,148-3*i,38-8*i,3,Cell.INDUSTRIAL_BRICK])
	e.append([383,132,2,7,Cell.STEEL_PLATE])
	# A drowned lock threshold leaves 22 cells of water at its crest.
	# The tug's slung gear has less clearance here than the skiff's.
	for i: int in 6:
		e.append([590+9*i,370-12*i,136-18*i,14,Cell.INDUSTRIAL_BRICK])
	e.append([635,310,46,4,Cell.STEEL_PLATE])
	for x: int in [636,674]:
		e.append([x,311,6,2,Cell.NEON_AMBER])
	# A short berth inside the threshold with a rubber-faced stopping block.
	e.append([760,267,22,117,Setup.WALL])
	e.append([757,268,5,58,Cell.RUBBER])
	e.append([755,262,27,6,Cell.HAZARD_STRIPE])
	e.append([766,232,5,37,Cell.PAINTED_STEEL])
	e.append([763,227,11,6,Cell.NEON_CYAN])


static func _terminal(e: Array) -> void:
	# Freight's runway and three-cell loading plinth, translated (+736,-74).
	# The quay wall seals the west end of the dry galleries from the sea.
	e.append([QUAY,246,EXTENT.x-QUAY,12,Setup.WALL])
	e.append([945,243,21,3,Setup.WALL])
	e.append([QUAY,258,12,BED-258,Setup.WALL])
	e.append([QUAY+12,258,EXTENT.x-QUAY-12,6,Cell.PAINTED_STEEL])
	e.append([QUAY+12,260,EXTENT.x-QUAY-12,1,Cell.NEON_CYAN])
	for x: int in range(QUAY,998,54):
		e.append([x,264,12,120,Setup.WALL])
		e.append([x+3,274,6,96,Cell.INDUSTRIAL_BRICK])
		e.append([x+12,264,42,4,Cell.STEEL_GRATING])
		for i: int in 4:
			e.append([x+12,268+4*i,12-3*i,4,Setup.WALL])
			e.append([x+42+3*i,268+4*i,12-3*i,4,Setup.WALL])
		e.append([x+24,268,18,3,Cell.STEEL_PLATE])
		e.append([x+27,269,12,2,Cell.NEON_AMBER])
		e.append([x+12,314,42,4,Cell.STEEL_GRATING])
		e.append([x+12,345,42,5,Cell.COPPER_PIPE])
		e.append([x+12,370,42,14,Cell.INDUSTRIAL_BRICK])
		for j: int in 4:
			e.append([x+15+10*j,304,2,10,Cell.STEEL_PLATE])
		e.append([x+12,303,42,2,Cell.STEEL_PLATE])
	e.append([998,258,26,126,Setup.WALL])
	# Sectioned fenders, waterline gauge and a clear edge above the barrel.
	for y: int in range(256,354,16):
		e.append([782,y,5,11,Cell.RUBBER])
		e.append([789,y,3,3,Cell.CERAMIC_TILE])
	e.append([984,168,40,78,Cell.INDUSTRIAL_BRICK])
	e.append([982,164,42,5,Cell.PAINTED_STEEL])
	for y: int in range(175,235,20):
		for x: int in [989,1000,1011]:
			e.append([x,y,8,13,Cell.DARK_GLASS])
			e.append([x+1,y+1,6,3,Cell.CHEMICAL_GLASS])
	e.append([1005,126,9,38,Cell.INDUSTRIAL_BRICK])
	e.append([1003,124,13,4,Cell.STEEL_PLATE])
	e.append([1005,122,9,2,Cell.NEON_AMBER])


static func _gantry(e: Array, origin: int, y: int, foot: int, direction: int, bays: int, light: int) -> void:
	# Mirror local boxes, keeping the jib's lifting tackle inboard of its tip.
	var r := func(u: int, v: int, w: int, h: int, material: int) -> void:
		e.append([origin+u if direction>0 else origin-u-w,y+v,w,h,material])
	var length := bays*24
	var height := foot-y
	for u: int in [22,52]:
		r.call(u,17,8,height-17,Cell.PAINTED_STEEL)
		r.call(u+2,20,2,height-24,Cell.STEEL_PLATE)
		r.call(u-2,height-5,12,5,Cell.STEEL_PLATE)
	for v: int in range(18,height-21,20):
		r.call(28,v,26,3,Cell.PAINTED_STEEL)
		for i: int in 10:
			r.call(29+2*i if (v-18)%40==0 else 48-2*i,v+2+2*i,5,3,Cell.STEEL_GRATING)
	r.call(0,0,length,4,Cell.PAINTED_STEEL)
	r.call(0,16,length,5,Cell.PAINTED_STEEL)
	r.call(0,16,length,1,Cell.STEEL_PLATE)
	for bay: int in bays:
		var start := 24*bay
		r.call(start,3,3,14,Cell.PAINTED_STEEL)
		for i: int in 7:
			r.call(start+2+3*i,3+2*i if bay%2==0 else 15-2*i,5,3,Cell.STEEL_PLATE)
		r.call(start+4,18,4,2,light)
	r.call(length-3,0,3,18,Cell.PAINTED_STEEL)
	r.call(2,21,18,14,Cell.INDUSTRIAL_BRICK)
	r.call(2,33,18,3,Cell.HAZARD_STRIPE)
	r.call(34,-14,18,14,Cell.PAINTED_STEEL)
	r.call(31,-16,24,3,Cell.STEEL_PLATE)
	r.call(37,-11,12,8,Cell.CHEMICAL_GLASS)
	r.call(42,-11,2,8,Cell.PAINTED_STEEL)
	r.call(36,-19,4,3,light)
	var hoist := length-34
	r.call(hoist-6,20,18,6,Cell.HAZARD_STRIPE)
	# Run each cable through the yellow cladding into the load-bearing jib.
	for u: int in [hoist-2,hoist+6]:
		r.call(u,19,2,30,Cell.STEEL_PLATE)
	r.call(hoist-4,49,12,5,Cell.PAINTED_STEEL)
	r.call(hoist,54,3,5,Cell.STEEL_PLATE)
	r.call(hoist,59,8,3,Cell.STEEL_PLATE)
	r.call(hoist+5,56,3,3,Cell.STEEL_PLATE)
