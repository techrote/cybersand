extends RefCounted

## Working assemblies from a few numbers. Each is drawn from real steel, ties, hung pieces,
## support zones, water and lamps, in the forms their owners already have. The numbers shape what
## is drawn; the settings that come with it change what a tie, a zone or a lamp is worth, and are
## the same fields Structures and the light rig show. Nothing here is moved by hand or by script:
## what happens when a tie goes is the World's own doing, and only a try can tell.
const Assembly = preload("res://scripts/worldsmith/assembly.gd")
const Foundry = preload("res://scripts/workbench_art_foundry.gd")
const Lights = preload("res://scripts/light_fixtures.gd")
const STEEL := 62
const MATTE := 62 | 5 << 16
const SCORED := 62 | 6 << 16
const PALE := 62 | 7 << 16
const STUDS := 62 | 114 << 16
const GREASE := 62 | 119 << 16
const TREAD := 62 | 44 << 16
const TEAL := 62 | 120 << 16
const OXIDE := 63 | 19 << 16
const HAZARD := 63 | 122 << 16
const MACHINES := ["crawler","digger","stuntbuggy","trialsbike","pixeltank_scout_virtual","pixeltank_mammoth_virtual"]      # as the berth counts them
const PLUG := 76                    # the striped stock a tool cuts through first
const PLANK := 46 | 3 << 16
const PANE := 72 | 13 << 16
const WATER := 3
const CAGE := 231 | 112 << 16

## id: [name, what it does, [[key, label, least, most, start, step], …]]
const KINDS := {
	"carrier":["Hanging carrier","A load on one tie, with a spare beside it. Cut the tie and it drops, unless the spare is linked.",[["width","Width",48,160,88,4],["drop","Hangs down",28,200,60,4],["tall","Load height",10,24,16,1]]],
	"gate":["Drop gate","Two ties hold a panel over an opening. Cut both and it falls shut. On one, it hangs.",[["width","Opening",36,140,72,4],["tall","Opening height",28,110,56,4]]],
	"deck":["Slung deck","Real steel on two ties. One walks on it, and it comes down when they go.",[["width","Length",80,360,180,4],["drop","Hangs down",32,220,90,4]]],
	"drain":["Drainage chamber","Water over a striped plug. Cut the plug and it runs out below, into a main if one is joined.",[["width","Width",60,260,120,4],["tall","Depth",40,160,72,4],["level","Filled",0,100,80,5],["plug","Plug",4,24,10,1]]],
	"weight":["Weight over a slab","A weight on a tie over a slab. Whether the slab takes it is a setting, and a try shows it.",[["width","Width",80,240,130,2],["drop","Falls",30,200,90,4],["slab","Slab",4,16,8,1]]],
	"rack":["Barrel deck","Real barrels on a slung deck. They stand on it while it holds, and go down with it.",[["barrels","Barrels",1,8,4,1],["drop","Hangs down",48,220,84,4],["apart","Apart",10,40,16,1]]],
	"berth":["Machine berth","A machine on a slung deck. It can be driven off while the ties hold.",[["machine","Machine",1,6,1,1,["Crawler","Digger","Loose Cannon","Trials Rat","Scout crawler","Mammoth"]],["drop","Hangs down",48,220,90,4],["spare","Room beside",8,120,40,4]]],
	"lamps":["Light bank","Lamps in a row on one bar, set together.",[["count","Lamps",1,6,3,1],["apart","Apart",24,160,64,4],["warm","Warm",0,100,70,5]]],
}


static func fresh(id: String) -> Dictionary:
	var out := {"kind":"mechanism","mechanism":id,"version":1,"params":{}}
	for row: Array in KINDS[id][2]: out.params[row[0]] = row[4]
	return out


static func problem(recipe: Variant) -> String:
	if not recipe is Dictionary or recipe.get("kind") != "mechanism" or not KINDS.has(recipe.get("mechanism")) or int(recipe.get("version",0)) not in [1,2] or not Assembly.frame_ok(recipe) or not recipe.get("params") is Dictionary: return "This mechanism is not one this build knows."
	for row: Array in KINDS[recipe.mechanism][2]:
		var v: Variant = recipe.params.get(row[0])
		if not (v is int or v is float) or not is_finite(v) or v < row[2] or v > row[3]: return "%s is out of range." % row[1]
	return ""


static func make(recipe: Dictionary) -> Dictionary:
	var why := problem(recipe)
	if not why.is_empty(): return {"error":why}
	return load("res://scripts/worldsmith/mechanisms.gd").new()._make(recipe)


var p := {}
var size := Vector2i()
var play: Array = []
var carve: Array = []
var rear: Array = []
var back: Array = []
var s := {"materials":[],"regions":[],"joins":[],"foreground":[]}
var lights: Array = []
var sockets: Array = []
var clear: Array = []
var knobs: Array = []
var crew: Array = []


func _make(recipe: Dictionary) -> Dictionary:
	for key: String in recipe.params: p[key] = int(recipe.params[key])
	call("_"+str(recipe.mechanism))
	var asset := Assembly.fresh(KINDS[recipe.mechanism][0],size)
	asset.note = KINDS[recipe.mechanism][1]
	asset.category = "Mechanisms"
	asset.tags = ["mechanism",recipe.mechanism]
	asset.play = {"cells":_pack(play),"carve":carve}
	for row: Array in [["scripted",rear,0.0],["background",back,0.45]]:
		if not row[1].is_empty(): asset.rear[row[0]] = {"cells":_pack(row[1]),"carve":[],"depth":row[2],"opacity":1.0}
	asset.structures = s
	asset.lights = Lights.canonical(lights)
	asset.sockets = sockets
	asset.clearance = clear
	asset.knobs = knobs
	if not crew.is_empty():
		asset["crew"] = crew
		Assembly.stamp(asset)
	asset.origin = [size.x/2,0]
	# Made the first way round. Whoever asked turns it as its frame says.
	asset.recipe = recipe.duplicate(true)
	asset.recipe.erase("frame")
	asset.provenance = {"map":"Worldsmith mechanism"}
	var why := Assembly.problem(asset)
	return {"error":why} if not why.is_empty() else {"asset":Assembly.canonical(asset)}


func _pack(boxes: Array) -> Array:
	var cells := PackedInt32Array()
	cells.resize(size.x*size.y)
	for b: Array in boxes: for y: int in range(maxi(0,b[1]),mini(size.y,b[1]+b[3])): for x: int in range(maxi(0,b[0]),mini(size.x,b[0]+b[2])): cells[y*size.x+x] = b[4]
	return Foundry.pack(cells,size)


func _knob(label: String, part: String, ids: Array, field: String, least: float, most: float, value: float, with := "") -> void:
	var out := {"label":label,"part":part,"ids":ids,"field":field,"least":least,"most":most,"value":value}
	if not with.is_empty(): out.with = with
	knobs.append(out)


func _socket(id: String, x: int, y: int, facing: String, kind: String, span: int, more := {}) -> void:
	sockets.append({"id":id,"at":[x,y],"facing":facing,"kind":kind,"span":span}.merged(more))


# A bar on Play that holds ties, fixed to the hull.
func _header(x: int, y: int, w: int, id: String) -> void:
	play.append_array([[x,y,w,9,MATTE],[x,y,w,1,SCORED],[x,y+8,w,1,GREASE]])
	for at: int in range(x+4,x+w-4,16): play.append([at,y+3,2,2,PALE])
	s.regions.append({"id":id,"box":[x,y,w,9],"fixed":true})


# A tie from a bar down to a shoe, and what one sees of it.
func _tie(id: String, x: int, top: int, foot: int, strength: float) -> void:
	s.joins.append({"id":id,"a":[x,top],"b":[x,foot],"ma":STEEL,"mb":STEEL,"strength":strength,"bending":1.0,"transfer":1.0})
	rear.append_array([[x-1,top+2,3,foot-top,GREASE],[x,top+2,1,foot-top,PALE]])


func _hung(id: String, box: Array, ties: Array, mass: float, material := STEEL) -> void:
	s.foreground.append({"id":id,"box":box,"material":material,"physical":true,"joins":ties,"mass":mass})


func _carrier() -> void:
	var drop: int = p.drop
	size = Vector2i(p.width+24,drop+p.tall+46)
	_header(0,0,size.x,"header")
	var left := 12+6
	var right: int = size.x-12-7
	for side: Array in [["main",left],["spare",right]]:
		play.append_array([[side[1]-6,drop,13,7,STUDS],[side[1]-4,drop+2,9,3,OXIDE]])
		s.regions.append({"id":side[0]+" shoe","box":[side[1]-6,drop,13,7],"fixed":true})
		_tie(side[0]+" tie",side[1],6,drop+1,40.0)
	_hung("load",[12,drop+12,p.width,p.tall],["main tie"],1.0)
	# What it comes down on.
	var floor_: int = size.y-9
	play.append_array([[0,floor_,size.x,9,MATTE],[0,floor_,size.x,2,TREAD]])
	s.regions.append({"id":"catch","box":[0,floor_,size.x,9],"fixed":true})
	rear.append_array([[2,9,3,floor_-9,OXIDE],[size.x-5,9,3,floor_-9,OXIDE]])
	clear = [[12,drop+12,p.width,floor_-drop-12]]
	_socket("header left",0,4,"left","edge",9,{"stock":"steel"})
	_socket("header right",size.x-1,4,"right","edge",9,{"stock":"steel"})
	_knob("Spare linked","foreground",["load"],"linked",0.0,1.0,0.0,"spare tie")
	_knob("Load","foreground",["load"],"mass",0.1,20.0,1.0)
	_knob("Tie strength","joins",["main tie","spare tie"],"strength",0.1,100.0,40.0)


func _gate() -> void:
	# The panel is as high as the opening and waits above it.
	var high: int = mini(p.tall,4096/(p.width+4))
	size = Vector2i(p.width+32,high+22+p.tall+8)
	_header(0,0,size.x,"header")
	for side: Array in [["west",22],["east",size.x-23]]:
		play.append([side[1]-5,13,11,6,STUDS])
		s.regions.append({"id":side[0]+" bracket","box":[side[1]-5,13,11,6],"fixed":true})
		_tie(side[0]+" tie",side[1],5,16,40.0)
	_hung("panel",[14,21,p.width+4,high],["west tie","east tie"],1.0)
	# Jambs with a groove the panel runs in, and a sill it lands on.
	for x: int in [0,size.x-12]:
		play.append_array([[x,21,12,size.y-21,MATTE],[x,21,1,size.y-21,SCORED],[x+11,21,1,size.y-21,GREASE]])
		for y: int in range(30,size.y-10,22): play.append_array([[x+4,y,4,4,PALE]])
		s.regions.append({"id":"jamb %d" % (1 if x > 0 else 0),"box":[x,21,12,size.y-21],"fixed":true})
	play.append_array([[0,size.y-8,size.x,8,MATTE],[0,size.y-8,size.x,2,HAZARD]])
	s.regions.append({"id":"sill","box":[12,size.y-8,size.x-24,8],"fixed":true})
	clear = [[14,21,p.width+4,size.y-29]]
	_socket("west",0,size.y-4,"left","edge",8,{"stock":"steel"})
	_socket("east",size.x-1,size.y-4,"right","edge",8,{"stock":"steel"})
	_knob("Panel weight","foreground",["panel"],"mass",0.1,20.0,1.0)
	_knob("Tie strength","joins",["west tie","east tie"],"strength",0.1,100.0,40.0)


func _deck() -> void:
	size = Vector2i(p.width+20,p.drop+22)
	_header(0,0,size.x,"crown")
	var deck: int = p.drop+6
	play.append_array([[10,deck,p.width,12,MATTE],[10,deck,p.width,2,TREAD],[10,deck+11,p.width,1,GREASE]])
	for x: int in range(18,p.width,22): play.append([x,deck+5,4,3,PALE])
	# Tread, web and flange are one stock, so the deck comes down as one.
	s.regions.append({"id":"deck","box":[10,deck,p.width,12],"fixed":false,"strength":10.0})
	for side: Array in [["west",10+p.width/6],["east",9+p.width-p.width/6]]: _tie(side[0]+" tie",side[1],6,deck+4,40.0)
	rear.append_array([[10,deck-26,p.width,3,63 | 21 << 16],[10,deck-13,p.width,2,MATTE]])
	for x: int in range(12,p.width+8,26): rear.append([x,deck-26,3,26,MATTE])
	_socket("crown left",0,4,"left","edge",9,{"stock":"steel"})
	_socket("crown right",size.x-1,4,"right","edge",9,{"stock":"steel"})
	_socket("deck left",10,deck+3,"left","edge",6,{"family":"deck","stock":"steel","give":6})
	_socket("deck right",9+p.width,deck+3,"right","edge",6,{"family":"deck","stock":"steel","give":6})
	_knob("Tie strength","joins",["west tie","east tie"],"strength",0.1,100.0,40.0)
	_knob("Deck strength","regions",["deck"],"strength",0.1,100.0,10.0)


# One machine on its feet at a height, by its middle.
func _machine(model: String, x: float, floor_: float) -> void:
	var actor := Assembly.Crew.Setup.instance(model,crew.size()+1,Vector2.ZERO)
	var box := Assembly.Crew.bounds(actor)
	actor.spawn = [x-box.get_center().x,floor_-box.end.y-0.05]
	crew.append(actor)


func _rack() -> void:
	p.width = maxi(80,p.barrels*p.apart+28)
	_deck()
	for n: int in p.barrels: _machine("reference_barrel",size.x*0.5+(n-(p.barrels-1)*0.5)*p.apart,p.drop+6.0)
	_knob("Barrel weight","crew",crew.map(func(a: Dictionary) -> String: return "crew:%d" % a.id),"mass_multiplier",0.1,20.0,1.0)


func _berth() -> void:
	var model: String = MACHINES[p.machine-1]
	p.width = maxi(80,ceili(Assembly.Crew.bounds(Assembly.Crew.Setup.instance(model,1,Vector2.ZERO)).size.x)+p.spare+24)
	_deck()
	_machine(model,size.x*0.5,p.drop+6.0)
	_knob("Machine weight","crew",["crew:1"],"mass_multiplier",0.1,20.0,1.0)


func _drain() -> void:
	var wall := 8
	size = Vector2i(p.width+wall*2,p.tall+wall+34)
	var floor_: int = p.tall
	var middle := size.x/2
	for x: int in [0,size.x-wall]: play.append_array([[x,0,wall,floor_+wall,TEAL],[x,0,wall,2,PALE],[x+(wall-1 if x == 0 else 0),0,1,floor_,SCORED]])
	play.append_array([[0,floor_,size.x,wall,MATTE],[wall,floor_,size.x-wall*2,1,SCORED]])
	# The floor falls to the middle, so that it really empties.
	for i: int in range(0,middle-wall-8):
		var h := (middle-wall-8-i)*10/maxi(1,middle-wall-8)
		if h > 0: play.append_array([[wall+i,floor_-h,1,h,MATTE],[size.x-wall-1-i,floor_-h,1,h,MATTE]])
	# A throat the width of a main, with the plug in it.
	play.append_array([[middle-12,floor_+wall,24,size.y-floor_-wall,STUDS],[middle-10,floor_+wall,20,size.y-floor_-wall-3,MATTE]])
	var plug: int = mini(p.plug,24)
	carve = [[middle-6,floor_+plug,12,size.y-floor_-plug]]
	var throat := [middle-6,floor_,12,size.y-floor_]
	play.append([throat[0],throat[1],throat[2],throat[3],0])
	play.append([middle-6,floor_,12,plug,PLUG])
	var deep: int = roundi((p.tall-6)*p.level/100.0)
	if deep > 0: for y: int in range(floor_-deep,floor_):
		var h := floor_-y
		var inset := 0
		while inset < middle-wall-8 and (middle-wall-8-inset)*10/maxi(1,middle-wall-8) >= h: inset += 1
		play.append([wall+inset,y,size.x-wall*2-inset*2,1,WATER])
	s.regions.append_array([{"id":"west wall","box":[0,0,wall,floor_+wall],"fixed":true},{"id":"east wall","box":[size.x-wall,0,wall,floor_+wall],"fixed":true},{"id":"plug","box":[middle-6,floor_,12,plug],"fixed":false,"impact_threshold":9.0,"strength":1.0}])
	back.append([wall,0,size.x-wall*2,floor_,57 | 125 << 16])
	rear.append_array([[middle-6,floor_+plug,12,size.y-floor_-plug,GREASE]])
	_socket("outlet",middle-1,size.y-1,"down","pipe",12,{"family":"main"})
	_socket("west",0,floor_+3,"left","edge",8,{"stock":"steel"})
	_socket("east",size.x-1,floor_+3,"right","edge",8,{"stock":"steel"})
	_knob("Plug strength","regions",["plug"],"strength",0.01,20.0,1.0)
	_knob("Plug takes a blow","regions",["plug"],"impact_threshold",1.0,200.0,9.0)


func _weight() -> void:
	size = Vector2i(p.width,p.drop+70+p.slab)
	_header(0,0,size.x,"header")
	var middle := size.x/2
	# The weight is one block of steel on Play, held by its tie alone.
	var half: int = mini(p.width/4,34)
	play.append_array([[middle-half,24,half*2,30,STUDS],[middle-half+2,26,half*2-4,26,MATTE],[middle-half+4,28,half*2-8,3,SCORED],[middle-half+4,47,half*2-8,3,GREASE]])
	s.regions.append({"id":"weight","box":[middle-half,24,half*2,30],"fixed":false,"strength":10.0})
	_tie("weight tie",middle,6,28,40.0)
	var slab: int = 54+p.drop
	for x: int in [0,size.x-14]:
		play.append_array([[x,slab-8,14,size.y-slab+8,MATTE],[x,slab-8,14,1,SCORED]])
		s.regions.append({"id":"seat %d" % (1 if x > 0 else 0),"box":[x,slab-8,14,size.y-slab+8],"fixed":true})
	play.append([14,slab,size.x-28,p.slab,PLANK])
	s.regions.append({"id":"slab","box":[14,slab,size.x-28,p.slab],"fixed":false,"strength":10.0,"impact_threshold":40.0,"bending":0.1})
	rear.append_array([[2,9,3,slab-17,OXIDE],[size.x-5,9,3,slab-17,OXIDE]])
	clear = [[middle-half,54,half*2,p.drop]]
	_socket("header left",0,4,"left","edge",9,{"stock":"steel"})
	_socket("header right",size.x-1,4,"right","edge",9,{"stock":"steel"})
	_knob("Slab takes","regions",["slab"],"impact_threshold",1.0,2000.0,40.0)
	_knob("Tie strength","joins",["weight tie"],"strength",0.1,100.0,40.0)


func _lamps() -> void:
	size = Vector2i((p.count-1)*p.apart+24,20)
	rear.append_array([[0,0,size.x,4,MATTE],[0,0,size.x,1,SCORED],[0,3,size.x,1,GREASE]])
	var colour := Color("bfe0ff").lerp(Color("ffb060"),p.warm/100.0)
	var ids := []
	for n: int in p.count:
		var x: int = 12+n*p.apart
		rear.append_array([[x-2,4,4,3,STUDS],[x-6,7,12,3,GREASE],[x-5,10,10,6,CAGE]])
		lights.append(Lights.fresh("spot",Vector2(x,14)).merged({"name":"Bank %d" % (n+1),"aim":90.0,"spread":112.0,"reach":280.0,"strength":2.4,"soft":0.4,"falloff":0.5,"colour":colour.to_html(false)},true))
		ids.append(str(n))
	_socket("bar",size.x/2,0,"up","mount",mini(size.x,32))
	_knob("Brightness","lights",ids,"strength",0.0,4.0,2.4)
	_knob("Reach","lights",ids,"reach",60.0,900.0,280.0)
