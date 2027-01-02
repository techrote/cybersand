extends RefCounted

## Strokes that grow or are fitted where they are drawn. A recipe (which brush, its numbers, a
## seed and the path) and the ground it is drawn on give the same cells every time; nothing is
## asked of any service. What comes out is an ordinary piece: previewed, refused, placed and
## undone like one.
##
## Three kinds, never mixed up: a brush that *bears* draws real solids on Play; one that *dresses*
## draws behind Play, where nothing stands on it; one that *tones* only changes the finish of what
## is already there, and never what it is.
const Assembly = preload("res://scripts/worldsmith/assembly.gd")
const Groups = preload("res://scripts/worldsmith/groups.gd")
const Foundry = preload("res://scripts/workbench_art_foundry.gd")
const TAR := 46 | 3 << 16
const BARK := 46 | 37 << 16
const SILVER := 46 | 11 << 16
const MOSS := 97 | 22 << 16
const LEAF := 97 | 38 << 16
const BLOOM := 97 | 23 << 16
const DRY := 97 | 24 << 16
const ROCK := 40 | 17 << 16
const FACET := 40 | 16 << 16
const CUT := 40 | 18 << 16
const EARTH := 109 | 36 << 16
const LOAM := 214 | 58 << 16
const MATTE := 62 | 5 << 16
const SCORED := 62 | 6 << 16
const PALE := 62 | 7 << 16
const GREASE := 62 | 119 << 16
const STUDS := 62 | 114 << 16
const BURNT := 62 | 121 << 16
const TEAL := 62 | 120 << 16
const OXIDE := 63 | 19 << 16
const CHIPPED := 63 | 124 << 16
const SHEET := 64 | 105 << 16
const RUSTED := 64 | 106 << 16
const SOOT := 57 | 8 << 16
const GRIME := 57 | 125 << 16
const FLEMISH := 43 | 50 << 16
const SOAKED := 43 | 51 << 16
const MESH := 311 | 93 << 16
const CABLE := 314 | 100 << 16
const AMBER := 314 | 99 << 16

const PLANES := ["play","scripted","background","effects"]
const FAR := {"background":0.45,"effects":0.05,"scripted":0.0}
const RAMPED := ["width","density","long","space"]
const MOST_ALSO := 4
# Numbers a brush was given later. A recipe from before has none, and means the start value.
const LATER := {"roots":["hug","braid"],"canopy":["sun"]}
# What may change along a stroke, by brush. The finish can along any that draws something.
const CURVED := {"roots":["width","long","branch","vary"],"arch":["width"],"curtain":["long","density","space","thick","lean"],"canopy":["width","density","leaf","lean"],"moss":["density","tall"],
	"ferns":["tall","density","space","lean"],"rocks":["width","space","crack"],"sediment":["width"],"veins":["thick","lean"],"cladding":["density","rust"],"ribs":["width","thick"],"cables":["sag"],"plates":["width","rust"],
	"masonry":["width","torn"],"cutaway":["width","torn"],"wear":["width","density"],"passage":["width","wall","vary"],"pipe":["width","rust"],"tiles":["width","density"],
	"tendrils":["long","density","space","curl","leaf"],"lichen":["width","density"],"cover":["density","tall","bloom","lean"],"cavity":["width","wall","rough"],"crystals":["long","space","thick","lean"],"duct":["width","rust"],"trim":["deep"],"truss":["width","space"]}
const SHADE := "shade"
const MOST_POINTS := 8
## Shapes to begin a curve from, as shares of the number itself.
const SHAPES := {"Even":[[0.0,1.0],[1.0,1.0]],"Thins out":[[0.0,1.0],[1.0,0.2]],"Builds up":[[0.0,0.2],[1.0,1.0]],"Swells":[[0.0,0.35],[0.5,1.4],[1.0,0.35]],"Waist":[[0.0,1.2],[0.5,0.45],[1.0,1.2]],"Fades at the end":[[0.0,1.0],[0.65,1.0],[1.0,0.0]],"Two knots":[[0.0,0.7],[0.25,1.5],[0.5,0.6],[0.75,1.5],[1.0,0.7]],"Flares":[[0.0,1.9],[0.18,1.0],[1.0,0.8]]}
const MOST_AVOID := 200
const MOST_PATH := 400
const MOST_AREA := 786432
const REACH := 200                  # how far a brush may look for ground

## id: [name, family, kind, what it says]. Parameters have a name, a range, a start and a step.
const KINDS := {
	"roots":["Roots","Organic","bear","Limbs that part and come together again, thick to thin. Real wood."],
	"arch":["Root arch","Organic","bear","From one end to the other over a bow, with feet that find the ground."],
	"curtain":["Hanging roots","Organic","dress","Strands from whatever hangs over the stroke."],
	"canopy":["Canopy edge","Organic","dress","Leaves in open clusters. Light comes through the gaps."],
	"moss":["Moss","Organic","dress","Sparse, and only on what faces up."],
	"ferns":["Crevice ferns","Organic","dress","Where something shelters the ground, and not in the open."],
	"rocks":["Broken rock","Organic","bear","Faceted stone bedded in the ground, with real cracks."],
	"sediment":["Sediment","Organic","bear","Earth in beds, as steep as it would lie."],
	"veins":["Veins","Organic","tone","Mineral or bark running through what is there."],
	"cladding":["Corrugated skin","Industrial","dress","Sheets on a grid, some missing, rust under the joints."],
	"ribs":["Ribs","Industrial","bear","Frames at even steps across the stroke, tied by a flange."],
	"cables":["Cable bundle","Industrial","dress","Lines side by side that sag between their clips."],
	"plates":["Riveted plates","Industrial","bear","Plates with seams and rivets. Solid."],
	"masonry":["Broken masonry","Industrial","bear","Courses that end where a brick ends, bars showing at the break."],
	"cutaway":["Cutaway","Industrial","open","Opens what is there with a torn edge, and shows what is behind."],
	"wear":["Wear","Industrial","tone","Rust, soot and damp on what is there, heavier under edges."],
	"passage":["Drawn passage","Organic","bore","An open way with woven walls, as wide as you like and along any line. Level ends join Root passages."],
	"pipe":["Drawn pipe","Industrial","bore","An open pipe along any line, strapped to the wall behind. Level ends of its size join a water main."],
	"tiles":["Tiled panel","Industrial","dress","Glazed tiles on a grid. Some are gone, and the mesh shows."],
	"tendrils":["Tendrils","Organic","dress","They creep along whatever surface is near, leave it at last, and curl."],
	"lichen":["Lichen","Organic","tone","Pale rings on bark and stone, where air and light can reach."],
	"cover":["Ground cover","Organic","dress","Low leaves over what faces up, in drifts, with a few blossoms."],
	"cavity":["Cavity","Organic","bore","A chamber hollowed out of solid ground, with woven walls. Ways that lead in stay open."],
	"crystals":["Mineral growth","Organic","bear","Faceted prisms that grow out of the surface they are on. Solid."],
	"duct":["Air duct","Industrial","dress","Square sheet duct with flanges, hung from what is above it."],
	"trim":["Edge trim","Industrial","tone","The edges of what is solid picked out: bright lip, bolt strip, hazard band."],
	"truss":["Lattice truss","Industrial","bear","Two chords and a web between them. Solid, and one sees through it."],
}
const WIDTH := ["width","Width",2.0,96.0,18.0,1.0]
const TAPER := ["taper","Thins to",0.0,1.0,0.25,0.05]
const DENSITY := ["density","Density",0.05,1.0,0.6,0.05]
const VARY := ["vary","Variation",0.0,1.0,0.5,0.05]
const SPACE := ["space","Spacing",4.0,96.0,24.0,1.0]
const LEAN := ["lean","Leans",-60.0,60.0,0.0,1.0]
const FALL := ["fall","Fades out",0.0,1.0,0.5,0.05]
const LONG := ["long","Length",4.0,180.0,60.0,1.0]


static func params(id: String) -> Array:
	var set_ := func(row: Array, start: float) -> Array:
		var out := row.duplicate()
		out[4] = start
		return out
	match id:
		"roots": return [WIDTH,["hug","Hugs",0.0,1.0,0.0,0.05],["braid","Braided",0.0,1.0,0.0,0.05],TAPER,["branch","Branches",0.0,1.0,0.55,0.05],set_.call(LONG,100.0),VARY,LEAN]
		"arch": return [WIDTH,["bow","Bow",0.0,2.0,0.7,0.05],["foot","Feet",1.0,3.0,1.8,0.1],VARY]
		"curtain": return [set_.call(LONG,80.0),set_.call(DENSITY,0.5),set_.call(SPACE,9.0),["thick","Thickest",1.0,8.0,3.0,0.5],VARY,LEAN]
		"canopy": return [set_.call(WIDTH,46.0),DENSITY,["leaf","Leaf",3.0,14.0,7.0,1.0],["sun","Lit from above",0.0,1.0,0.0,0.05],VARY,LEAN]
		"moss": return [set_.call(WIDTH,20.0),set_.call(DENSITY,0.45),["tall","Tallest",1.0,7.0,3.0,1.0],VARY]
		"ferns": return [["tall","Tallest",6.0,60.0,24.0,1.0],set_.call(DENSITY,0.5),set_.call(SPACE,16.0),["roof","Shelter within",10.0,180.0,90.0,5.0],VARY,LEAN]
		"rocks": return [set_.call(WIDTH,34.0),set_.call(SPACE,26.0),["crack","Cracks",0.0,1.0,0.5,0.05],VARY]
		"sediment": return [set_.call(WIDTH,26.0),["steep","Steepest",5.0,45.0,24.0,1.0],["beds","Bed",2.0,12.0,5.0,1.0],VARY]
		"veins": return [set_.call(WIDTH,40.0),set_.call(SPACE,18.0),["thick","Thickness",1.0,6.0,2.0,0.5],VARY,LEAN]
		"cladding": return [set_.call(WIDTH,64.0),set_.call(SPACE,32.0),set_.call(DENSITY,0.85),["rust","Rust",0.0,1.0,0.4,0.05]]
		"ribs": return [set_.call(WIDTH,40.0),set_.call(SPACE,32.0),["thick","Thickness",3.0,12.0,5.0,1.0],TAPER]
		"cables": return [["lines","Lines",1.0,8.0,4.0,1.0],set_.call(SPACE,48.0),["sag","Sag",0.0,40.0,9.0,1.0],VARY]
		"plates": return [set_.call(WIDTH,16.0),set_.call(SPACE,32.0),["rust","Rust",0.0,1.0,0.25,0.05]]
		"masonry": return [set_.call(WIDTH,30.0),["torn","Torn edge",0.0,1.0,0.5,0.05],["bars","Bars",0.0,1.0,0.5,0.05],VARY]
		"cutaway": return [set_.call(WIDTH,40.0),["torn","Torn edge",0.0,1.0,0.5,0.05],["bars","Bars",0.0,1.0,0.5,0.05]]
		"passage": return [set_.call(WIDTH,44.0),["wall","Wall",5.0,24.0,11.0,1.0],VARY,["bare","Hanging roots",0.0,1.0,0.5,0.05]]
		"pipe": return [["width","Bore",4.0,48.0,12.0,2.0],["wall","Wall",2.0,8.0,4.0,1.0],set_.call(SPACE,48.0),["rust","Rust",0.0,1.0,0.3,0.05]]
		"tiles": return [set_.call(WIDTH,48.0),["tile","Tile",6.0,20.0,10.0,1.0],set_.call(DENSITY,0.8),VARY]
		"tendrils": return [set_.call(LONG,60.0),DENSITY,set_.call(SPACE,16.0),["thick","Thickest",1.0,4.0,1.5,0.5],["curl","Curls",0.0,1.0,0.5,0.05],["leaf","Leaves",0.0,1.0,0.5,0.05],VARY]
		"lichen": return [set_.call(WIDTH,46.0),set_.call(DENSITY,0.5),["ring","Ring size",5.0,40.0,13.0,1.0],["air","Within reach of air",2.0,60.0,14.0,1.0],VARY]
		"cover": return [set_.call(WIDTH,30.0),DENSITY,["tall","Tallest",3.0,24.0,9.0,1.0],["bloom","Blossom",0.0,1.0,0.25,0.05],VARY,LEAN]
		"cavity": return [["width","Across",24.0,220.0,90.0,2.0],["flat","Flattened",0.3,1.0,0.7,0.05],["wall","Wall",4.0,28.0,11.0,1.0],["rough","Uneven",0.0,1.0,0.5,0.05],["bare","Hanging roots",0.0,1.0,0.5,0.05]]
		"crystals": return [set_.call(LONG,26.0),set_.call(SPACE,12.0),["thick","Thickest",3.0,16.0,7.0,0.5],VARY,LEAN]
		"duct": return [set_.call(WIDTH,22.0),set_.call(SPACE,40.0),["rust","Rust",0.0,1.0,0.2,0.05],["hang","Hangers reach",0.0,160.0,60.0,4.0]]
		"trim": return [set_.call(WIDTH,60.0),["deep","Deep",1.0,8.0,3.0,1.0],["band","Banded",0.0,1.0,0.0,1.0]]
		"truss": return [set_.call(WIDTH,26.0),set_.call(SPACE,26.0),["thick","Thickness",2.0,8.0,3.0,1.0],["rust","Rust",0.0,1.0,0.2,0.05]]
		"wear": return [set_.call(WIDTH,50.0),DENSITY,FALL,["runs","Runs down",0.0,80.0,24.0,2.0]]
	return []


## The layer a recipe draws on. Roots may stand on Play, or only show behind it.
static func plane_of(recipe: Dictionary) -> String: return recipe.get("plane","play" if KINDS[recipe.brush][2] in ["bear","open","tone","bore"] else "scripted")


static func fresh(id: String) -> Dictionary:
	var out := {"kind":"brush","brush":id,"version":1,"seed":1,"params":{},"path":[]}
	for row: Array in params(id): out.params[row[0]] = row[4]
	return out


static func curve_ok(points: Variant) -> bool:
	if not points is Array or points.size() < 2 or points.size() > MOST_POINTS: return false
	for i: int in points.size():
		var p: Variant = points[i]
		if not p is Array or p.size() != 2 or not p.all(func(n: Variant) -> bool: return (n is float or n is int) and is_finite(n)) or p[0] < 0.0 or p[0] > 1.0 or p[1] < 0.0 or p[1] > 2.0 or (i > 0 and p[0] <= points[i-1][0]): return false
	return true


## The value of a curve at one place along the stroke. It passes through its points and goes
## nowhere between two of them that neither is at.
static func curve_at(points: Array, t: float) -> float:
	if t <= points[0][0]: return points[0][1]
	if t >= points[-1][0]: return points[-1][1]
	var i := 0
	while points[i+1][0] < t: i += 1
	var slope := func(k: int) -> float: return (points[k+1][1]-points[k][1])/(points[k+1][0]-points[k][0])
	var d: float = slope.call(i)
	var tangent := func(k: int) -> float:
		if k == 0 or k == points.size()-1: return d
		var a: float = slope.call(k-1)
		var b: float = slope.call(k)
		return 0.0 if a*b <= 0.0 else 2.0*a*b/(a+b)
	var h: float = points[i+1][0]-points[i][0]
	var s: float = (t-points[i][0])/h
	return clampf(points[i][1]*(2*s*s*s-3*s*s+1)+h*tangent.call(i)*(s*s*s-2*s*s+s)+points[i+1][1]*(3*s*s-2*s*s*s)+h*tangent.call(i+1)*(s*s*s-s*s),0.0,2.0)


static func problem(recipe: Variant) -> String:
	if not recipe is Dictionary or recipe.get("kind") != "brush" or not KINDS.has(recipe.get("brush")) or int(recipe.get("version",0)) not in [1,2] or not Assembly.frame_ok(recipe): return "This recipe is not one this build knows."
	if not recipe.get("params") is Dictionary or not recipe.get("path") is Array or recipe.path.size() > MOST_PATH: return "The stroke cannot be read."
	for row: Array in params(recipe.brush):
		var v: Variant = recipe.params.get(row[0],row[4] if row[0] in LATER.get(recipe.brush,[]) else null)
		if not (v is float or v is int) or not is_finite(v) or v < row[2] or v > row[3]: return "%s is out of range." % row[1]
	if recipe.has("plane") and (KINDS[recipe.brush][2] not in ["bear","dress"] or recipe.plane not in PLANES): return "It cannot be drawn on that layer."
	var ramps: Variant = recipe.get("ramps",{})
	if not ramps is Dictionary: return "The ramps cannot be read."
	for key: Variant in ramps: if key not in RAMPED or not ramps[key] is Array or ramps[key].size() != 3 or not ramps[key].all(func(n: Variant) -> bool: return (n is float or n is int) and n >= 0.0 and n <= 2.0): return "The ramps cannot be read."
	var curves: Variant = recipe.get("curves",{})
	if not curves is Dictionary or curves.size() > 12: return "The curves cannot be read."
	for key: Variant in curves:
		if (key != SHADE and key not in CURVED.get(recipe.brush,[])) or not curve_ok(curves[key]): return "The curves cannot be read."
	var also: Variant = recipe.get("also",[])
	if not also is Array or also.size() > MOST_ALSO: return "A stroke carries up to %d more layers." % MOST_ALSO
	for row: Variant in also:
		if not row is Dictionary or not row.get("params") is Dictionary or row.get("brush") not in KINDS or KINDS[row.brush][2] not in ["bear","dress","tone"] or not (row.get("seed",0) is int or row.get("seed",0) is float): return "A layer of this stroke cannot be read."
		for one: Array in params(row.brush):
			var v: Variant = row.params.get(one[0],one[4] if one[0] in LATER.get(row.brush,[]) else null)
			if not (v is float or v is int) or not is_finite(v) or v < one[2] or v > one[3]: return "%s is out of range." % one[1]
	var joint: Variant = recipe.get("joint",{})
	if not joint is Dictionary or not joint.keys().all(func(k: Variant) -> bool: return k in ["start","end"] and joint[k] is Dictionary and ["at","way"].all(func(v: String) -> bool: return joint[k].get(v) is Array and joint[k][v].size() == 2 and joint[k][v].all(func(n: Variant) -> bool: return (n is int or n is float) and is_finite(n))) and (joint[k].get("half") is float or joint[k].get("half") is int) and joint[k].half > 0.0 and joint[k].half < 400.0 and joint[k].get("bore") is bool): return "Where this stroke joins cannot be read."
	var avoid: Variant = recipe.get("avoid",[])
	if not avoid is Array or avoid.size() > MOST_AVOID or not avoid.all(func(c: Variant) -> bool: return c is Array and c.size() == 3 and c.all(func(n: Variant) -> bool: return (n is float or n is int) and is_finite(n))): return "What is kept clear cannot be read."
	for p: Variant in recipe.path: if not p is Array or p.size() != 3 or not p.all(func(n: Variant) -> bool: return (n is float or n is int) and is_finite(n)): return "The stroke cannot be read."
	return ""


# ---- the ground ------------------------------------------------------------------------------

var stance := {}
var area := Rect2i()
var size := Vector2i()
var layers := {}                    # layer -> values written, -1 for none
var ground := {}                    # layer -> bytes as they stand, three a cell
var shut := {}                      # layer -> cells an author protected
var noise := FastNoiseLite.new()
var dice := RandomNumberGenerator.new()
var at := {}                        # the recipe's numbers
var line: Array = []                # the path, evenly stepped: [Vector2, pressure 0–1, how far 0–1, direction, width factor]
var far := 0.0                      # its length
var ramps := {}                     # a number's factor at the start, the middle and the end
var curves := {}                    # the same by any points along it, where there is one
var zones: Array = []               # where what is drawn is fixed to the wall behind
var ends: Array = []                # openings or faces another piece may join


## Where the stroke begins or ends in another one: {"at","way","half"} each, on the map it was drawn on.
var joints: Array = []


# In the open way that the stroke leads into. Nothing is built across it.
func _open_way(p: Vector2) -> bool:
	for j: Dictionary in joints:
		var off: Vector2 = p-j.at
		if not j.bore: continue
		if off.length() < j.half if j.way == Vector2.ZERO else absf(j.way.cross(off)) < j.half and absf(j.way.dot(off)) < j.half*4.0+20.0: return true
	return false


# Wood that leaves other wood is thickest where it leaves it.
func _collar(along: float, half: float) -> float:
	var out := 1.0
	for j: Dictionary in joints:
		if j.bore: continue
		out = maxf(out,lerpf(clampf(j.half/maxf(half,0.5)*0.9,1.0,2.4),1.0,smoothstep(0.0,half*3.0+8.0,along if j.end == "start" else far-along)))
	return out


## A number of the recipe as it is at this point of the stroke.
func _v(key: String, t: float) -> float:
	return float(at[key])*_ramp(key,t)


func _ramp(key: String, t: float) -> float:
	if curves.has(key): return curve_at(curves[key],t)
	if not ramps.has(key): return 1.0
	var r: Array = ramps[key]
	return lerpf(r[0],r[1],smoothstep(0.0,0.5,t)) if t < 0.5 else lerpf(r[1],r[2],smoothstep(0.5,1.0,t))


# Only where a curve was drawn. A ramp that was there before this brush followed any stays without effect.
func _curve(key: String, t: float) -> float: return curve_at(curves[key],t) if curves.has(key) else 1.0


func _solid(x: int, y: int) -> bool:
	if x < 0 or y < 0 or x >= size.x or y >= size.y: return true
	var i := (y*size.x+x)*3
	return ground.play[i] != 0 or ground.play[i+1] != 0


func _there(layer: String, i: int) -> int: return ground[layer][i*3] | ground[layer][i*3+1] << 8 | ground[layer][i*3+2] << 16


func _put(layer: String, x: int, y: int, value: int) -> void:
	if x < 0 or y < 0 or x >= size.x or y >= size.y: return
	var i := y*size.x+x
	if shut.has(layer) and shut[layer][i]: return
	layers[layer][i] = value


func _rough(x: float, y: float, scale: float) -> float: return noise.get_noise_2d(x/scale*10.0,y/scale*10.0)*1.6


## The open cell against a surface, going `way` from `p`. null when there is none in reach.
func _surface(p: Vector2, way: Vector2i, reach: int) -> Variant:
	var c := Vector2i(p.floor())
	if _solid(c.x,c.y):
		for i: int in reach:
			c -= way
			if c.x < 0 or c.y < 0 or c.x >= size.x or c.y >= size.y: return null
			if not _solid(c.x,c.y): return c
		return null
	for i: int in reach:
		var next := c+way
		if next.x < 0 or next.y < 0 or next.x >= size.x or next.y >= size.y: return null
		if _solid(next.x,next.y): return c
		c = next
	return null


# ---- making ----------------------------------------------------------------------------------

## The stroke as a piece. `sheets` are the authored layers, `locks` layer -> protected rectangles.
## {"asset","at"} or {"error"}.
## With a `stance` the stroke is made where and as it was first drawn, and sees the ground of the
## place it is at now from there. What comes back is still the first way round: see `stand`.
static func make(recipe: Dictionary, sheets: Callable, locks: Callable, stance_ := {}) -> Dictionary:
	var why := problem(recipe)
	if not why.is_empty(): return {"error":why}
	if recipe.path.is_empty(): return {"error":"Draw a stroke."}
	var one: RefCounted = load("res://scripts/worldsmith/growth.gd").new()
	one.stance = stance_
	return one._make(recipe,sheets,locks)


## How a stroke stands now against how it was drawn: {} when nothing has changed.
## `corner`: where the box it was drawn in is on this map.
static func stance_of(recipe: Dictionary, corner: Vector2i) -> Dictionary:
	if not recipe.has("at") or not recipe.has("size"): return {}
	var out := Assembly.frame_of(recipe)
	out.merge({"at":Vector2i(int(recipe.at[0]),int(recipe.at[1])),"size":Vector2i(int(recipe.size[0]),int(recipe.size[1])),"corner":corner})
	return {} if out.turns == 0 and not out.mirror and out.at == corner else out


## From where it was drawn to where it stands, and back.
static func outward(s: Dictionary, p: Vector2) -> Vector2:
	if s.is_empty(): return p
	var q := p-Vector2(s.at)
	var box: Vector2i = s.size
	if s.mirror: q.x = box.x-1-q.x
	for i: int in s.turns:
		q = Vector2(box.y-1-q.y,q.x)
		box = Vector2i(box.y,box.x)
	return Vector2(s.corner)+q


static func inward(s: Dictionary, p: Vector2) -> Vector2:
	if s.is_empty(): return p
	var q := p-Vector2(s.corner)
	var box: Vector2i = s.size if s.turns%2 == 0 else Vector2i(s.size.y,s.size.x)
	for i: int in s.turns:
		box = Vector2i(box.y,box.x)
		q = Vector2(q.y,box.y-1-q.x)
	if s.mirror: q.x = s.size.x-1-q.x
	return Vector2(s.at)+q


static func box_by(way: Callable, s: Dictionary, box: Rect2i) -> Rect2i:
	var a := Vector2i(way.call(s,Vector2(box.position)))
	var b := Vector2i(way.call(s,Vector2(box.end-Vector2i.ONE)))
	return Rect2i(a.min(b),(a-b).abs()+Vector2i.ONE)


## A made stroke as it stands: turned with its stance.
static func stand(made: Dictionary, s: Dictionary) -> Dictionary:
	if made.has("error") or s.is_empty(): return made
	var out := Assembly.turned(made.asset,s.turns,s.mirror)
	if out.has("error"): return out
	return {"asset":out.asset,"at":box_by(outward,s,Rect2i(made.at,Assembly.size_of(made.asset))).position}


func _make(recipe: Dictionary, sheets: Callable, locks: Callable) -> Dictionary:
	at = recipe.params
	var extent: Vector2i = sheets.call("play").get_size()
	# The edges of the map it was drawn on are where its own count begins.
	if not stance.is_empty(): extent = Vector2i(int(recipe.map[0]),int(recipe.map[1])) if recipe.has("map") else Vector2i(1 << 20,1 << 20)
	var low := Vector2(1e9,1e9)
	var high := Vector2(-1e9,-1e9)
	for p: Array in recipe.path:
		low = low.min(Vector2(p[0],p[1]))
		high = high.max(Vector2(p[0],p[1]))
	ramps = recipe.get("ramps",{})
	curves = recipe.get("curves",{})
	var most := 1.0
	for key: String in ramps: most = maxf(most,ramps[key].max())
	for key: String in curves: if key != SHADE: for p: Array in curves[key]: most = maxf(most,p[1])
	var room := int(most*maxf(float(at.get("width",20.0))*1.6,float(at.get("long",0.0))*1.3)+24.0)
	if recipe.brush in ["passage","pipe"]: room += int(at.wall)+8
	if recipe.brush in ["tendrils","cover","crystals","cavity"]: room += 60
	if recipe.brush == "duct": room += int(at.hang)
	if recipe.brush in ["curtain","moss","ferns","rocks","sediment","arch"]: room = maxi(room,REACH if recipe.brush != "moss" else 60)
	if recipe.brush == "arch": room = maxi(room,int(low.distance_to(high)*float(at.bow)*0.6)+40)
	if recipe.brush in ["cables","wear"]: room += int(at.get("sag",0.0)+at.get("runs",0.0))
	area = Rect2i(Vector2i(low.floor()),Vector2i((high-low).ceil())+Vector2i.ONE).grow(room).intersection(Rect2i(Vector2i.ZERO,extent))
	if not area.has_area(): return {"error":"Draw inside the map."}
	if area.get_area() > MOST_AREA: return {"error":"That stroke covers too much at once. Draw it in parts."}
	size = area.size
	for id: String in ["play","scripted"]:
		ground[id] = _see(sheets.call(id))
		var mine := PackedInt32Array()
		mine.resize(size.x*size.y)
		mine.fill(-1)
		layers[id] = mine
		for box: Rect2i in locks.call(id)+(locks.call(recipe.plane) if recipe.has("plane") else []):
			var cut := (box if stance.is_empty() else box_by(inward,stance,box)).intersection(area)
			if not cut.has_area(): continue
			if not shut.has(id):
				var held := PackedByteArray()
				held.resize(size.x*size.y)
				shut[id] = held
			for y: int in range(cut.position.y-area.position.y,cut.end.y-area.position.y): for x: int in range(cut.position.x-area.position.x,cut.end.x-area.position.x): shut[id][y*size.x+x] = 1
	if not stance.is_empty(): _edge(sheets.call("play").get_size())
	for spot: Array in recipe.get("avoid",[]):
		for id: String in ["play","scripted"]:
			if not shut.has(id):
				var held := PackedByteArray()
				held.resize(size.x*size.y)
				shut[id] = held
			var c := Vector2(spot[0],spot[1])-Vector2(area.position)
			var r := float(spot[2])
			for y: int in range(maxi(0,int(c.y-r)),mini(size.y,int(c.y+r)+1)): for x: int in range(maxi(0,int(c.x-r)),mini(size.x,int(c.x+r)+1)): if Vector2(x,y).distance_to(c) <= r: shut[id][y*size.x+x] = 1
	noise.seed = int(recipe.seed)*7919
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.1
	noise.fractal_octaves = 2
	dice.seed = int(recipe.seed)*104729+KINDS.keys().find(recipe.brush)
	_steps(recipe.path)
	for end: String in recipe.get("joint",{}):
		var j: Dictionary = recipe.joint[end]
		joints.append({"end":end,"at":Vector2(j.at[0],j.at[1])+Vector2(0.5,0.5)-Vector2(area.position),"way":Vector2(j.way[0],j.way[1]).normalized(),"half":float(j.half),"bore":bool(j.bore)})
	if recipe.brush in ["passage","pipe"]: _true_ends()
	call("_"+str(recipe.brush))
	if curves.has(SHADE): _shaded()
	for row: Dictionary in recipe.get("also",[]): _with(row)
	return _finish(recipe,extent)


# The ground under the stroke, seen from how it was drawn. Past the edge of the map it is solid.
func _see(image: Image) -> PackedByteArray:
	if stance.is_empty(): return image.get_region(area).get_data()
	var there := box_by(outward,stance,area)
	var out := Image.create_empty(there.size.x,there.size.y,false,image.get_format())
	out.fill(Color8(1,0,0))
	var cut := there.intersection(Rect2i(Vector2i.ZERO,image.get_size()))
	if cut.has_area(): out.blit_rect(image,cut,cut.position-there.position)
	for i: int in stance.turns: out.rotate_90(COUNTERCLOCKWISE)
	if stance.mirror: out.flip_x()
	return out.get_data()


# And nothing is drawn out there.
func _edge(extent: Vector2i) -> void:
	var there := box_by(outward,stance,area)
	var cut := there.intersection(Rect2i(Vector2i.ZERO,extent))
	if cut == there: return
	var inside := Rect2i(box_by(inward,stance,cut).position-area.position,box_by(inward,stance,cut).size) if cut.has_area() else Rect2i()
	for id: String in ["play","scripted"]:
		if not shut.has(id):
			var held := PackedByteArray()
			held.resize(size.x*size.y)
			shut[id] = held
		for y: int in size.y: for x: int in size.x: if not inside.has_point(Vector2i(x,y)): shut[id][y*size.x+x] = 1


# Where something was drawn, as stretches of the list. Most of a stroke's area is never touched,
# and asking a whole stretch at once costs next to nothing.
const STRETCH := 48
static func touched(mine: PackedInt32Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	for big: int in range(0,mine.size(),STRETCH*16):
		if mine.slice(big,big+STRETCH*16).count(-1) == mini(STRETCH*16,mine.size()-big): continue
		for from: int in range(big,mini(big+STRETCH*16,mine.size()),STRETCH): if mine.slice(from,from+STRETCH).count(-1) != mini(STRETCH,mine.size()-from): out.append(from)
	return out


## Another brush over the same stroke, which finds what was just drawn as its ground. It grows on
## it, hangs from it, or wears it. A layer that only tones keeps to this stroke's own cells.
func _with(row: Dictionary) -> void:
	var next: RefCounted = load("res://scripts/worldsmith/growth.gd").new()
	next.at = row.params
	next.area = area
	next.size = size
	next.shut = shut
	next.ramps = ramps
	# The layer follows the stroke, and its own numbers their own curves.
	next.curves = row.get("curves",{})
	next.far = far
	next.line = line
	next.noise.noise_type = noise.noise_type
	next.noise.frequency = noise.frequency
	next.noise.fractal_octaves = noise.fractal_octaves
	next.noise.seed = int(row.get("seed",1))*7919+13
	next.dice.seed = int(row.get("seed",1))*104729+KINDS.keys().find(row.brush)
	for id: String in layers:
		var raw: PackedByteArray = ground[id].duplicate()
		var drawn: PackedInt32Array = layers[id]
		for from: int in touched(drawn):
			for i: int in range(from,mini(from+STRETCH,drawn.size())):
				var v := drawn[i]
				if v < 0: continue
				raw[i*3] = v & 255
				raw[i*3+1] = v >> 8 & 255
				raw[i*3+2] = v >> 16 & 255
		next.ground[id] = raw
		var mine := PackedInt32Array()
		mine.resize(size.x*size.y)
		mine.fill(-1)
		next.layers[id] = mine
	next.call("_"+str(row.brush))
	var tone: bool = KINDS[row.brush][2] == "tone"
	for id: String in layers:
		var over: PackedInt32Array = next.layers[id]
		var under: PackedInt32Array = layers[id]
		for from: int in touched(over): for i: int in range(from,mini(from+STRETCH,over.size())): if over[i] >= 0 and (not tone or under[i] > 0): under[i] = over[i]
		layers[id] = under


# Lighter or darker along the stroke, by the faces each stock has. Never another stock.
const LADDER := {46:[3,37,11],97:[22,38,24,23],40:[17,16,18],62:[119,5,6,7],63:[30,19,124,20],64:[106,105],57:[8,125,9],58:[1,101,3,2],109:[36,57],214:[58],311:[92,93,94],314:[100,99],43:[51,50],68:[109,108]}

func _shaded() -> void:
	# Which place along the stroke a part of the area belongs to, eight cells at a time.
	var wide := ceili(size.x/8.0)
	var near := PackedFloat32Array()
	near.resize(wide*ceili(size.y/8.0))
	for y: int in ceili(size.y/8.0): for x: int in wide:
		var p := Vector2(x*8+4,y*8+4)
		var best := 1e12
		for i: int in range(0,line.size(),6):
			var d: float = line[i][0].distance_squared_to(p)
			if d < best:
				best = d
				near[y*wide+x] = line[i][2]
	var shift := PackedFloat32Array()
	for i: int in 101: shift.append(curve_at(curves[SHADE],i/100.0)-1.0)
	for id: String in layers:
		var mine: PackedInt32Array = layers[id]
		for from: int in touched(mine): for i: int in range(from,mini(from+STRETCH,mine.size())):
			if mine[i] <= 0: continue
			var by := shift[int(near[(i/size.x/8)*wide+(i%size.x)/8]*100.0)]
			if absf(by) < 0.05: continue
			var steps: Array = LADDER.get(mine[i] & 65535,[])
			var at_ := steps.find(mine[i] >> 16)
			if at_ < 0: continue
			# In drifts and not in bands.
			var go := int(floorf(absf(by)*1.7+_rough(i%size.x,i/size.x,11.0)*0.45+0.4))
			mine[i] = (mine[i] & 65535) | int(steps[clampi(at_+(go if by > 0.0 else -go),0,steps.size()-1)]) << 16
		layers[id] = mine


## The last cells at each end run level or plumb, when the hand nearly did, so that the face there
## is the exact section and another piece can meet it.
func _true_ends() -> void:
	var straight := mini(18,line.size()/3)
	if straight < 6: return
	for side: int in 2:
		if joints.any(func(j: Dictionary) -> bool: return j.end == ["start","end"][side]): continue
		var tip: Vector2 = line[0][0] if side == 0 else line[-1][0]
		var inner: Vector2 = line[straight*2][0] if side == 0 else line[-1-straight*2][0]
		var way := (tip-inner).normalized()
		var axis := Vector2(signf(way.x),0) if absf(way.x) > absf(way.y) else Vector2(0,signf(way.y))
		if way.dot(axis) < 0.9: continue
		tip = tip.round()
		for i: int in straight*2:
			var n: int = i if side == 0 else line.size()-1-i
			var on := tip-axis*i
			line[n][0] = on if i < straight else on.lerp(line[n][0],smoothstep(0.0,1.0,float(i-straight)/straight))
			line[n][3] = (-axis if side == 0 else axis) if i < straight else line[n][3]
			line[n][4] = lerpf(line[0 if side == 0 else -1][4],line[n][4],smoothstep(0.0,1.0,clampf(float(i-straight)/straight,0.0,1.0)))
		ends.append([tip,axis,line[0 if side == 0 else -1][4]])


# The path as the hand meant it: evenly stepped, without the hand's tremor.
func _steps(path: Array) -> void:
	var raw: Array = path.map(func(p: Array) -> Vector3: return Vector3(p[0]-area.position.x+0.5,p[1]-area.position.y+0.5,clampf(p[2],0.0,1.0)))
	for turn: int in 2:
		if raw.size() < 5: break
		var soft: Array = raw.duplicate()
		for i: int in range(1,raw.size()-1): soft[i] = (raw[i-1]+raw[i]*2.0+raw[i+1])/4.0
		raw = soft
	var points: Array = [raw[0]]
	for i: int in range(1,raw.size()):
		var gone := Vector2(raw[i].x-raw[i-1].x,raw[i].y-raw[i-1].y).length()
		for n: int in range(1,maxi(1,ceili(gone))+1): points.append(raw[i-1].lerp(raw[i],n/maxf(1.0,ceilf(gone))))
	far = points.size()-1.0
	for i: int in points.size():
		var a: Vector3 = points[maxi(0,i-3)]
		var b: Vector3 = points[mini(points.size()-1,i+3)]
		var way := Vector2(b.x-a.x,b.y-a.y)
		line.append([Vector2(points[i].x,points[i].y),points[i].z,i/maxf(1.0,far),way.normalized() if way.length() > 0.01 else Vector2.RIGHT,_ramp("width",i/maxf(1.0,far))])


func _finish(recipe: Dictionary, extent_: Vector2i) -> Dictionary:
	var low := Vector2i(1 << 20,1 << 20)
	var high := Vector2i(-1,-1)
	for id: String in layers:
		var mine: PackedInt32Array = layers[id]
		for from: int in touched(mine): for i: int in range(from,mini(from+STRETCH,mine.size())):
			if mine[i] < 0: continue
			low = low.min(Vector2i(i%size.x,i/size.x))
			high = high.max(Vector2i(i%size.x,i/size.x))
	if high.x < 0: return {"error":{"dress":"Nothing here to hold on to.","tone":"Nothing here that this changes.","open":"Nothing here to open."}.get(KINDS[recipe.brush][2],"No room here.")}
	var box := Rect2i(low,high-low+Vector2i.ONE)
	var asset := Assembly.fresh(KINDS[recipe.brush][0],box.size)
	for id: String in layers:
		var drawn := PackedInt32Array()
		var open := PackedInt32Array()
		drawn.resize(box.get_area())
		open.resize(box.get_area())
		for y: int in box.size.y:
			for x: int in box.size.x:
				var v: int = layers[id][(y+low.y)*size.x+x+low.x]
				if v > 0: drawn[y*box.size.x+x] = v
				elif v == 0: open[y*box.size.x+x] = 1
		var rows: Array = Foundry.pack(drawn,box.size)
		var gaps: Array = Foundry.pack(open,box.size).map(func(r: Array) -> Array: return r.slice(0,4)) if open.count(1) else []
		var to: String = recipe.plane if recipe.has("plane") and not rows.is_empty() else id
		if to == "play": if not rows.is_empty() or not gaps.is_empty() or id == "play": asset.play = {"cells":rows,"carve":gaps}
		if to != "play" and not rows.is_empty(): asset.rear[to] = {"cells":rows,"carve":[],"depth":FAR[to],"opacity":1.0}
	asset.category = KINDS[recipe.brush][1]
	asset.tags = ["brush",recipe.brush]
	asset.origin = [box.size.x/2,box.size.y/2]
	asset.provenance = {"map":"Drawn with "+KINDS[recipe.brush][0],"seed":int(recipe.seed)}
	asset.recipe = recipe.duplicate(true)
	asset.recipe.erase("frame")
	asset.recipe.version = 2 if recipe.has("curves") or recipe.has("joint") or recipe.get("also",[]).any(func(r: Dictionary) -> bool: return r.has("curves")) else 1
	for key: String in ["at","size","off","laid","under"]: asset.recipe.erase(key)
	if stance.is_empty():
		var whole: Vector2i = extent_
		asset.recipe.map = [whole.x,whole.y]
	if KINDS[recipe.brush][2] in ["tone","open"]:
		# It owns no cells, so it keeps what it changed and what was there. See marks.gd.
		asset.recipe.merge({"at":[area.position.x+low.x,area.position.y+low.y],"size":[box.size.x,box.size.y],"laid":{},"under":{}})
		for id: String in layers:
			var laid_ := PackedInt32Array()
			var under := PackedInt32Array()
			for y: int in range(low.y,high.y+1): laid_.append_array(layers[id].slice(y*size.x+low.x,y*size.x+high.x+1))
			if laid_.count(-1) == laid_.size(): continue
			under.resize(laid_.size())
			for i: int in laid_.size(): under[i] = -1 if laid_[i] < 0 else _there(id,(low.y+i/box.size.x)*size.x+low.x+i%box.size.x)
			for pair: Array in [["laid",laid_],["under",under]]: asset.recipe[pair[0]][id] = Marshalls.raw_to_base64(pair[1].to_byte_array().compress(FileAccess.COMPRESSION_DEFLATE))
	_join(asset,recipe,box)
	var why := Assembly.problem(asset)
	return {"error":why} if not why.is_empty() else {"asset":Assembly.canonical(asset),"at":area.position+low}


# What a drawn run is to others: its open ends, and what holds it up.
func _join(asset: Dictionary, recipe: Dictionary, box: Rect2i) -> void:
	for n: int in zones.size():
		var cut: Rect2i = zones[n].intersection(box)
		if not cut.has_area() or asset.structures.regions.size() >= 64: continue
		asset.structures.regions.append({"id":"strap %d" % (n+1),"box":[cut.position.x-box.position.x,cut.position.y-box.position.y,cut.size.x,cut.size.y],"fixed":true})
	for n: int in ends.size():
		var tip: Vector2 = ends[n][0]-Vector2(box.position)
		var axis: Vector2 = ends[n][1]
		var facing: String = Assembly.FACINGS[[Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT,Vector2.UP].find(axis)]
		var bore := maxi(2,roundi(float(at.width)*ends[n][2]/2.0)*2)
		# The middle is the line between two cells. A socket names the nearer one.
		var spot := Vector2i((tip+axis*0.5).floor())-(Vector2i.DOWN if axis.x != 0.0 else Vector2i.RIGHT)
		if axis.x < 0.0 or axis.y < 0.0: spot -= Vector2i(axis)
		if axis.x > 0.0 or axis.y > 0.0: spot -= Vector2i(axis)
		if not Rect2i(Vector2i.ZERO,box.size).has_point(spot): continue
		var family := "root passage" if recipe.brush == "passage" and bore == 44 else "main" if recipe.brush == "pipe" and bore == 12 else "%s %d" % [recipe.brush,bore]
		asset.sockets.append({"id":"end %d" % (n+1),"at":[spot.x,spot.y],"facing":facing,"kind":"pipe","family":family,"span":bore,"stock":"any"})


# ---- wood ------------------------------------------------------------------------------------

func _bark(v: float, along: float, free: float) -> int:
	# Strands that cross over each other as they go. Dark between them, and a few worn pale.
	var lane := v*3.6+sin(along*0.07+free)*0.8+_rough(along,free*40.0,40.0)*0.7
	var inside := fposmod(lane,1.0)
	if v > 0.86 or inside < 0.22: return TAR
	if inside > 0.74 and _rough(along,floorf(lane)*31.0+free,26.0) > 0.35: return SILVER
	return BARK


## One limb through points of [place, half width].
func _limb(points: Array, layer: String, free: float) -> void:
	var along := 0.0
	for i: int in range(1,points.size()):
		var a: Vector2 = points[i-1][0]
		var b: Vector2 = points[i][0]
		var long := a.distance_to(b)
		if long < 0.01: continue
		var way := (b-a)/long
		var half: float = maxf(points[i-1][1],points[i][1])
		for y: int in range(floori(minf(a.y,b.y)-half-1),ceili(maxf(a.y,b.y)+half)+1):
			for x: int in range(floori(minf(a.x,b.x)-half-1),ceili(maxf(a.x,b.x)+half)+1):
				var p := Vector2(x+0.5,y+0.5)
				var t := clampf((p-a).dot(way)/long,0.0,1.0)
				var wide: float = lerpf(points[i-1][1],points[i][1],t)
				var off := p-(a+way*long*t)
				if off.length() > wide: continue
				var side := way.cross(off)/maxf(wide,0.5)
				# The side that faces the sky is the near one in every direction a limb may run.
				if way.x < 0.0 or (absf(way.x) < 0.01 and way.y < 0.0): side = -side
				_put(layer,x,y,_bark(side*0.5+0.5,along+t*long,free) if wide > 1.2 else BARK if (x+y)%5 else TAR)
		along += long


func _wander(from: Vector2, way: Vector2, long: float, wide: float, thin: float, free: float) -> Array:
	var out := [[from,wide]]
	var p := from
	var turn := way.angle()
	var steps := maxi(2,int(long/5.0))
	for i: int in steps:
		turn += _rough(free*50.0+i*9.0,free*17.0,30.0)*0.42*float(at.vary)+deg_to_rad(float(at.get("lean",0.0)))*0.04
		# Wood that grows down seeks down, and follows the ground rather than boring through it.
		turn += angle_difference(turn,PI*0.5)*0.03
		p += Vector2.from_angle(turn)*5.0
		if _solid(int(p.x),int(p.y)) and not _solid(int(p.x),int(p.y)-6): p.y -= 2.0
		var t := (i+1.0)/steps
		out.append([p,maxf(0.5,lerpf(wide,thin,pow(t,1.25))*(1.0+_rough(free*90.0+i*6.0,3.0,20.0)*0.22*float(at.vary)))])
	return out


func _roots() -> void:
	var half := float(at.width)*0.5
	var main := []
	for i: int in range(0,line.size(),4):
		var row: Array = line[i]
		var swell := 1.0+_rough(i,11.0,60.0)*0.3*_v("vary",row[2])
		var side: Vector2 = row[3].orthogonal()
		main.append([_hugged(row[0],half)+side*_rough(i,70.0,90.0)*half*0.9*float(at.vary),maxf(0.7,half*lerpf(1.0,float(at.taper),row[2])*swell*lerpf(0.35,1.0,row[1])*float(row[4])*(_collar(i,half) if not joints.is_empty() else 1.0))])
	# Wood does not turn a corner in one step.
	if float(at.get("hug",0.0)) > 0.0:
		for turn: int in 5:
			var soft := main.map(func(m: Array) -> Vector2: return m[0]) as Array
			for i: int in range(1,main.size()-1): main[i][0] = (soft[i-1]+soft[i]*2.0+soft[i+1])/4.0
	# Branches first, so the limb they leave lies over them.
	var n := 0
	var next := 20.0+dice.randf()*20.0
	for i: int in range(1,main.size()-1):
		if i*4.0 < next: continue
		next = i*4.0+lerpf(110.0,26.0,_v("branch",float(i)/main.size()))*dice.randf_range(0.7,1.35)
		if float(at.branch) <= 0.0: break
		if curves.has("branch") and _v("branch",float(i)/main.size()) < 0.02: continue
		n += 1
		var way: Vector2 = (main[i+1][0]-main[i][0]).normalized()
		var side := 1.0 if dice.randf() < 0.62 else -1.0
		if way.x < 0.0: side = -side
		var wide: float = main[i][1]*dice.randf_range(0.34,0.6)
		var long := _v("long",float(i)/main.size())*dice.randf_range(0.5,1.25)*lerpf(1.0,0.6,float(i)/main.size())
		if main.size()-i > 24 and dice.randf() < 0.32:
			# It leaves and comes back, and something can be seen between.
			var back := mini(main.size()-2,i+int(dice.randf_range(12,24)))
			var bow: float = dice.randf_range(0.8,1.6)*(half+10.0)*side
			var loop := []
			for k: int in 15:
				var t := k/14.0
				var on: int = roundi(lerpf(i,back,t))
				loop.append([main[on][0]+way.orthogonal()*sin(t*PI)*bow,wide*(1.0-0.25*sin(t*PI))])
			_limb(loop,"play",n*3.7)
			continue
		var twig := _wander(main[i][0],way.rotated(side*dice.randf_range(0.5,1.0)),long,wide,0.5,n*5.3)
		if twig.size() > 6 and dice.randf() < 0.7:
			var k := int(twig.size()*dice.randf_range(0.35,0.6))
			_limb(_wander(twig[k][0],way.rotated(side*dice.randf_range(-0.2,1.5)),long*0.5,twig[k][1]*0.7,0.5,n*8.1),"play",n*6.0)
		_limb(twig,"play",n*2.9)
	if float(at.get("braid",0.0)) <= 0.0: _limb(main,"play",1.0); return
	# Several strands that wind about each other. Between them one sees through.
	var strands := 2+int(float(at.braid)*3.0)
	for pass_: int in 2:
		for k: int in strands:
			var out := []
			for i: int in main.size():
				var turn := i*4.0/maxf(18.0,half*3.2)+TAU*k/strands+_rough(i*3.0,k*80.0,60.0)*0.8
				# The near half of each turn is drawn last.
				if (cos(turn) > -0.15) != (pass_ == 1):
					if out.size() > 1: _limb(out,"play",k*5.1+1.0)
					out = []
					continue
				var way: Vector2 = (main[mini(main.size()-1,i+1)][0]-main[maxi(0,i-1)][0]).normalized()
				out.append([main[i][0]+way.orthogonal()*sin(turn)*main[i][1]*lerpf(0.5,1.15,float(at.braid)),maxf(0.6,main[i][1]*lerpf(0.72,0.42,float(at.braid)))])
			if out.size() > 1: _limb(out,"play",k*5.1+1.0)


# Towards the nearest ground within reach, by as much as the recipe says, and lying on it.
func _hugged(p: Vector2, half: float) -> Vector2:
	var much := float(at.get("hug",0.0))
	if much <= 0.0: return p
	var best := Vector2.INF
	for way: Vector2i in [Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP]:
		var got: Variant = _surface(p,way,72)
		if got == null: continue
		var on := Vector2(got)+Vector2(0.5,0.5)-Vector2(way)*half*0.45
		if best == Vector2.INF or on.distance_to(p) < best.distance_to(p): best = on
	return p if best == Vector2.INF else p.lerp(best,much*(1.0-smoothstep(28.0,70.0,best.distance_to(p))))


func _arch() -> void:
	var a: Vector2 = line[0][0]
	var b: Vector2 = line[-1][0]
	# Feet on the ground, when there is any under them.
	for side: int in 2:
		var p: Vector2 = [a,b][side]
		var foot: Variant = _surface(p,Vector2i.DOWN,REACH)
		if foot != null: p.y = foot.y+2.0
		if side == 0: a = p
		else: b = p
	var half := float(at.width)*0.5
	var rise := a.distance_to(b)*float(at.bow)
	for strand: int in 3:
		var out := []
		var off := (strand-1)*half*1.15
		for i: int in 41:
			var t := i/40.0
			var p := a.lerp(b,t)+Vector2(0,-rise*pow(sin(t*PI),0.72))
			p += Vector2(_rough(i*4.0,strand*50.0,60.0),_rough(i*4.0,strand*50.0+900.0,60.0))*half*float(at.vary)
			p += Vector2(off*(1.0-sin(t*PI)*0.55),off*sin(t*PI)*0.5)
			var wide := half*_curve("width",t)*(0.72 if strand != 1 else 0.95)*lerpf(float(at.foot),0.75,pow(sin(t*PI),0.6))
			out.append([p,maxf(0.7,wide*(1.0+_rough(i*7.0,strand*9.0,30.0)*0.2*float(at.vary)))])
		_limb(out,"play",strand*4.1+1.0)
	# Toes that run out over the ground.
	for side: int in 2:
		for k: int in 3:
			var from: Vector2 = [a,b][side]+Vector2(dice.randf_range(-half,half),-dice.randf_range(0.0,half))
			_limb(_wander(from,Vector2(-1.0 if side == 0 else 1.0,0.35).rotated(dice.randf_range(-0.3,0.3)),half*dice.randf_range(2.0,4.5),half*0.5,0.5,side*9.0+k),"play",k+side*3.0)


func _curtain() -> void:
	var next := 0.0
	var n := 0
	for row: Array in line:
		if row[2]*far < next: continue
		next = row[2]*far+maxf(1.5,_v("space",row[2])*dice.randf_range(0.3,1.5))
		n += 1
		# Strands come in groves, with real gaps between.
		if _rough(row[2]*far,500.0,90.0)*0.5+0.5 > _v("density",row[2])+dice.randf()*0.25: continue
		var top: Variant = _surface(row[0]+Vector2(dice.randf_range(-3,3),0),Vector2i.UP,REACH)
		if top == null: continue
		var long := _v("long",row[2])*lerpf(1.0,dice.randf_range(0.2,1.3),float(at.vary))*(0.72+0.5*_rough(row[2]*far,900.0,140.0))*lerpf(0.4,1.0,row[1])*float(row[4])
		var wide := _v("thick",row[2])*dice.randf_range(0.35,1.0)
		var phase := dice.randf()*TAU
		for y: int in int(long):
			var t := y/long
			var w := maxf(0.5,wide*(1.0-t*0.85))
			var x: float = top.x+0.5+tan(deg_to_rad(_v("lean",row[2])))*y*0.5+sin(phase+y*0.05)*3.0*t*float(at.vary)+sin(phase*2.0+y*0.16)*0.9
			if _solid(int(x),top.y+y) : break
			for dx: int in range(floori(x-w*0.5),floori(x+w*0.5)+1): _put("scripted",dx,top.y+y,TAR if dx == floori(x-w*0.5) else BARK)
			if (t > 0.86 or sin(phase+y*0.12) > 0.94) and dice.randf() < 0.5: for s: int in [-1,0,1]: _put("scripted",floori(x)+s*dice.randi_range(1,2),top.y+y+dice.randi_range(0,2),[MOSS,LEAF,LEAF,DRY][dice.randi_range(0,3)])


# ---- leaves ----------------------------------------------------------------------------------

func _leaf(p: Vector2, turn: float, long: float, ink: int, rib: int) -> void:
	var way := Vector2.from_angle(turn)
	var wide := maxf(0.9,long*0.24)
	for y: int in range(-ceili(long)-1,ceili(long)+2):
		for x: int in range(-ceili(long)-1,ceili(long)+2):
			var q := Vector2(x,y)
			var t := q.dot(way)/long
			if t < 0.0 or t > 1.0: continue
			var s := absf(way.cross(q))
			if s <= wide*sin(pow(t,0.7)*PI): _put("scripted",int(p.x)+x,int(p.y)+y,rib if s < 0.5 and long > 5.0 else ink)


func _canopy() -> void:
	# A few boughs run through it; leaves hang from them in clusters, and the clusters keep apart.
	for bough: int in 2:
		var out := []
		for i: int in range(0,line.size(),6):
			var row: Array = line[i]
			out.append([row[0]+row[3].orthogonal()*(_rough(i,bough*300.0,80.0)*0.45)*float(at.width),maxf(0.6,lerpf(2.6,0.7,row[2]))])
		if out.size() > 1: _limb(out,"scripted",bough*3.0)
	var half := float(at.width)*0.5
	var count := int(far/maxf(4.0,half*0.34))+2
	for n: int in count:
		var row: Array = line[clampi(int((n+dice.randf_range(-0.4,0.4))/count*line.size()),0,line.size()-1)]
		if dice.randf() > _v("density",row[2])+0.25: continue
		var reach := half*lerpf(0.5,dice.randf_range(0.2,1.0),float(at.vary))*lerpf(0.4,1.0,row[1])*float(row[4])
		var middle: Vector2 = row[0]+Vector2(dice.randf_range(-half,half)*0.5,dice.randf_range(-0.55,0.75)*half)
		var leaves := int(reach*2.1*_v("density",row[2]))+3
		var tone: int = [LEAF,LEAF,MOSS,BLOOM][0 if _rough(middle.x,middle.y,70.0) < 0.25 else dice.randi_range(1,3)]
		for k: int in leaves:
			var a := dice.randf()*TAU
			var p := middle+Vector2(cos(a),sin(a)*0.62)*reach*sqrt(dice.randf())
			if _solid(int(p.x),int(p.y)): continue
			var droop := PI*0.5+(p.x-middle.x)/maxf(reach,1.0)*-1.05+dice.randf_range(-0.5,0.5)+deg_to_rad(_v("lean",row[2]))
			var high := clampf((middle.y-p.y)/maxf(reach*0.62,1.0)*0.5+0.5,0.0,1.0)
			var front := float(k)/leaves
			var ink: int = MOSS if front < 0.42 else tone if front < 0.9 or high < 0.55 else BLOOM if dice.randf() < 0.45 else LEAF
			if float(at.get("sun",0.0)) > 0.0: ink = [MOSS,MOSS,LEAF,LEAF,BLOOM][clampi(int((high*0.75+_rough(p.x,p.y,26.0)*0.22+front*0.3)*5.0),0,4)] if dice.randf() < float(at.sun) else ink
			_leaf(p,droop,_v("leaf",row[2])*dice.randf_range(0.6,1.25)*(1.1 if front < 0.42 else 0.9),ink,LEAF if ink == MOSS else MOSS)


func _moss() -> void:
	var half := float(at.width)*0.5
	var seen := {}
	for row: Array in line:
		for side: int in [0,-1,1]:
			var x: int = int(row[0].x)+roundi(side*half*dice.randf())
			if seen.has(x): continue
			seen[x] = true
			var foot: Variant = _surface(Vector2(x+0.5,row[0].y),Vector2i.DOWN,int(half)+24)
			if foot == null: continue
			var thick := _rough(x,foot.y,34.0)*0.5+0.5-(1.0-_v("density",row[2]))
			if thick <= 0.0: continue
			var tall := clampi(roundi(_v("tall",row[2])*thick*2.0*lerpf(1.0,dice.randf_range(0.5,1.4),float(at.vary))),1,int(at.tall))
			for y: int in tall: if not _solid(x,foot.y-y): _put("scripted",x,foot.y-y,MOSS if y < tall-1 or tall == 1 else LEAF if dice.randf() < 0.85 else BLOOM)
			# It hangs a little over an edge.
			for way: int in [-1,1]:
				if _solid(x+way,foot.y+1): continue
				for y: int in range(1,1+dice.randi_range(1,int(at.tall)+2)): if not _solid(x+way,foot.y+y): _put("scripted",x+way,foot.y+y,MOSS)


func _ferns() -> void:
	var next := 0.0
	for row: Array in line:
		if row[2]*far < next: continue
		next = row[2]*far+maxf(2.0,_v("space",row[2]))*dice.randf_range(0.5,1.6)
		if dice.randf() > _v("density",row[2])+0.2: continue
		var foot: Variant = _surface(row[0],Vector2i.DOWN,REACH/2)
		if foot == null: continue
		# Nothing overhead, nothing here. The closer the roof, the better it grows.
		var roof := -1
		for y: int in range(1,int(at.roof)): if foot.y-y >= 0 and _solid(foot.x,foot.y-y): roof = y; break
		if roof < 6: continue
		var tall := minf(_v("tall",row[2])*lerpf(1.0,dice.randf_range(0.45,1.2),float(at.vary))*(1.15-float(roof)/float(at.roof)*0.6),roof*0.8)*lerpf(0.4,1.0,row[1])*float(row[4])
		var fronds := dice.randi_range(4,7)
		for f: int in fronds:
			var lean := lerpf(-1.15,1.15,(f+dice.randf_range(0.2,0.8))/fronds)+deg_to_rad(_v("lean",row[2]))
			var long := tall*dice.randf_range(0.75,1.1)
			var ink: int = [MOSS,LEAF,LEAF,LEAF,BLOOM][dice.randi_range(0,4)] if f%3 == 0 else LEAF
			for s: int in int(long):
				var t := s/long
				var bend := lean*(0.35+t*1.05)
				var p := Vector2(foot.x+0.5+sin(bend)*s*0.9,foot.y+0.5-cos(bend)*s*0.92)
				if _solid(int(p.x),int(p.y)): break
				_put("scripted",int(p.x),int(p.y),TAR if t < 0.25 else MOSS)
				if s%3 != 0 or t < 0.15: continue
				var leaf := (1.0-t)*long*0.28*sin(minf(1.0,t*4.0)*PI*0.5)+1.0
				for way: int in [-1,1]:
					for k: int in range(1,ceili(leaf)+1):
						var q := p+Vector2(cos(bend)*way*k,sin(bend)*way*k+k*0.45)
						if not _solid(int(q.x),int(q.y)): _put("scripted",int(q.x),int(q.y),ink)


# ---- stone and earth -------------------------------------------------------------------------

func _rocks() -> void:
	var next := 0.0
	var half := float(at.width)*0.5
	while next <= far:
		var row: Array = line[mini(line.size()-1,int(next))]
		next += maxf(3.0,_v("space",row[2]))*dice.randf_range(0.6,1.5)
		var foot: Variant = _surface(row[0]+Vector2(0,dice.randf_range(-4,4)),Vector2i.DOWN,REACH)
		var r := half*lerpf(1.0,dice.randf_range(0.3,1.25),float(at.vary))*lerpf(0.4,1.0,row[1])*float(row[4])
		var middle: Vector2 = Vector2(foot.x,foot.y+1.0-r*dice.randf_range(0.25,0.6)) if foot != null else row[0]
		var sides := dice.randi_range(5,8)
		var shape := PackedVector2Array()
		var spin := dice.randf()*TAU
		for k: int in sides:
			var a := spin+TAU*(k+dice.randf_range(-0.28,0.28))/sides
			shape.append(middle+Vector2(cos(a),sin(a)*dice.randf_range(0.6,0.85))*r*dice.randf_range(0.78,1.12))
		# Planes of light and dark from one struck point, as stone breaks.
		var struck := middle+Vector2(dice.randf_range(-0.3,0.3),dice.randf_range(-0.35,0.05))*r
		var cracks := []
		if dice.randf() < _v("crack",row[2]):
			for k: int in dice.randi_range(1,2):
				var a := dice.randf()*TAU
				var path := PackedVector2Array([struck+Vector2.from_angle(a)*r*1.2])
				for j: int in 7: path.append(struck+Vector2.from_angle(a)*r*(1.2-j*0.38)+Vector2.from_angle(a+PI*0.5)*dice.randf_range(-0.14,0.14)*r)
				cracks.append(path)
		for y: int in range(floori(middle.y-r*1.2),ceili(middle.y+r*1.2)):
			for x: int in range(floori(middle.x-r*1.2),ceili(middle.x+r*1.2)):
				var p := Vector2(x+0.5,y+0.5)
				if not Geometry2D.is_point_in_polygon(p,shape) or _solid(x,y): continue
				var open := false
				for path: PackedVector2Array in cracks:
					for j: int in range(1,path.size()): if Geometry2D.get_closest_point_to_segment(p,path[j-1],path[j]).distance_to(p) < 0.75: open = true; break
				if open: layers.play[y*size.x+x] = -1; continue
				var way := (p-struck).angle()
				var plane := 0
				for k: int in sides: if Geometry2D.point_is_inside_triangle(p,struck,shape[k],shape[(k+1)%sides]): plane = k
				var out := ((shape[plane]+shape[(plane+1)%sides])*0.5-struck).normalized()
				var lit := out.dot(Vector2(-0.35,-0.94))
				_put("play",x,y,FACET if lit > 0.05 else ROCK if lit < -0.45 or way > 0.0 else FACET)
				if lit > 0.4 and Geometry2D.get_closest_point_to_segment(p,shape[plane],shape[(plane+1)%sides]).distance_to(p) < 1.3: _put("play",x,y,CUT if dice.randf() < 0.75 else MOSS)


func _sediment() -> void:
	# A heap as high as the stroke is above its ground, and no steeper than it would lie.
	var tops := {}
	var feet := {}
	var limit := tan(deg_to_rad(float(at.steep)))
	for row: Array in line:
		var x := int(row[0].x)
		if tops.has(x): continue
		var foot: Variant = _surface(row[0],Vector2i.DOWN,REACH)
		if foot == null: continue
		feet[x] = foot.y+1
		tops[x] = maxf(foot.y+1-float(at.width)*lerpf(0.4,1.0,row[1])*float(row[4]),row[0].y-float(at.width)*0.5)+_rough(x,40.0,60.0)*3.0*float(at.vary)
	if tops.is_empty(): return
	var keys := tops.keys()
	keys.sort()
	# Out at both ends until the slope meets the ground.
	for way: int in [-1,1]:
		var x: int = keys[0] if way < 0 else keys[-1]
		var top: float = tops[x]
		var y: int = feet[x]
		for i: int in int(float(at.width)/maxf(limit,0.08))+4:
			x += way
			top += limit*(0.75+0.5*(_rough(x,90.0,24.0)*0.5+0.5))
			var foot: Variant = _surface(Vector2(x+0.5,minf(top,y)),Vector2i.DOWN,int(at.width)+48)
			if foot == null or top > foot.y: break
			y = foot.y+1
			feet[x] = y
			tops[x] = top
	keys = tops.keys()
	keys.sort()
	for turn: int in 2:
		for i: int in range(1,keys.size()): tops[keys[i]] = maxf(tops[keys[i]],tops[keys[i-1]]-limit)
		for i: int in range(keys.size()-2,-1,-1): tops[keys[i]] = maxf(tops[keys[i]],tops[keys[i+1]]-limit)
	var bed := float(at.beds)
	for x: int in keys:
		for y: int in range(floori(tops[x]),feet[x]):
			if _solid(x,y): continue
			var depth: float = y-tops[x]
			var lie: float = (y+_rough(x,7.0,110.0)*9.0*float(at.vary)+_rough(x,y*0.3,24.0)*1.5)/bed
			var which := posmod(floori(lie),5)
			var value: int = [EARTH,LOAM,EARTH,109,LOAM][which]
			if depth < 1.5 and _rough(x,200.0,26.0) > 0.1: value = MOSS
			elif _rough(x*2.0,y*2.0,9.0) > 0.78: value = ROCK
			_put("play",x,y,value)


## Changes the finish of what is there, never the stock. Rock and wood have faces of their own.
const VEIN := {40:[18,16],46:[11,37],58:[39,101],38:[],49:[53],57:[9,50],83:[56],109:[57,36],97:[23,24],62:[40,6],63:[20,124]}

func _veins() -> void:
	var half := float(at.width)*0.5
	var mark := {}
	var n := 0
	var offs := maxi(1,int(float(at.width)/float(at.space)))
	for lane: int in range(-offs/2,offs/2+1):
		n += 1
		var go := dice.randf_range(0.0,0.3)
		var stop := dice.randf_range(0.65,1.0)
		for row: Array in line:
			if row[2] < go or row[2] > stop: continue
			var side: Vector2 = row[3].rotated(deg_to_rad(_v("lean",row[2]))).orthogonal()
			var p: Vector2 = row[0]+side*(lane*float(at.space)+_rough(row[2]*far,n*140.0,46.0)*half*0.5*float(at.vary))
			var wide := _v("thick",row[2])*0.5*(0.55+0.6*absf(_rough(row[2]*far,n*60.0,30.0)))*smoothstep(0.0,0.12,minf(row[2]-go,stop-row[2])+0.01)
			for y: int in range(floori(p.y-wide),ceili(p.y+wide)+1): for x: int in range(floori(p.x-wide),ceili(p.x+wide)+1): if Vector2(x+0.5,y+0.5).distance_to(p) <= wide+0.4: mark[Vector2i(x,y)] = n
			# Now and then a thread leaves it.
			if dice.randf() < 0.02:
				var q := p
				var a: float = row[3].angle()+dice.randf_range(0.5,1.1)*(1 if dice.randf() < 0.5 else -1)
				for i: int in dice.randi_range(8,26):
					q += Vector2.from_angle(a+_rough(i*5.0,n*9.0,20.0)*0.6)
					mark[Vector2i(q.floor())] = n
	for c: Vector2i in mark: _tone(c,VEIN,mark[c])


func _tone(c: Vector2i, table: Dictionary, which: int) -> void:
	if c.x < 0 or c.y < 0 or c.x >= size.x or c.y >= size.y: return
	var i := c.y*size.x+c.x
	# What is in front is what is seen.
	for id: String in ["play","scripted"]:
		var was := _there(id,i)
		if was == 0: continue
		var looks: Array = table.get(was & 65535,[])
		if looks.is_empty(): return
		var now: int = (was & 65535) | int(looks[which%looks.size()]) << 16
		if now == was and looks.size() > 1: now = (was & 65535) | int(looks[(which+1)%looks.size()]) << 16
		if now != was: _put(id,c.x,c.y,now)
		return


# ---- steel and brick -------------------------------------------------------------------------

func _cladding() -> void:
	# A grid that does not follow the hand: sheets were hung level.
	var half := float(at.width)*0.5
	var wide := int(at.space)
	var tall := maxi(16,int(float(at.width)*0.5))
	var done := {}
	for row: Array in line:
		for off: float in [-0.5,-0.25,0.0,0.25,0.5]:
			var p: Vector2 = row[0]+row[3].orthogonal()*off*float(at.width)
			var tile := Vector2i((p+Vector2(area.position)).floor())
			tile = Vector2i(floori(float(tile.x)/wide),floori(float(tile.y)/tall))
			done[tile] = row[2]
	for tile: Vector2i in done:
		var fate := RandomNumberGenerator.new()
		fate.seed = hash([tile,dice.seed])
		if fate.randf() > float(at.density)*_curve("density",done[tile]): continue
		var from := Vector2i(tile.x*wide,tile.y*tall)-area.position
		var old := fate.randf() < _v("rust",done[tile])
		var short := fate.randi_range(3,tall/2) if fate.randf() < 0.16 else 0
		for y: int in tall-short:
			for x: int in wide-1:
				var value := MATTE
				var rib := posmod(x,8)
				if y == 0: value = SCORED
				elif y >= tall-short-2: value = GREASE
				elif rib < 4: value = RUSTED if old and y > tall*0.45+_rough(x+from.x,tile.y*50.0,14.0)*tall*0.4 else SHEET
				elif rib == 4: value = PALE if y%tall < 3 else SCORED
				if y in [2,tall-short-4] and rib == 2: value = PALE
				_put("scripted",from.x+x,from.y+y,value)


func _ribs() -> void:
	var half := float(at.width)*0.5
	var thick := float(at.thick)
	var spine := []
	for i: int in range(0,line.size(),3): spine.append([line[i][0],thick*0.5])
	var next := float(at.space)*0.5
	while next < far or next == float(at.space)*0.5:
		var row: Array = line[mini(line.size()-1,int(next))]
		next += float(at.space)
		if curves.has("thick"): thick = maxf(1.0,_v("thick",row[2]))
		var side: Vector2 = row[3].orthogonal()
		var reach := half*lerpf(1.0,float(at.taper),absf(row[2]*2.0-1.0))*lerpf(0.5,1.0,row[1])*float(row[4])
		for y: int in range(floori(row[0].y-reach-thick),ceili(row[0].y+reach+thick)):
			for x: int in range(floori(row[0].x-reach-thick),ceili(row[0].x+reach+thick)):
				var q: Vector2 = Vector2(x+0.5,y+0.5)-row[0]
				var a := absf(q.dot(side))
				var b := absf(q.dot(row[3]))
				if a > reach or b > thick*0.5+(2.5 if a > reach-3.0 else 0.0) or _solid(x,y): continue
				var value := OXIDE
				if b > thick*0.5-1.0: value = SCORED if q.dot(row[3]) < 0.0 else GREASE
				if a > reach-3.0: value = STUDS
				# Holes that lighten it, all the way through.
				if thick >= 5.0 and b < thick*0.5-1.5 and a < reach-7.0 and fposmod(a,10.0) < 4.5 and a > thick: continue
				_put("play",x,y,value)
	thick = float(at.thick)
	for i: int in range(1,spine.size()):
		var a: Vector2 = spine[i-1][0]
		var b: Vector2 = spine[i][0]
		for y: int in range(floori(minf(a.y,b.y)-thick),ceili(maxf(a.y,b.y)+thick)):
			for x: int in range(floori(minf(a.x,b.x)-thick),ceili(maxf(a.x,b.x)+thick)):
				var p := Vector2(x+0.5,y+0.5)
				var q: Vector2 = Geometry2D.get_closest_point_to_segment(p,a,b)
				if q.distance_to(p) > thick*0.5 or _solid(x,y): continue
				_put("play",x,y,PALE if p.y < q.y-thick*0.5+1.2 else GREASE if p.y > q.y+thick*0.5-1.2 else MATTE)


func _cables() -> void:
	var lanes := int(at.lines)
	var inks := [CABLE,CABLE,AMBER,69 | 48 << 16,CABLE,GREASE,CABLE,AMBER]
	var step := maxf(8.0,float(at.space))
	for lane: int in lanes:
		var loose := lerpf(1.0,dice.randf_range(0.5,1.7),float(at.vary))
		var was := Vector2.INF
		for row: Array in line:
			var along: float = row[2]*far
			var hang := sin(fposmod(along,step)/step*PI)
			var p: Vector2 = row[0]+row[3].orthogonal()*((lane-(lanes-1)*0.5)*3.0)*(1.0-hang*0.25)+Vector2(0,hang*_v("sag",row[2])*loose*absf(row[3].x))
			if was != Vector2.INF:
				for i: int in ceili(p.distance_to(was))+1:
					var q: Vector2 = was.move_toward(p,i).floor()
					_put("scripted",int(q.x),int(q.y),inks[lane])
					_put("scripted",int(q.x),int(q.y)+1,GREASE if inks[lane] != GREASE else TAR)
			was = p
	var next := 0.0
	while next <= far+0.5:
		var row: Array = line[mini(line.size()-1,int(next))]
		next += step
		var side: Vector2 = row[3].orthogonal()
		for a: int in range(-ceili(lanes*1.5)-2,ceili(lanes*1.5)+3): for b: int in range(-2,3):
			var q: Vector2 = row[0]+side*a+row[3]*b
			_put("scripted",int(q.x),int(q.y),PALE if b == -2 else STUDS if absi(a) > lanes*1.5 else SCORED)


func _plates() -> void:
	var half := float(at.width)*0.5
	var wide := float(at.space)
	_band(half,func(p: Vector2, off: float, along: float, row: Array) -> int:
		var rust := _v("rust",row[2])
		var cell := fposmod(along,wide)
		var edge := half-absf(off)
		if cell < 1.0 or edge < 1.0: return GREASE if off > 0.0 or cell < 1.0 else PALE
		if edge < 4.0 and edge >= 2.0 and fposmod(along-3.0,6.0) < 2.0: return PALE
		if (cell < 5.0 and cell >= 3.0) and fposmod(off+half-3.0,6.0) < 2.0: return PALE
		if edge < 5.0 or cell < 6.0: return STUDS
		var old := _rough(p.x,p.y,30.0)*0.5+0.5+off/half*0.22
		return OXIDE if old > 1.05-rust else BURNT if old > 0.9-rust else [MATTE,TEAL,MATTE][posmod(floori(along/wide),3)])


# Everything within `half` of the stroke, asked once. Solid ground is left out.
func _band(half: float, ink: Callable, over := false) -> void:
	var best := {}
	for i: int in line.size():
		var row: Array = line[i]
		var wide := half*lerpf(0.45,1.0,row[1])*float(row[4])
		var side: Vector2 = row[3].orthogonal()
		for k: int in range(-ceili(wide*1.5),ceili(wide*1.5)+1):
			var q: Vector2 = row[0]+side*k/1.5
			if absf(k/1.5) > wide: continue
			for dx: int in [0,1]:
				var c := Vector2i(floori(q.x)+dx,floori(q.y))
				var d := absf(k/1.5)
				if not best.has(c) or best[c][0] > d: best[c] = [d,i]
	for c: Vector2i in best:
		if c.x < 0 or c.y < 0 or c.x >= size.x or c.y >= size.y or (_solid(c.x,c.y) and not over): continue
		var row: Array = line[best[c][1]]
		var p := Vector2(c)+Vector2(0.5,0.5)
		var off: float = row[3].cross(p-row[0])
		if absf(off) > half*lerpf(0.45,1.0,row[1])*float(row[4]): continue
		var value: int = ink.call(p,off,row[2]*far+(p-row[0]).dot(row[3]),row)
		if value >= 0: _put("play",c.x,c.y,value)


func _masonry() -> void:
	var half := float(at.width)*0.5
	var torn := float(at.torn)
	_band(half*1.15,func(p: Vector2, off: float, along: float, row: Array) -> int:
		# Courses are level in the world, so two strokes of the same wall are one wall.
		var w := p+Vector2(area.position)
		var course := floori(w.y/6.0)
		var brick := floori((w.x+(7.0 if course%2 else 0.0))/14.0)
		# A brick is there or not as a whole.
		var middle := (brick+0.5)*14.0-(7.0 if course%2 else 0.0)-w.x
		var edge := minf(half-absf(off),minf(along+middle,far-along-middle))
		if edge < torn*_ramp("torn",row[2])*half*0.7*(noise.get_noise_2d(brick*37.0,course*53.0)*0.9+0.55): return -1
		var x := fposmod(w.x+(7.0 if course%2 else 0.0),14.0)
		var y := fposmod(w.y,6.0)
		if y < 1.0 or x < 1.0: return GRIME
		var tone := noise.get_noise_2d(brick*91.0+5.0,course*17.0)
		return SOAKED if tone > 0.3 else SOOT if tone < -0.32 else FLEMISH)
	# Bars stand out of the break.
	if float(at.bars) <= 0.0: return
	for end: int in 2:
		var row: Array = line[0] if end == 0 else line[-1]
		var way: Vector2 = -row[3] if end == 0 else row[3]
		for k: int in range(-int(half/7.0),int(half/7.0)+1):
			if dice.randf() > float(at.bars): continue
			_bar(row[0]+row[3].orthogonal()*(k*7.0)-way*half*0.5,way,half*dice.randf_range(0.8,1.3))


func _bar(p: Vector2, way: Vector2, long: float) -> void:
	var bend := dice.randf_range(-0.02,0.02)
	for i: int in int(long):
		p += way.rotated(bend*maxf(0.0,i-long*0.5))
		if _solid(int(p.x),int(p.y)) or layers.play[clampi(int(p.y),0,size.y-1)*size.x+clampi(int(p.x),0,size.x-1)] > 0: continue
		_put("play",int(p.x),int(p.y),OXIDE if i%5 else BURNT)
		_put("play",int(p.x),int(p.y)+1,BURNT)


func _cutaway() -> void:
	var half := float(at.width)*0.5
	var rim := {}
	_band(half,func(p: Vector2, off: float, along: float, row: Array) -> int:
		if not _solid(int(p.x),int(p.y)): return -1
		var edge := minf(half-absf(off),minf(along,far-along))
		var bite := _v("torn",row[2])*half*0.55*(_rough(p.x,p.y,18.0)*0.5+0.5)
		if edge < bite: return -1
		if edge < bite+2.0: rim[Vector2i(p)] = true
		return 0,true)
	for c: Vector2i in rim:
		var was := _there("play",c.y*size.x+c.x)
		layers.play[c.y*size.x+c.x] = -1
		_tone(c,WEAR,c.x/3)
		if was == 0: layers.play[c.y*size.x+c.x] = -1
	if float(at.bars) <= 0.0 or rim.is_empty(): return
	var edges := rim.keys()
	edges.sort()
	for i: int in range(0,edges.size(),9):
		if dice.randf() > float(at.bars)*0.5: continue
		var c: Vector2i = edges[i]
		var middle: Vector2 = line[clampi(int((c.x-line[0][0].x)*signf(line[-1][0].x-line[0][0].x+0.01)),0,line.size()-1)][0]
		_bar(Vector2(c),(middle-Vector2(c)).normalized(),half*dice.randf_range(0.2,0.55))


const WEAR := {62:[121,119],63:[124,19],58:[39,117,101],57:[125,8],64:[106],43:[51],40:[17],46:[3,11],53:[48],69:[48],119:[49],114:[46],319:[126],311:[92,93],72:[107],81:[55],38:[],49:[53]}

func _wear() -> void:
	var half := float(at.width)*0.5
	var mark := {}
	for i: int in range(0,line.size(),maxi(2,int(half/5.0))):
		var row: Array = line[i]
		for y: int in range(floori(row[0].y-half),ceili(row[0].y+half)+1):
			for x: int in range(floori(row[0].x-half),ceili(row[0].x+half)+1):
				var c := Vector2i(x,y)
				var d: float = Vector2(x+0.5,y+0.5).distance_to(row[0])/half
				if d > 1.0: continue
				var much := (1.0-pow(d,2.0)*float(at.fall))*lerpf(0.4,1.0,row[1])*float(row[4])*_curve("density",row[2])
				if not mark.has(c) or mark[c] < much: mark[c] = much
	for c: Vector2i in mark:
		if c.x < 0 or c.y < 1 or c.x >= size.x or c.y >= size.y: continue
		var i := c.y*size.x+c.x
		var own := _there("play",i) if _solid(c.x,c.y) else _there("scripted",i)
		if own == 0: continue
		# Water gathers under an edge and under a change of stock.
		var above := _there("play",i-size.x) if _solid(c.x,c.y-1) else _there("scripted",i-size.x)
		var n := _rough(c.x,c.y,22.0)*0.5+0.5+_rough(c.x*3.0,c.y*3.0,16.0)*0.12
		var here: bool = n < float(at.density)*mark[c]*0.62
		if here: _tone(c,WEAR,0 if n < float(at.density)*mark[c]*0.5 else 1)
		if (above & 65535) == (own & 65535) or float(at.runs) < 1.0 or _rough(c.x,c.y*0.1,5.0) < 1.1-float(at.density)*mark[c]: continue
		for k: int in int(float(at.runs)*(0.4+0.8*(_rough(c.x*2.0,7.0,6.0)*0.5+0.5))):
			if c.y+k >= size.y or mark.get(Vector2i(c.x,c.y+k),0.0) <= 0.0: break
			_tone(Vector2i(c.x,c.y+k),WEAR,0)


# ---- runs along any line ---------------------------------------------------------------------

## For every cell within `half` of the line: how far off it is, and where along. The nearest wins.
func _near(half: float) -> Dictionary:
	var best := {}
	for i: int in line.size():
		var row: Array = line[i]
		var wide: float = half*maxf(float(row[4]),0.05)+_v("wall",row[2])+3.0
		# Where the line turns, the cells outside the turn lie between two of its steps.
		var turn: float = line[i-1][3].angle_to(row[3]) if i > 0 else 0.0
		var fans := 1+ceili(absf(turn)*wide*0.9)
		for fan: int in fans:
			var side: Vector2 = row[3].rotated(-turn*fan/fans).orthogonal()
			for k: int in range(-ceili(wide*1.5),ceili(wide*1.5)+1):
				var q: Vector2 = row[0]+side*(k/1.5)
				for dx: int in [0,1]:
					var c := Vector2i(floori(q.x)+dx,floori(q.y))
					if c.x < 0 or c.y < 0 or c.x >= size.x or c.y >= size.y: continue
					var d: float = (Vector2(c)+Vector2(0.5,0.5)).distance_to(row[0])
					if not best.has(c) or best[c][0] > d: best[c] = [d,i]
	return best


# Nothing of a run reaches past the plane of a true end.
func _past(p: Vector2) -> bool:
	for e: Array in ends: if (p-e[0]).dot(e[1]) > 0.0 and (p-e[0]).length() < 120.0: return true
	return false


func _free(t: float) -> float:
	var out := 1.0
	for e: Array in ends: out = minf(out,smoothstep(0.0,16.0,(t if e[0].distance_to(line[0][0]) < 1.0 else 1.0-t)*far))
	return out


func _passage() -> void:
	var half := float(at.width)*0.5
	var wall := float(at.wall)
	var near := _near(half)
	for c: Vector2i in near:
		var row: Array = line[near[c][1]]
		var p := Vector2(c)+Vector2(0.5,0.5)
		if _past(p) or _open_way(p): continue
		var t: float = row[2]
		var along := t*far
		var free := _free(t)*_v("vary",t)*2.0
		if curves.has("wall"): wall = _v("wall",t)
		var off: float = row[3].cross(p-row[0])
		var d: float = near[c][0]
		var bore: float = maxf(2.0,roundi(half*float(row[4])*lerpf(0.5,1.0,row[1])))
		var inner := bore+free*(_rough(along,signf(off)*90.0,34.0)*3.4+_rough(along,signf(off)*300.0,13.0)*1.4)
		var outer := bore+wall-free*absf(_rough(along,signf(off)*170.0,40.0))*wall*0.3
		if d < inner: layers.play[c.y*size.x+c.x] = 0 if not (shut.has("play") and shut.play[c.y*size.x+c.x]) else -1; continue
		if d >= outer: continue
		var value := _bark((d-inner)/maxf(3.0,outer-inner),along,signf(off)*3.0+5.0)
		# Moss where it can lie: under the way, in patches.
		if (p-row[0]).y > d*0.72 and d < inner+2.6 and _rough(c.x,40.0,30.0) > 0.0: value = MOSS
		_put("play",c.x,c.y,value)
	if float(at.bare) <= 0.0: return
	var next := 14.0
	while next < far-14.0:
		var row: Array = line[int(next)]
		next += lerpf(70.0,12.0,float(at.bare))*dice.randf_range(0.5,1.5)
		var top: Vector2 = row[0]-Vector2(0,half*float(row[4]))
		var long: float = half*float(row[4])*dice.randf_range(0.3,1.1)
		var lean := dice.randf_range(-0.25,0.25)
		for y: int in int(long):
			var x := top.x+lean*y+sin(y*0.16+next)*1.6
			for dx: int in (2 if y < long*0.4 else 1): _put("scripted",int(x)+dx,int(top.y)+y-2,BARK if dx == 0 else TAR)


func _pipe() -> void:
	var half := float(at.width)*0.5
	var wall := float(at.wall)
	var step := maxf(16.0,float(at.space))
	var near := _near(half)
	for c: Vector2i in near:
		var row: Array = line[near[c][1]]
		var p := Vector2(c)+Vector2(0.5,0.5)
		if _past(p) or _open_way(p): continue
		var d: float = near[c][0]
		var along: float = row[2]*far
		var bore: float = maxf(1.0,roundi(half*float(row[4])))
		var collar: bool = fposmod(along+step*0.5,step) < 5.0 or along < 3.0 or along > far-3.0
		if d < bore:
			if not (shut.has("play") and shut.play[c.y*size.x+c.x]): layers.play[c.y*size.x+c.x] = 0
			_put("scripted",c.x,c.y,GREASE)
			continue
		if d >= bore+wall+(2.0 if collar else 0.0): continue
		var lit: bool = (p-row[0]).y < 0.0 or ((p-row[0]).x < 0.0 and absf(row[3].y) > 0.8)
		var value := TEAL if d > bore+1.0 else MATTE
		if d >= bore+wall-1.0: value = PALE if lit else GREASE
		elif _rough(along,signf(row[3].cross(p-row[0]))*50.0,26.0)*0.5+0.5 > 1.0-_v("rust",row[2])*0.7: value = BURNT if lit else TEAL
		if collar: value = STUDS if d < bore+wall+1.0 else SCORED
		_put("play",c.x,c.y,value)
	# Every other collar is a strap, bolted to the wall behind.
	var n := 0
	var on := step*0.5
	while on < far:
		n += 1
		if n%2 == 1:
			var row: Array = line[mini(line.size()-1,int(on)+2)]
			var r := int(half*float(row[4])+wall)+2
			zones.append(Rect2i(Vector2i(row[0])-Vector2i(r,r) if absf(row[3].x) < 0.9 and absf(row[3].y) < 0.9 else Vector2i(row[0])-(Vector2i(3,r) if absf(row[3].x) >= 0.9 else Vector2i(r,3)),Vector2i(r*2,r*2) if absf(row[3].x) < 0.9 and absf(row[3].y) < 0.9 else Vector2i(6,r*2) if absf(row[3].x) >= 0.9 else Vector2i(r*2,6)))
		on += step


func _tiles() -> void:
	var half := float(at.width)*0.5
	var tile := int(at.tile)
	var done := {}
	for row: Array in line:
		for k: int in range(-ceili(half/tile*2.0),ceili(half/tile*2.0)+1):
			var off := k*tile*0.5
			if absf(off) > half*lerpf(0.45,1.0,row[1])*float(row[4]): continue
			var w := Vector2i((row[0]+row[3].orthogonal()*off+Vector2(area.position)).floor())
			done[Vector2i(floori(float(w.x)/tile),floori(float(w.y)/tile))] = row[2]
	for cell: Vector2i in done:
		var fate := RandomNumberGenerator.new()
		fate.seed = hash([cell,dice.seed])
		# They go in patches, and most from the edge.
		var rim := 0
		for way: Vector2i in [Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT]: if not done.has(cell+way): rim += 1
		var gone: bool = _rough(cell.x*tile,cell.y*tile,70.0)*0.5+0.5+rim*0.13+fate.randf()*0.2 > 0.35+_v("density",done[cell])*0.85
		var from := cell*tile-area.position
		# One glaze, going dark in patches where damp has been, and now and then a tile from another batch.
		var damp := _rough(cell.x*tile,cell.y*tile+900.0,110.0)*0.5+0.5+fate.randf_range(-0.08,0.08)
		var tone: int = 57 | 10 << 16 if damp < 1.0-float(at.vary)*0.55 else 57 | 125 << 16
		if fate.randf() < float(at.vary)*0.05: tone = 57 | 9 << 16
		for y: int in tile:
			for x: int in tile:
				var value := tone
				if x == 0 or y == 0: value = GRIME
				if gone:
					if rim >= 2: continue
					value = MESH if (x+cell.x*tile)%8 > 1 and (y+cell.y*tile)%8 > 1 else OXIDE
				_put("scripted",from.x+x,from.y+y,value)

