extends SceneTree
## Constructions made to measure that come with the program, as pieces on the shelf.
## godot --headless --path godot --script ../tools/worldsmith/measured_kits.gd
const Kits := preload("res://scripts/worldsmith/kits.gd")
const Regions := preload("res://scripts/worldsmith/regions.gd")
const Brush := preload("res://scripts/worldsmith/brush.gd")
const Net := preload("res://scripts/worldsmith/net.gd")
const Assembly := preload("res://scripts/worldsmith/assembly.gd")
const Library := preload("res://scripts/worldsmith/library.gd")
var bad := 0


# So much, plus so many times each of these.
func s(plus: float, of := {}, more := {}) -> Dictionary: return {"plus":plus,"of":of.keys().map(func(k: String) -> Array: return [k,float(of[k])])}.merged(more)
func number(id: String, label: String, unit: String, least: float, most: float, step: float, value: float, from := {}) -> Dictionary:
	var out := {"id":id,"label":label,"unit":unit,"least":least,"most":most,"step":step,"value":value}
	if not from.is_empty(): out["from"] = from
	return out
func part(id: String, title: String, make: Dictionary, at: Array, bind := {}, more := {}) -> Dictionary: return {"id":id,"title":title,"make":make,"at":at,"bind":bind}.merged(more)
func stroke(brush: String, path: Array, params: Dictionary, more := {}) -> Dictionary:
	return {"kind":"brush","brush":brush,"version":1,"seed":3,"params":Brush.fresh(brush).params.merged(params,true),"path":path.map(func(p: Array) -> Array: return [float(p[0]),float(p[1]),1.0])}.merged(more,true)
func area(outline: String, w: int, h: int, rules: Array) -> Dictionary:
	var r := Regions.fresh(Kits.shape(outline,Vector2i(w,h)),Vector2i(w,h))
	r.rules = rules
	r["outline"] = outline
	return r


func keep(title: String, note: String, controls: Array, parts: Array) -> void:
	var r := {"kind":"kit","version":1,"note":note,"controls":controls,"values":{},"parts":parts}
	var pieces := func(id: String) -> Dictionary: return Library.read("res://data/assemblies/%s.assembly.json" % id.trim_prefix("bundled:"))
	# It has to hold at both ends of every number, not only where it starts.
	var tries := [{}]
	for c: Dictionary in controls: tries.append_array([{c.id:c.least},{c.id:c.most}])
	var first := {}
	for values: Dictionary in tries:
		var one := r.duplicate(true)
		one.values = values
		var made := Kits.make(one,title,pieces)
		if made.has("error"):
			push_error("KITS %s %s: %s" % [title,values,made.error])
			bad += 1
		elif values.is_empty(): first = made
	if first.is_empty(): return
	first.asset.recipe = Assembly.Groups.plain(first.asset.recipe)
	var path := "res://data/assemblies/%s.assembly.json" % title.to_lower().replace(",","").replace(" ","-")
	if not OS.get_cmdline_user_args().is_empty(): Assembly.picture(first.asset,420).save_png(OS.get_cmdline_user_args()[0]+"/kit_%s.png" % title.get_slice(",",0).to_lower().replace(" ","-"))
	FileAccess.open(path,FileAccess.WRITE).store_string(Assembly.text(Assembly.canonical(first.asset)))
	print("KITS %s: %s, %d parts, %d kB" % [title,first.asset.size,first.asset.groups.size(),FileAccess.get_file_as_bytes(path).size()/1024])


func _initialize() -> void:
	tree()
	stand()
	rack()
	bridge()
	gate()
	print("KITS done, %d failed" % bad)
	quit(1 if bad > 0 else 0)


func tree() -> void:
	var limb := func(side: int) -> Dictionary: return stroke("roots",[[0,0],[side*60,-34],[side*120,-60]],{"width":18.0,"taper":0.2,"branch":0.7,"long":70.0,"hug":0.0},{"seed":5+side})
	keep("Tree, made to measure","Trunk, limbs and crown from a few numbers. A thicker trunk carries thicker limbs and a wider crown, unless you say otherwise.",
		[number("girth","Girth","cells",26,110,2,54),number("tall","Height","cells",140,460,4,270),number("spread","Limbs reach","cells",50,320,4,150,s(40.0,{"girth":2.0},{"round":2.0})),
			number("leaf","Leaves","share",0.1,1.0,0.05,0.65),number("crown","Crown is deep","cells",30,150,2,80,s(20.0,{"spread":0.4},{"round":2.0})),number("moss","Moss","share",0.05,1.0,0.05,0.4)],
		[part("crown","Crown behind",stroke("canopy",[[-150,0],[-60,-34],[60,-34],[150,0]],{"width":110.0,"density":0.6,"sun":0.4},{"plane":"background"}),[0,-250],{"path.0.0":s(-20.0,{"spread":-1.0}),"path.3.0":s(20.0,{"spread":1.0}),"params.width":s(20.0,{"crown":1.0},{"most":96.0}),"params.density":s(0.0,{"leaf":1.0}),"at.1":s(-10.0,{"tall":-0.95})}),
			part("trunk","Trunk",stroke("roots",[[0,4],[6,-90],[-5,-180],[3,-270]],{"width":60.0,"taper":0.55,"branch":0.15,"long":40.0,"hug":0.0,"braid":0.25}),[0,0],{"params.width":s(0.0,{"girth":1.1},{"round":1.0,"most":96.0}),"path.1.1":s(0.0,{"tall":-0.34}),"path.2.1":s(0.0,{"tall":-0.67}),"path.3.1":s(0.0,{"tall":-1.0})}),
			part("west","West limb",limb.call(-1),[0,-200],{"path.1.0":s(0.0,{"spread":-0.5}),"path.2.0":s(0.0,{"spread":-1.0}),"params.width":s(3.0,{"girth":0.28},{"round":1.0}),"at.1":s(6.0,{"tall":-0.78}),"at.0":s(0.0,{"girth":-0.3})}),
			part("east","East limb",limb.call(1),[0,-225],{"path.1.0":s(0.0,{"spread":0.45}),"path.2.0":s(0.0,{"spread":0.92}),"params.width":s(3.0,{"girth":0.25},{"round":1.0}),"at.1":s(4.0,{"tall":-0.88}),"at.0":s(0.0,{"girth":0.3})}),
			part("top","Top",stroke("roots",[[0,0],[10,-50],[-16,-96]],{"width":16.0,"taper":0.15,"branch":0.8,"long":60.0},{"seed":9}),[0,-262],{"params.width":s(4.0,{"girth":0.3},{"round":1.0}),"at.1":s(8.0,{"tall":-1.0})}),
			part("leaves","Crown",stroke("canopy",[[-130,0],[-50,-40],[50,-44],[130,-8]],{"width":70.0,"density":0.55,"sun":0.5},{"plane":"effects","seed":8}),[0,-270],{"path.0.0":s(0.0,{"spread":-0.95}),"path.3.0":s(0.0,{"spread":0.95}),"params.width":s(0.0,{"crown":0.85},{"most":96.0}),"params.density":s(0.0,{"leaf":0.85}),"at.1":s(-14.0,{"tall":-1.0})}),
			part("west foot","West root",stroke("roots",[[-4,-46],[-26,-18],[-70,2]],{"width":22.0,"taper":0.2,"branch":0.6,"long":40.0,"hug":0.0},{"seed":12}),[0,0],{"path.0.1":s(-8.0,{"girth":-0.7}),"path.1.0":s(-6.0,{"girth":-0.4}),"path.2.0":s(-16.0,{"girth":-1.05}),"params.width":s(4.0,{"girth":0.34},{"round":1.0})}),
			part("east foot","East root",stroke("roots",[[6,-38],[28,-14],[76,2]],{"width":20.0,"taper":0.2,"branch":0.6,"long":40.0,"hug":0.0},{"seed":13}),[0,0],{"path.0.1":s(-6.0,{"girth":-0.6}),"path.1.0":s(8.0,{"girth":0.4}),"path.2.0":s(18.0,{"girth":1.1}),"params.width":s(4.0,{"girth":0.3},{"round":1.0})}),
			part("moss","Moss",stroke("moss",[[-80,-150],[0,-210],[80,-150]],{"width":60.0,"density":0.45,"tall":4.0}),[0,0],{"params.density":s(0.0,{"moss":1.0}),"path.0.0":s(0.0,{"spread":-0.7}),"path.2.0":s(0.0,{"spread":0.7}),"path.0.1":s(0.0,{"tall":-0.85}),"path.1.1":s(0.0,{"tall":-0.95}),"path.2.1":s(0.0,{"tall":-0.92})})])


func stand() -> void:
	var net := Net.fresh()
	net.nodes = {"n1":{"at":[0,-150],"as":"tank","w":140,"h":80,"fill":0.8,"lid":false},"n2":{"at":[0,0],"as":"port","of":"n1","side":"down","t":0.5},"n3":{"at":[0,-20],"as":"open"}}
	net.legs = [{"id":"l1","a":"n2","b":"n3","fit":[{"id":"f1","as":"valve","t":0.5}]}]
	net.hold = 0
	var leg := func(seed_: int) -> Dictionary: return stroke("truss",[[0,0],[0,-100]],{"width":18.0,"space":22.0,"thick":3.0,"rust":0.3},{"seed":seed_})
	keep("Tank stand, made to measure","A tank on legs with a valve under it. The legs stand where the tank's ends are.",
		[number("wide","Tank is wide","cells",60,360,4,140),number("deep","Tank is deep","cells",32,200,4,80),number("legs","Stands","cells high",90,320,4,120),number("fill","Filled","share",0.0,1.0,0.05,0.8),number("bore","Outlet","cells",6,24,2,12)],
		[part("west","West leg",leg.call(2),[-60,0],{"at.0":s(6.0,{"wide":-0.5}),"path.1.1":s(2.0,{"legs":-1.0})}),
			part("east","East leg",leg.call(3),[60,0],{"at.0":s(-6.0,{"wide":0.5}),"path.1.1":s(2.0,{"legs":-1.0})}),
			part("works","Tank and valve",net,[0,0],{"nodes.n1.w":s(0.0,{"wide":1.0},{"round":2.0}),"nodes.n1.h":s(0.0,{"deep":1.0},{"round":2.0}),"nodes.n1.fill":s(0.0,{"fill":1.0}),"nodes.n1.at.1":s(-4.0,{"legs":-1.0,"deep":-0.5},{"round":1.0}),"nodes.n3.at.1":s(-16.0),"bore":s(0.0,{"bore":1.0},{"round":2.0})})])


func rack() -> void:
	var net := func(look: String) -> Dictionary:
		var out := Net.fresh()
		out.look = look
		out.hold = 0
		out.nodes = {"n1":{"at":[-160,0],"as":"open"},"n2":{"at":[160,0],"as":"open"}}
		out.legs = [{"id":"l1","a":"n1","b":"n2","fit":[{"id":"f1","as":"flange","t":0.18},{"id":"f2","as":"flange","t":0.82}]}]
		return out
	var ends := {"nodes.n1.at.0":s(0.0,{"span":-0.5},{"round":1.0}),"nodes.n2.at.0":s(0.0,{"span":0.5},{"round":1.0}),"bore":s(0.0,{"bore":1.0},{"round":2.0})}
	keep("Pipe rack, made to measure","Mains one over the other on lattice posts. Set a second or third line by how many.",
		[number("span","Span","cells",140,900,4,320),number("bore","Bore","cells",6,28,2,12),number("lines","Lines","",1,3,1,2),number("apart","Apart","cells",24,90,2,40,s(18.0,{"bore":1.7},{"round":2.0})),number("posts","Posts stand in","cells",10,200,2,50)],
		[part("west","West post",stroke("truss",[[0,0],[0,-120]],{"width":20.0,"space":24.0},{"plane":"scripted"}),[-110,0],{"at.0":s(0.0,{"span":-0.5,"posts":1.0}),"path.1.1":s(-34.0,{"apart":-3.0})}),
			part("east","East post",stroke("truss",[[0,0],[0,-120]],{"width":20.0,"space":24.0},{"plane":"scripted","seed":4}),[110,0],{"at.0":s(0.0,{"span":0.5,"posts":-1.0}),"path.1.1":s(-34.0,{"apart":-3.0})}),
			part("low","First line",net.call("Teal main"),[0,-40],ends.merged({"at.1":s(0.0,{"apart":-1.0})})),
			part("middle","Second line",net.call("Copper line"),[0,-80],ends.merged({"at.1":s(0.0,{"apart":-2.0})}),{"when":s(-1.0,{"lines":1.0})}),
			part("high","Third line",net.call("Rusted iron"),[0,-120],ends.merged({"at.1":s(0.0,{"apart":-3.0})}),{"when":s(-2.0,{"lines":1.0})})])


func bridge() -> void:
	keep("Truss bridge, made to measure","A deck between two landings on a lattice, with plates to walk on. The lattice deepens with the span.",
		[number("span","Span","cells",120,900,4,340),number("deep","Lattice is deep","cells",18,96,2,34,s(10.0,{"span":0.07},{"round":2.0})),number("bays","Bays","cells",16,60,2,26),number("rust","Rust","share",0.0,1.0,0.05,0.3)],
		[part("west","West landing",area("box",40,46,[Regions.rule("b","tiles",{"family":"weathered-brick","age":0.4})]),[-180,20],{"at.0":s(-16.0,{"span":-0.5})}),
			part("east","East landing",area("box",40,46,[Regions.rule("b","tiles",{"family":"weathered-brick","age":0.4})]),[180,20],{"at.0":s(16.0,{"span":0.5})}),
			part("lattice","Lattice",stroke("truss",[[-170,0],[170,0]],{"width":34.0,"space":26.0,"thick":4.0,"rust":0.3}),[0,-6],{"path.0.0":s(0.0,{"span":-0.5}),"path.1.0":s(0.0,{"span":0.5}),"params.width":s(0.0,{"deep":1.0}),"params.space":s(0.0,{"bays":1.0}),"params.rust":s(0.0,{"rust":1.0}),"at.1":s(-8.0,{"deep":0.5})}),
			part("deck","Deck",stroke("plates",[[-170,0],[170,0]],{"width":10.0,"space":32.0,"rust":0.25}),[0,-14],{"path.0.0":s(-10.0,{"span":-0.5}),"path.1.0":s(10.0,{"span":0.5}),"params.rust":s(0.0,{"rust":0.8})})])


func gate() -> void:
	keep("Root gate, made to measure","Two feet and a bow of living wood, hung with strands. One may pass under it.",
		[number("span","Span","cells",80,420,4,220),number("girth","Girth","cells",10,60,1,24),number("bow","Bow","share",0.2,1.6,0.05,0.7),number("strands","Strands","cells long",8,160,2,56),number("moss","Moss","share",0.05,1.0,0.05,0.5)],
		[part("behind","Bow behind",stroke("arch",[[-120,0],[120,0]],{"width":18.0,"bow":0.8,"foot":1.5},{"plane":"scripted","seed":6}),[10,0],{"path.0.0":s(8.0,{"span":-0.55}),"path.1.0":s(22.0,{"span":0.55}),"params.width":s(0.0,{"girth":0.8}),"params.bow":s(0.1,{"bow":1.0})}),
			part("bow","Bow",stroke("arch",[[-110,0],[110,0]],{"width":24.0,"bow":0.7,"foot":1.8}),[0,0],{"path.0.0":s(0.0,{"span":-0.5}),"path.1.0":s(0.0,{"span":0.5}),"params.width":s(0.0,{"girth":1.0}),"params.bow":s(0.0,{"bow":1.0})}),
			part("strands","Strands",stroke("curtain",[[-70,-80],[0,-100],[70,-80]],{"long":56.0,"density":0.6,"space":8.0}),[0,0],{"path.0.0":s(0.0,{"span":-0.3}),"path.2.0":s(0.0,{"span":0.3}),"params.long":s(0.0,{"strands":1.0})}),
			part("moss","Moss",stroke("moss",[[-100,-60],[0,-150],[100,-60]],{"width":80.0,"density":0.5,"tall":4.0}),[0,0],{"path.0.0":s(0.0,{"span":-0.45}),"path.2.0":s(0.0,{"span":0.45}),"params.density":s(0.0,{"moss":1.0})})])
