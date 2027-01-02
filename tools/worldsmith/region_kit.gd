extends SceneTree
## The recipes for filling an area that come with the program, checked as any other.
## godot --headless --path godot --script ../tools/worldsmith/region_kit.gd
const Regions := preload("res://scripts/worldsmith/regions.gd")
const Brush := preload("res://scripts/worldsmith/brush.gd")
var out := {}
var bad := 0


func core(from: int) -> Dictionary: return {"part":"core","from":from,"to":0,"axis":"","curve":[]}
func rim(to: int) -> Dictionary: return {"part":"rim","from":8,"to":to,"axis":"","curve":[]}
func grade(axis: String, curve: Array, part := "all", from := 0, to := 0) -> Dictionary: return {"part":part,"from":from,"to":to,"axis":axis,"curve":curve}
func tiles(id: String, family: String, more := {}) -> Dictionary: return Regions.rule(id,"tiles",{"family":family}.merged(more))
func strokes(id: String, brush: String, mode: String, sides: Array, more := {}) -> Dictionary: return Regions.rule(id,"strokes",{"brush":brush,"mode":mode,"sides":sides}.merged(more))
func things(id: String, set_: Dictionary, more := {}) -> Dictionary: return Regions.rule(id,"pieces",{"set":set_.keys().map(func(k: String) -> Dictionary: return {"piece":"bundled:"+k,"weight":float(set_[k])})}.merged(more))
func open(id: String, more := {}) -> Dictionary: return Regions.rule(id,"open",more)


func keep(title: String, rules: Array) -> void:
	var mask := PackedByteArray()
	mask.resize(256)
	mask.fill(1)
	var r := Regions.fresh(mask,Vector2i(16,16))
	r.rules = rules
	var why := Regions.problem(r)
	for q: Dictionary in rules: if q.do == "tiles" and Regions.family(q.family) == null: why = "no family "+q.family
	if not why.is_empty():
		push_error("REGIONS %s: %s" % [title,why])
		bad += 1
	out[title] = rules


func _initialize() -> void:
	# Organic.
	keep("Hollow rock",[tiles("rock","porous-rock",{"age":0.35,"wet":0.2}),
		open("hollows",{"space":128.0,"size":84.0,"way":30.0,"density":0.85,"where":core(14)}),
		tiles("behind","porous-rock",{"plane":"scripted","onto":"open","rim":0.0}),
		tiles("edge","porous-rock",{"age":0.35,"wet":0.3,"onto":"solid"}),
		strokes("roots","roots","across",["down"],{"space":130.0,"density":0.6,"long":200.0,"params":{"width":9.0}}),
		strokes("curtain","curtain","along",["down"],{"space":72.0,"density":0.55,"long":60.0,"params":{"long":46.0}}),
		strokes("moss","moss","along",["up"],{"space":72.0,"density":0.8,"long":90.0}),
		strokes("ferns","ferns","along",["up"],{"space":110.0,"density":0.6,"long":70.0}),
		things("caps",{"lantern-caps":1.0,"shelf-fungus":2.0},{"space":130.0,"density":0.6,"most":9.0})])
	keep("Root hollow",[tiles("mat","root-mat",{"age":0.3,"wet":0.25}),
		open("hollows",{"space":150.0,"size":120.0,"flat":0.55,"way":40.0,"density":0.9,"join":1.0,"where":core(18)}),
		tiles("behind","root-mat",{"plane":"scripted","onto":"open","rim":0.0}),
		tiles("edge","root-mat",{"age":0.2,"wet":0.3,"onto":"solid"}),
		strokes("great","roots","across",["down","left"],{"space":160.0,"density":0.7,"long":260.0,"params":{"width":20.0,"branch":0.7}}),
		strokes("strands","curtain","along",["down"],{"space":60.0,"density":0.75,"long":60.0,"params":{"long":64.0,"thick":2.0}}),
		strokes("cover","cover","along",["up"],{"space":80.0,"density":0.7,"long":90.0}),
		things("light",{"lantern-caps":1.0},{"space":170.0,"density":0.7,"most":7.0})])
	keep("Layered cliff",[tiles("beds","banded-strata",{"age":0.3,"wet":0.15,"dip":6.0}),
		open("gaps",{"space":110.0,"size":60.0,"flat":0.35,"way":16.0,"density":0.5,"where":core(10)}),
		tiles("behind","banded-strata",{"plane":"scripted","onto":"open","rim":0.0,"dip":6.0}),
		tiles("edge","banded-strata",{"age":0.3,"wet":0.2,"onto":"solid","dip":6.0}),
		tiles("shade","old-skin",{}),
		strokes("veins","crystals","out",["down","left","right"],{"space":170.0,"density":0.35,"long":30.0}),
		strokes("grass","moss","along",["up"],{"space":80.0,"density":0.7,"long":90.0,"params":{"tall":5.0}}),
		strokes("creep","tendrils","along",["left","right","down"],{"space":110.0,"density":0.45,"long":70.0})])
	keep("Slate terraces",[tiles("slate","slate-shelves",{"age":0.4,"wet":0.2}),
		tiles("shade","old-skin",{}),
		strokes("stones","rocks","along",["up"],{"space":150.0,"density":0.5,"long":60.0}),
		strokes("moss","moss","along",["up"],{"space":80.0,"density":0.6,"long":80.0})])
	keep("Great trunk",[tiles("bark","living-bark",{"age":0.25,"wet":0.25}),
		tiles("shade","old-skin",{}),
		strokes("limbs","roots","out",["left","right"],{"space":150.0,"density":0.55,"long":150.0,"lean":-24.0,"params":{"width":15.0}}),
		strokes("creep","tendrils","along",["left","right"],{"space":90.0,"density":0.6,"long":90.0}),
		things("fungus",{"shelf-fungus":1.0},{"space":90.0,"density":0.5,"most":10.0})])
	keep("Canopy",[tiles("deep","canopy-mass",{"plane":"background","age":0.1}),
		tiles("near","canopy-mass",{"age":0.15,"wet":0.2,"where":grade("down",[[0.0,1.2],[0.6,0.9],[1.0,0.25]])}),
		strokes("limbs","roots","along",["down"],{"space":160.0,"density":0.4,"long":160.0,"params":{"width":10.0}})])
	# Industrial.
	keep("Machine wall",[tiles("wall","vent-wall",{"plane":"scripted","age":0.3}),
		tiles("plates","riveted-panels",{"age":0.3,"wet":0.1,"where":rim(46)}),
		tiles("rust","rust-and-runs",{"age":0.5}),
		strokes("lines","cables","along",["down"],{"space":150.0,"density":0.7,"long":130.0}),
		things("lamps",{"bulkhead-lamp":1.0,"cage-lamp":2.0},{"space":150.0,"density":0.8,"most":6.0})])
	keep("Brick works",[tiles("brick","weathered-brick",{"age":0.5,"wet":0.25}),
		open("rooms",{"space":170.0,"size":130.0,"flat":0.6,"way":44.0,"rough":0.15,"density":0.9,"join":1.0,"where":core(16)}),
		tiles("behind","weathered-brick",{"plane":"scripted","onto":"open","rim":0.0,"age":0.7}),
		tiles("edge","weathered-brick",{"age":0.5,"wet":0.3,"onto":"solid"}),
		tiles("damp","damp-edge",{}),
		strokes("bars","cables","along",["down"],{"space":130.0,"density":0.6,"long":110.0}),
		things("lamps",{"cage-lamp":1.0,"bulkhead-lamp":1.0},{"space":160.0,"density":0.8,"most":7.0})])
	keep("Tiled bath",[tiles("tile","glazed-tile",{"age":0.5,"wet":0.3}),
		tiles("brick","weathered-brick",{"age":0.6,"wet":0.4,"where":grade("down",[[0.0,0.0],[0.5,0.1],[1.0,1.1]])}),
		tiles("damp","damp-edge",{}),
		strokes("moss","moss","along",["up"],{"space":120.0,"density":0.4,"long":70.0})])
	# Both.
	keep("Overgrown works",[tiles("wall","corrugated-skin",{"plane":"background","age":0.6}),
		tiles("plates","riveted-panels",{"age":0.6,"wet":0.3,"where":rim(50)}),
		tiles("brick","weathered-brick",{"age":0.7,"wet":0.4,"onto":"open","where":grade("down",[[0.0,0.0],[0.55,0.0],[1.0,1.2]])}),
		tiles("rust","rust-and-runs",{"age":0.6}),
		strokes("roots","roots","across",["down"],{"space":150.0,"density":0.6,"long":260.0,"params":{"width":11.0}}),
		strokes("curtain","curtain","along",["down"],{"space":80.0,"density":0.7,"long":70.0,"params":{"long":70.0}}),
		strokes("ferns","ferns","along",["up"],{"space":90.0,"density":0.7,"long":70.0}),
		strokes("moss","moss","along",["up"],{"space":70.0,"density":0.8,"long":80.0}),
		things("lights",{"lantern-caps":2.0,"cage-lamp":1.0},{"space":150.0,"density":0.7,"most":7.0})])
	keep("Buried pipes",[tiles("rock","porous-rock",{"age":0.4,"wet":0.3}),
		open("dug",{"space":170.0,"size":110.0,"flat":0.5,"way":36.0,"density":0.8,"rough":0.3,"where":core(16)}),
		tiles("behind","vent-wall",{"plane":"scripted","onto":"open","age":0.6}),
		tiles("edge","porous-rock",{"age":0.4,"wet":0.3,"onto":"solid"}),
		strokes("lines","cables","along",["down"],{"space":120.0,"density":0.7,"long":120.0}),
		strokes("creep","tendrils","along",["down","left","right"],{"space":90.0,"density":0.6,"long":70.0}),
		things("lamps",{"cage-lamp":1.0},{"space":170.0,"density":0.8,"most":6.0})])
	FileAccess.open("res://data/assemblies/regions.json",FileAccess.WRITE).store_string(JSON.stringify(out,"\t",true,true))
	print("REGIONS %d recipes, %d failed" % [out.size(),bad])
	quit(1 if bad > 0 else 0)
