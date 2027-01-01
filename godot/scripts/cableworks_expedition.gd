extends RefCounted

## One continuous editable start. The three recipes run once, into the same
## Play plane. Visiting an old site never loads a map or replaces a pilot.
const Yard = preload("res://scripts/cableworks_yard.gd")
const Foundry = preload("res://scripts/cableworks_foundry.gd")
const City = preload("res://scripts/cableworks_city.gd")
const EXTENT := Vector2i(Yard.EXTENT.x + Foundry.EXTENT.x + City.EXTENT.x, City.EXTENT.y)
const WEST := Vector2i(0, EXTENT.y - Yard.EXTENT.y)
const CENTRE := Vector2i(Yard.EXTENT.x, EXTENT.y - Foundry.EXTENT.y)
const EAST := Vector2i(EXTENT.x - City.EXTENT.x, 0)
const SPAWN := Yard.SPAWN + Vector2(WEST)

# The lighting document held twelve fixtures when this was laid out. Keep the four local lamps
# nearest each site's main work areas. All emissive materials remain intact.
class District extends RefCounted:
	var kit: RefCounted
	var offset: Vector2i
	var lamps: Array

	func _init(target: RefCounted, origin: Vector2i, selected: Array) -> void:
		kit = target
		offset = origin
		lamps = selected

	func play(x: int, y: int, w: int, h: int, material: int, finish: int = 0) -> void:
		kit.play(x+offset.x,y+offset.y,w,h,material,finish)

	func rear(x: int, y: int, w: int, h: int, value: int, plane: String = "scripted") -> void:
		kit.rear(x+offset.x,y+offset.y,w,h,value,plane)

	func light(x: int, y: int, radius: float, color: Color, energy: float = 1.0) -> void:
		if Vector2i(x,y) in lamps:
			kit.light(x+offset.x,y+offset.y,radius,color,energy)


static func build(k: RefCounted) -> void:
	Yard.build(District.new(k,WEST,[Vector2i(149,162),Vector2i(250,165),Vector2i(521,110),Vector2i(866,116)]))
	Foundry.build(District.new(k,CENTRE,[Vector2i(168,203),Vector2i(464,175),Vector2i(725,213),Vector2i(507,442)]))
	City.build(District.new(k,EAST,[Vector2i(376,500),Vector2i(190,104),Vector2i(755,362),Vector2i(260,706)]))
	_works_gate(k)
	_tram_gate(k)


static func _works_gate(k: RefCounted) -> void:
	# The crane's upper walkway also ties the two curtain walls together.
	# Cut the inspection openings below the wet races, leaving the header
	# sealed and both the ram and the high drawbench supported.
	_walk(k,942,626,199)
	k.play(995,634,21,4,58,39)
	_walk(k,994,548,64)
	k.play(1029,558,8,69,62,45)
	k.play(1014,558,5,12,62,6)
	k.play(1014,568,5,2,77)
	_walk(k,1101,552,42)
	_braces(k,949,598,9)
	_gate(k,996,1040,939,995)
	_walk(k,954,995,116)
	_walk(k,978,929,80)
	# A small counterweight narrows the lower opening. It hangs from
	# one orange eye with enough room to fall free of the hoist.
	_eye(k,1019,939,971)
	k.play(1007,971,24,10,63,19)
	k.play(1007,971,24,2,53,47)
	for x: int in [1010,1025]: k.play(x,971,3,10,119,49)


static func _tram_gate(k: RefCounted) -> void:
	# The high tram has lost its middle leaf. The replacement hangs above
	# the gap by one eye. Dropping it leaves an eight-cell bearing at
	# either end. The causeway beneath the furnaces is independent.
	_gate(k,2078,2106,552,608)
	_walk(k,1974,608,70)
	k.play(1993,618,10,58,58,39)
	k.play(1996,618,4,58,62,40)
	_walk(k,2078,608,20)
	_walk(k,2017,513,77)
	_eye(k,2061,523,572)
	k.play(2036,572,50,9,63,19)
	k.play(2036,572,50,2,53,47)
	for x: int in [2040,2052,2067,2079]: k.play(x,572,3,9,119,49)
	_braces(k,1979,581,6)
	_gate(k,2032,2106,1069,1101)
	_walk(k,2025,1101,124)
	_walk(k,2002,1059,94)
	k.play(2119,1111,10,61,58,39)
	k.play(2121,1111,6,61,62,40)


static func _gate(k: RefCounted, left: int, right: int, top: int, floor_y: int) -> void:
	k.play(left,top,right-left,floor_y-top,0)
	for x: int in [left,right-7]:
		k.play(x,top-4,7,4,62,6)
		k.play(x,top-2,7,2,77)
		k.rear(x+2,top,3,floor_y-top,65)
		for y: int in range(top+5,floor_y-5,9): k.rear(x+1,y,5,2,52)


static func _eye(k: RefCounted, x: int, y: int, end: int) -> void:
	k.play(x-2,y,4,end-y,63,31)
	k.play(x-4,end-19,8,6,79)
	k.play(x-2,end-18,4,4,119,42)


static func _walk(k: RefCounted, x: int, y: int, w: int) -> void:
	k.play(x,y,w,10,58,39)
	k.play(x,y,w,3,62,44)
	k.play(x,y+8,w,2,65)
	for at: int in range(x+10,x+w-10,17):
		k.play(at,y+2,4,7,62,40)
		k.play(at+1,y+4,2,2,119,49)
	for edge: int in [x,x+w-6]: k.play(edge,y+2,6,3,77)


static func _braces(k: RefCounted, x: int, y: int, count: int) -> void:
	# Remains of the old overhead glazing, on the back wall.
	for i: int in count:
		var col := x+20*i
		k.rear(col,y,2,28,50)
		if i%3 != 0: k.rear(col+2,y+3,18,20,72|(14<<16))
		for j: int in 10:
			k.rear(col+j*2,y+(2*j if i%2 else 20-2*j),3,4,52)
	k.rear(x,y,20*count,3,65)
