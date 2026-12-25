class_name CyberObjectAppearance
extends RefCounted

## How a loose or broken object looks. Pictures only: it reads a detached, completed row and returns a texture of
## row.width x row.height. It never sees a pose, a contact or the World, and nothing here is fed back.
##
## Row keys it understands. Every one but the first three is optional and a missing or wrong-sized one is ignored:
##   width, height, rgba        the native flat colours (the fallback)
##   cells   bytes, w*h         World material of each cell, 0 for none
##   looks   bytes, w*h         authored look of each cell
##   fresh   bytes, w*h         1 where a break exposed the cell, 0 on original surface
##   authored_origin  Vector2i  where cell (0,0) was authored, so grain and brick courses run on across a break
##   size_class  0 whole, 1 chunk, 2 chip, 3 fines; worked out from the cell count when it is not given
##
## A presenter with a texture hook can use it as is:  overlay.appearance = CyberObjectAppearance.texture
enum Size {WHOLE,CHUNK,CHIP,FINES}
const CHUNK_CELLS := 48
const CHIP_CELLS := 8
# Which grain a base material shows when it is loose. Everything else gets a fine speckle.
const COURSES := [1,13,38,39,40,41,42,43,49,58]          # brick and block: 8 x 4 courses
const PLANKS := [7,46]                                   # timber: long grain
const PLATES := [28,50,51]                               # metal: seams far apart, a bright rub
static var _names := {}

static func size_class(row: Dictionary, count: int) -> int:
	if row.get("size_class") is int and int(row.size_class) >= 0 and int(row.size_class) <= Size.FINES: return row.size_class
	return Size.CHUNK if count >= CHUNK_CELLS else Size.CHIP if count >= CHIP_CELLS else Size.FINES

static func _plane(row: Dictionary, key: String, cells: int) -> PackedByteArray:
	var value: Variant = row.get(key)
	return value if value is PackedByteArray and value.size() == cells else PackedByteArray()

static func _hash(x: int, y: int, salt: int) -> float:
	var n: int = (x*374761393+y*668265263+salt*2147483) & 0x7fffffff
	n = ((n ^ (n >> 13))*1274126177) & 0x7fffffff
	return float((n ^ (n >> 16)) & 1023)/1023.0

static func _grain(material: int, x: int, y: int) -> float:
	var speckle := _hash(x,y,material)-0.5
	if material in COURSES:
		var row := floori(y/4.0)
		var joint := posmod(y,4) == 0 or posmod(x+4*posmod(row,2),8) == 0
		return -0.24 if joint else (_hash(floori((x+4*posmod(row,2))/8.0),row,material)-0.5)*0.20+speckle*0.08
	if material in PLANKS: return (_hash(floori(x/7.0),y,material)-0.5)*0.24+(-0.18 if posmod(y,5) == 0 else 0.0)+speckle*0.06
	if material in PLATES: return (-0.22 if posmod(x,12) == 0 or posmod(y,9) == 0 else 0.0)+speckle*0.07
	return speckle*0.18

static func image(row: Dictionary) -> Image:
	var w := int(row.get("width",0))
	var h := int(row.get("height",0))
	var flat: Variant = row.get("rgba")
	if w <= 0 or h <= 0 or not flat is PackedByteArray or flat.size() != w*h*4: return null
	var cells := _plane(row,"cells",w*h)
	var fresh := _plane(row,"fresh",w*h)
	var origin: Vector2i = row.authored_origin if row.get("authored_origin") is Vector2i else Vector2i.ZERO
	var filled := PackedByteArray()
	filled.resize(w*h)
	var count := 0
	for i: int in w*h:
		if flat[i*4+3] > 0:
			filled[i] = 1
			count += 1
	var kind := size_class(row,count)
	var out: PackedByteArray = flat.duplicate()
	for y: int in h:
		for x: int in w:
			var i := y*w+x
			if filled[i] == 0: continue
			var material := int(cells[i]) if not cells.is_empty() else 0
			var up := y == 0 or filled[i-w] == 0
			var down := y == h-1 or filled[i+w] == 0
			var side := x == 0 or filled[i-1] == 0 or x == w-1 or filled[i+1] == 0
			var tone := 1.0+_grain(material,origin.x+x,origin.y+y)
			if not fresh.is_empty() and fresh[i] == 1:
				# A new face: raw, pale and rough, so a break reads against paint and weather.
				tone = 1.34+(_hash(origin.x+x,origin.y+y,91)-0.5)*0.5
			elif kind <= Size.CHUNK:
				if up: tone *= 1.16
				elif down or side: tone *= 0.72
			# Chips catch the light, fines sink into the floor: three visual weights for one material.
			if kind == Size.CHIP: tone *= 1.12
			elif kind == Size.FINES: tone *= 0.74
			for c: int in 3:
				var value := float(flat[i*4+c])*tone
				if kind == Size.FINES: value = lerpf(value,58.0,0.25)
				out[i*4+c] = int(clampf(value,0.0,255.0))
	return Image.create_from_data(w,h,false,Image.FORMAT_RGBA8,out)

static func texture(row: Dictionary) -> Texture2D:
	var picture := image(row)
	return ImageTexture.create_from_image(picture) if picture != null else null
