extends SceneTree
# Placed lights, backdrop sheets and map variants: what may be saved, and that it comes back the same.
const Lights = preload("res://scripts/light_fixtures.gd")
const Sheets = preload("res://scripts/depth/strata_backdrops.gd")
const Document = preload("res://scripts/depth/workbench_layer_document.gd")
const Owner = preload("res://scripts/depth/workbench_layer_owner.gd")
const Maps = preload("res://scripts/workbench_exemplar_maps.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
var checks := 0
var failures: Array[String] = []

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok: failures.append(what); push_error(what)

func _initialize() -> void: run.call_deferred()

func run() -> void:
	var extent := Vector2i(1024,512)
	var all: Array = []
	for kind: String in Lights.KINDS: all.append(Lights.fresh(kind,Vector2(100+all.size()*40,60)))
	check(Lights.valid(all,extent) and Lights.valid([],extent),"every fresh light is valid")
	for bad: Array in [["aim",INF],["reach",0.0],["colour","xyz123"],["kind","sun"],["pattern",3],["at",[1024,0]],["at",[4.5,2]],["on",1],["strength","1"],["name","x".repeat(41)]]:
		var row: Dictionary = all[0].duplicate(true)
		row[bad[0]] = bad[1]
		check(not Lights.valid([row],extent),"refuses "+str(bad))
	var extra: Dictionary = all[0].duplicate(true)
	extra["more"] = 1
	check(not Lights.valid([extra],extent),"refuses an unknown field")
	# A lamp on the wall behind is the one optional field. It traces no ray through Play, and a file that never had it reads as before.
	var behind: Dictionary = all[0].duplicate(true)
	behind.rear = true
	check(Lights.valid([behind],extent) and Lights.canonical([behind])[0].rear,"a rear lamp is valid and kept")
	check(not Lights.canonical([all[0]])[0].has("rear"),"and no other lamp gains the field")
	var hung := Lights.pack([behind],Rect2(Vector2.ZERO,Vector2(extent)),1.0)
	check(int(hung[3]) == 0 and hung[4+11] == 2.0,"it asks for no terrain rays")
	behind.rear = 1
	check(not Lights.valid([behind],extent),"refuses a rear that is not yes or no")
	var crowd: Array = []
	for i: int in Lights.MOST+1: crowd.append(all[0].duplicate(true))
	check(not Lights.valid(crowd,extent),"holds at most %d" % Lights.MOST)
	optional_fields(all,extent)
	emitters()
	# The older form, for the web preview and the legacy picture: a tube or a panel is three points, a light that is off or at nothing is none.
	var window := Rect2(0,0,480,270)
	check(Lights.pack(all,window,0.0)[0] == 9.0,"spot, strip of three, projector, key and panel of three make nine slots")
	check(Lights.pack(all,window,0.0).size() == 4+9*16,"four rows of four a slot")
	check(Lights.pack(all,window,0.0,0.0)[0] == 0.0,"the master strength puts them all out")
	var dark: Dictionary = all[0].duplicate(true)
	dark.on = false
	check(Lights.pack([dark],window,0.0)[0] == 0.0,"a light switched off costs nothing")
	var bolted: Dictionary = all[0].duplicate(true)
	bolted.mounted = true
	bolted.shadows = false
	var packed := Lights.pack([bolted],window,0.0)
	check(packed[1] == 1.0 and packed[4+11] == 0.0 and packed[3] == 0.0,"a bolted lamp can check its mount without tracing shadows")
	shadow_dependencies()
	# Mixed orders up to the last ray map and past it. Letters: s strip, k sky key, o spot, p projector.
	var kinds := {"s":"strip","k":"key","o":"spot","p":"projector"}
	for order: String in ["ssssssss","sssssssk","ssssssssk","kssssssss","sskssopsssss","ssssssssssss","kkkkssssssss","ososososopsk","kkkkkkkkkkkk"]:
		var mixed: Array = []
		for letter: String in order: mixed.append(Lights.fresh(kinds[letter],Vector2(10+mixed.size(),10)))
		check(Lights.valid(mixed,extent),order+" may be saved")
		var rows := Lights.pack(mixed,window,0.0)
		var points := Lights.share(mixed)
		var total := 0
		for n: int in points: total += n
		check(rows[0] <= Lights.SLOTS and rows.size() == 4+int(rows[0])*16 and total == int(rows[0]),order+" fills the buffer exactly and never past it")
		check(0 not in points,order+" leaves no light out")
		check(rows.size()/16 >= mixed.size() and range(int(rows[0])).filter(func(i: int) -> bool: return rows[4+i*16+3] > 0.5).size() == order.count("k"),order+" keeps every sky key")
		for i: int in order.length(): check(points[i] in ([1,3] if order[i] == "s" else [1]),order+" shares by whole lights")
	check(Lights.share([Lights.fresh("strip",Vector2.ZERO)]) == PackedInt32Array([3]),"a strip alone is whole")
	var eight: Array = []
	for i: int in 8: eight.append(Lights.fresh("strip",Vector2(10+i,10)))
	check(Lights.share(eight) == PackedInt32Array([3,3,3,3,3,3,3,3]),"eight strips are whole")
	check(Lights.share(eight+[Lights.fresh("key",Vector2.ZERO)]) == PackedInt32Array([3,3,3,3,3,3,3,1,1]),"a key after them takes from the last strip")
	eight[7].on = false
	check(Lights.share(eight+[Lights.fresh("key",Vector2.ZERO)]) == PackedInt32Array([3,3,3,3,3,3,3,0,1]),"a dark strip takes nothing")
	var sheets: Array = []
	for kind: String in Sheets.KINDS: sheets.append(Sheets.fresh(kind))
	check(Sheets.valid(sheets),"every fresh sheet is valid")
	check(not Sheets.valid([Sheets.fresh("city3d"),Sheets.fresh("city3d")]),"one 3D city at a time")
	var odd: Dictionary = Sheets.fresh("mist")
	odd.front_of = "play"
	check(not Sheets.valid([odd]),"a sheet never stands in front of Play")
	# In the document, alone and beside what was there before.
	var plain: Dictionary = Document.default_document(extent)
	check(Document.validate(plain).is_empty() and not plain.presentation.has("lights"),"an ordinary scene carries neither")
	var lit: Dictionary = plain.duplicate(true)
	lit.presentation.lights = all
	lit.presentation.backdrops = sheets
	check(Document.validate(lit).is_empty(),"a scene may carry both")
	lit.presentation.lights = [extra]
	check(not Document.validate(lit).is_empty(),"a damaged light refuses the scene")
	lit.presentation.lights = all
	var text := JSON.stringify(Document.canonical(lit))
	var again: Dictionary = JSON.parse_string(text)
	check(Document.validate(again).is_empty() and JSON.stringify(Document.canonical(again)) == text,"JSON returns the same scene")
	var owner_: RefCounted = Owner.new()
	owner_._document = plain.duplicate(true)
	check(owner_.set_scenery({"lights":all}) and owner_._document.presentation.lights.size() == all.size(),"lights change alone")
	check(not owner_.set_scenery({"lights":[extra]}) and owner_._document.presentation.lights.size() == all.size(),"a refused change keeps the old lights")
	check(owner_.set_scenery({"lights":[]}) and not owner_._document.presentation.has("lights"),"none leaves no trace in the save")
	# The variants: stock map plus what they list, and the stock files as they were.
	for id: String in ["acidfall","quenchbay","shutter","shelterlit"]:
		var row: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Maps.FOLDER.path_join(id+".json")))
		var before := FileAccess.get_sha256(Maps.FOLDER.path_join(str(row.based_on)+".play"))
		var map: Dictionary = Maps.read(id)
		check(not map.has("error"),id+" opens "+str(map.get("error","")))
		if map.has("error"): continue
		var stock: Dictionary = Maps.read(str(row.based_on))
		check(str(map.id) == id and (map.cells != stock.cells) == (row.has("stamps") or row.has("fills")),id+" changes the cells it lists and no others")
		check(FileAccess.get_sha256(Maps.FOLDER.path_join(str(row.based_on)+".play")) == before,id+" left its stock map alone")
		var size := Vector2i(int(map.extent[0]),int(map.extent[1]))
		check(Lights.valid(map.get("lights",[]),size) and Sheets.valid(map.get("backdrops",[])),id+" has valid scenery")
		var outside: Dictionary = row.duplicate(true)
		outside["stamps"] = [[size.x-2,0,8,8,1]]
		outside.erase("fills")
		check(Maps._variant(outside).has("error"),id+" refuses a stamp over the edge")
	# A lit start with the new stock in it, through the ordinary Save and Load.
	var policy: PackedInt32Array = ClassDB.instantiate(&"CyberDemoBridge").call(&"default_liquid_policy")
	var start: Dictionary = Maps.make(Maps.read("quenchbay"),policy)
	var refused: String = Document.write_named("light-fixture-test",start.setup,{},start.baseline,start.document)
	check(refused.is_empty(),"saves: "+refused)
	var opened: Dictionary = Document.read_named("light-fixture-test")
	check(not opened.has("error"),"reopens: "+str(opened.get("error","")))
	if refused.is_empty() and not opened.has("error"):
		check(JSON.stringify(opened.document.presentation.lights) == JSON.stringify(start.document.presentation.lights) and opened.document.presentation.lights.size() == 3,"the lights come back as they were")
		check(JSON.stringify(opened.document.presentation.backdrops) == JSON.stringify(start.document.presentation.backdrops),"and so do the backdrops")
		check(opened.baseline.cells == start.baseline.cells,"and every cell with its stock and finish")
		var stock := {}
		for at: int in range(0,opened.baseline.cells.size(),3):
			var id: int = opened.baseline.cells[at] | (opened.baseline.cells[at+1] << 8)
			if id >= 318: stock[id] = true
		check(stock.has(321) and stock.has(323) and stock.has(327),"Ladle Lining, Condenser Fin and Sentry Plate are among them")
	print("LIGHT_FIXTURES ",JSON.stringify({"checks":checks,"failures":failures}))
	quit(0 if failures.is_empty() else 1)


func optional_fields(all: Array, extent: Vector2i) -> void:
	var panel: Dictionary = all[-1].duplicate(true)
	check(panel.kind == "panel" and Lights.canonical([panel])[0].keys().size() == Lights.KEYS.size(),"a default width leaves no trace in the save")
	panel.merge({"width":40.0,"flicker":0.5,"profile":"diffuse"},true)
	var kept: Dictionary = Lights.canonical([panel])[0]
	check(Lights.valid([panel],extent) and kept.width == 40.0 and kept.flicker == 0.5 and kept.profile == "diffuse","width, flicker and profile are kept")
	for bad: Array in [["width",0.0],["width",INF],["flicker",1.5],["profile","laser"],["profile",2]]:
		var row := panel.duplicate(true)
		row[bad[0]] = bad[1]
		check(not Lights.valid([row],extent),"refuses "+str(bad))
	for i: int in Lights.STARTERS.size(): check(Lights.valid([Lights.starter(i,Vector2(100,100))],extent),Lights.STARTERS[i][0]+" is a valid start")


# The finite sources of the Vulkan pass: how long lamps are cut up, and that points stay exactly what they were.
func emitters() -> void:
	var window := Rect2(0,0,480,270)
	var spot := Lights.fresh("spot",Vector2(100,60))
	var old := Lights.pack([spot],window,3.0)
	var now := CyberLightEmitters.pack([spot],[],window,3.0,1.0,2048,1,true)
	check(now.lamp_count() == 1 and now.count() == 1,"a point has one section")
	check(Array(now.lamps.slice(0,3)) == Array(old.slice(4,7)) and Array(now.lamps.slice(4,16)) == Array(old.slice(8,20)),"and the same numbers as in the older form")
	var tube := Lights.fresh("strip",Vector2(200,60))
	tube.merge({"length":96.0,"aim":90.0},true)
	now = CyberLightEmitters.pack([tube],[],window,0.0,1.0,2048,1,true)
	check(now.lamp_count() == 1 and now.count() == 6,"96 cells of tube are six sections of one lamp at Balanced")
	var covered := 0.0
	var middle := Vector2.ZERO
	for i: int in now.count():
		covered += 2.0*now.stations[i*4+2]
		middle += Vector2(now.stations[i*4],now.stations[i*4+1])/now.count()
	check(is_equal_approx(covered,96.0) and middle.distance_to(Vector2(200.5,60.5)) < 0.01,"which cover it once, end to end, about its own middle")
	check(now.rays == 63 and now.reach == 1,"each section asks for rays, the lamp is in range once")
	check(CyberLightEmitters.pack([tube],[],window,0.0,1.0,2048,0,true).count() == 4 and CyberLightEmitters.pack([tube],[],window,0.0,1.0,2048,2,true).count() == 9,"fewer when coarse, more when fine")
	check(CyberLightEmitters.pack([tube],[],window,0.0,1.0,2048,1,false).count() == 3 and CyberLightEmitters.pack([tube],[],window,0.0,1.0,2048,1,false).lamp_count() == 3,"the legacy picture keeps its three points")
	var full: Array = []
	for i: int in Lights.MOST:
		full.append(Lights.fresh("strip",Vector2(20+i*9,30)))
		full[i].length = 512.0
	var shares := CyberLightEmitters.share(full,1.0,2,8)
	var sum := 0
	for n: int in shares: sum += n
	check(0 not in shares and sum == CyberLightEmitters.STATIONS-8,"a full list of the longest tubes shares what there is and leaves none dark")
	check(CyberLightEmitters.pack(full,[],window,0.0,1.0,2048,2,true).bytes(PackedInt32Array()).size() == CyberLightEmitters.SIZE,"and fits the buffer exactly")
	# What makes a section look again.
	var first := CyberLightEmitters.pack([tube],[],window,0.0,1.0,2048,1,true)
	var none: Array[Rect2i] = []
	check(CyberLightEmitters.changed(null,first,none,2048) == 63 and CyberLightEmitters.changed(first,CyberLightEmitters.pack([tube],[],window,9.0,1.0,2048,1,true),none,2048) == 0,"a tube that stands still traces once")
	tube.merge({"colour":"ff0000","strength":2.0,"flicker":1.0},true)
	check(CyberLightEmitters.changed(first,CyberLightEmitters.pack([tube],[],window,9.0,1.0,2048,1,true),none,2048) == 0,"its colour and its flicker ask for no rays")
	check(CyberLightEmitters.changed(first,first,[Rect2i(150,100,4,4)] as Array[Rect2i],2048) != 0 and CyberLightEmitters.changed(first,first,[Rect2i(150,20,4,4)] as Array[Rect2i],2048) == 0,"a change before it does, and one behind it does not")
	tube.aim = 120.0
	check(CyberLightEmitters.changed(first,CyberLightEmitters.pack([tube],[],window,0.0,1.0,2048,1,true),none,2048) == 63,"turning it renews every section")
	# A torch is the last lamp of the list and its wearer is named.
	var worn := {"at":Vector2(50,50),"aim":Vector2.RIGHT,"reach":200.0,"cone":0.9,"edge":0.5,"source":0.1,"colour":Color.WHITE,"falloff":0.6,"profile":2.0,"owner":3}
	now = CyberLightEmitters.pack([spot],[worn],window,0.0,1.0,2048,1,true)
	check(now.carried == 1 and now.lamps[CyberLightEmitters.ROWS*4+22] == 3.0 and now.count() == 2,"a worn lamp follows the placed ones and names its wearer")
	# Which lamps changed enough for the light around them to be worked out at once.
	var breathing := worn.duplicate()
	breathing.at += Vector2(0.01,-0.01)
	var moving := worn.duplicate()
	moving.at += Vector2(0.5,0.0)
	check(CyberLightEmitters.stirred(now,now) == 0 and CyberLightEmitters.stirred(now,CyberLightEmitters.pack([spot],[breathing],window,0.0,1.0,2048,1,true)) == 0,"a lamp that breathes with its bearer holds still")
	check(CyberLightEmitters.stirred(now,CyberLightEmitters.pack([spot],[moving],window,0.0,1.0,2048,1,true)) == 2,"one that moves does not, and no other with it")
	check(CyberLightEmitters.stirred(now,CyberLightEmitters.pack([spot],[worn],window,0.0,0.9,2048,1,true)) == 1,"nor one that dims")
	check(CyberLightEmitters.stirred(null,now) == 0xFFFFFFFF and CyberLightEmitters.stirred(now,CyberLightEmitters.pack([spot],[],window,0.0,1.0,2048,1,true)) == 0xFFFFFFFF,"and with a lamp more or fewer all of them count")
	# A failing tube is one or near it most of the time, never brighter, and the same at the same moment.
	tube.flicker = 0.6
	var steady := 0
	for i: int in 400:
		var v := CyberLightEmitters.failing(tube,i*0.07)
		if v == 1.0: steady += 1
		check(v > 0.0 and v <= 1.0 and v == CyberLightEmitters.failing(tube,i*0.07),"a failing tube dims and returns") if i % 80 == 0 or v > 1.0 else null
	check(steady > 90 and steady < 390,"it stutters in spells")


func shadow_dependencies() -> void:
	var window := Rect2(160,100,240,120)
	var beam := Lights.fresh("projector",Vector2(32,184))
	beam.aim = 0.0
	var fill := Lights.fresh("spot",Vector2(380,120))
	fill.reach = 80.0
	var plain := Lights.fresh("strip",Vector2(256,145))
	plain.shadows = false
	var lamps := [beam,plain,fill]
	var before := Lights.pack(lamps,window,1.0)
	check(before[3] == 17 and Lights.changed_rows([],before,[],2048) == 17,"only the two shadowed points need rows")
	check(Lights.changed_rows(before,before,[],2048) == 0,"unchanged rows stay put")
	check(Lights.changed_rows(before,before,[Rect2i(60,184,5,8)],2048) == 1,"the offscreen slab invalidates only the beam")
	check(Lights.changed_rows(before,before,[Rect2i(372,140,6,7)],2048) == 17,"a shared caster invalidates both")
	check(Lights.changed_rows(before,before,[Rect2i(5,160,8,4)],2048) == 0,"changes behind a projector do not invalidate its rays")
	beam.merge({"colour":"ffe001","strength":2.0,"drift":1.0,"soft":0.7,"mounted":true},true)
	check(Lights.changed_rows(before,Lights.pack(lamps,window,2.0),[],2048) == 0,"mount checks, filter and animated appearance use the same geometry")
	beam.aim = 2.0
	check(Lights.changed_rows(before,Lights.pack(lamps,window,3.0),[],2048) == 1,"aim changes the traced cone")
	beam.on = false
	check(Lights.changed_rows(before,Lights.pack(lamps,window,4.0),[],2048) == 8,"a slot recycled from the unshadowed strip has no valid rays")
	var away := Lights.pack([fill],Rect2(0,0,20,20),1.0)
	check(away[2] == 0.0 and Lights.changed_rows(away,Lights.pack([fill],window,2.0),[],2048) == 1,"an out of range row is refreshed on return")
	var sky := Lights.fresh("key",Vector2(128,128))
	sky.aim = 90.0
	var high := Lights.pack([sky],window,1.0)
	check(Lights.changed_rows(high,high,[Rect2i(256,0,1,1)],2048) == 1,"the key sees a blocker above the window")
	check(Lights.changed_rows(high,Lights.pack([sky],Rect2(120,100,240,120),1.0),[],2048) == 1,"a changed sky projection needs fresh rays")
