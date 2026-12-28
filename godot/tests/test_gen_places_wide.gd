extends SceneTree

# A generated place built of stock above ID 255, with finishes, in the ordinary Workbench: the same ID and finish come out of
# the generator, out of the live World, off a rear layer and out of a saved file, and the stock behaves as its catalogue says.
const Places = preload("res://scripts/gen_places.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const SCALE := 256 | 81 << 16        # Boiler Scale, Fluted shell
const FROST := 260 | 82 << 16        # Frost Block, Glacier glass
const PLATE := 62 | 6 << 16          # Steel Plate, Scored: an ID from before
var checks := 0
var failures: Array[String] = []
var host: Node
var wb: Control

func _initialize() -> void: run.call_deferred()

func check(value: bool, what: String) -> bool:
	checks += 1
	if not value:
		failures.append(what)
		push_error(what)
	return value

func until(ready: Callable, what: String, seconds := 25.0) -> bool:
	var end := Time.get_ticks_msec()+int(seconds*1000)
	while not ready.call():
		if Time.get_ticks_msec() > end: return check(false,"timed out: %s / %s" % [what,str(wb.message) if wb != null else ""])
		await process_frame
	return true

func settled() -> bool: return host.latest_snapshot != null and not wb.applied.is_empty() and not wb.busy(true) and not wb.presenting

static func recipe(wall: Variant, back: Variant, lip: Variant) -> Dictionary:
	return Places.recipe(11,0,512,{"families":{"works":1.0},"catalogue":{
		"styles":{"scaled":{"base":"concrete","wall":wall,"back":back,"slab":lip}},
		"kinds":{"works":{"landform":"plain","variants":{"one":{"rules":[
			{"id":"house","module":"hold","on":"ground","take":"fill","style":"scaled","set":{"open":0.6,"height":150}}]}}}}}})

static func value_at(cells: PackedByteArray, width: int, at: Vector2i) -> int:
	var i := (at.y*width+at.x)*3
	return cells.decode_u16(i) | cells[i+2] << 16

func run() -> void:
	liquids()
	if check(Places.available(),"the native library offers GEN Places"): await works()
	print("GEN_PLACES_WIDE ",JSON.stringify({"checks":checks,"failures":failures}))
	quit(0 if failures.is_empty() else 1)

# A start written before the new solid stock names an older catalogue with the same liquids. It opens; any other name is refused.
func liquids() -> void:
	var bridge: Object = ClassDB.instantiate(&"CyberDemoBridge")
	var now: PackedInt32Array = bridge.default_liquid_policy()
	for count: int in Setup.SAME_LIQUIDS:
		var start: Dictionary = JSON.parse_string(JSON.stringify(Setup.for_save(Setup.fresh(now,Vector2i(512,512)))))
		var named: PackedByteArray = str(Setup.SAME_LIQUIDS[count]).hex_decode()
		for i: int in 16: start.liquid_policy[3+i] = (named[i*4] << 24 | named[i*4+1] << 16 | named[i*4+2] << 8 | named[i*4+3]) << 32 >> 32
		var old := PackedInt32Array(start.liquid_policy)
		check(not bridge.validate_liquid_policy(old).get("accepted",true),"the %d-material policy is strictly refused as it is" % count)
		check(Setup.decode_start(start).is_empty() and PackedInt32Array(start.liquid_policy) == now,"a start from the %d-material catalogue opens" % count)
		old[3] ^= 1
		start.liquid_policy = Array(old)
		Setup.renew_liquids(start.liquid_policy)
		check(PackedInt32Array(start.liquid_policy) == old,"an unknown catalogue is not renewed")

func works() -> void:
	# Refused by name before anything is made of it, never bent into something near.
	for bad: Array in [[["boiler-scale",82],"finish 82 does not belong to boiler-scale"],[329,"there is no material 329"],[4352,"there is no material 4352"],["boiler-skale","unknown material `boiler-skale`"]]:
		check(bad[1] in str(Places.generate(recipe(bad[0],"steel-plate","steel-plate")).get("error","")),"%s is refused / %s" % bad)
	var old := recipe("steel-plate","steel-plate","steel-plate")
	old.places["planner"] = 2
	check("planner 2" in str(Places.generate(old).get("error","")),"a recipe of another planner is not continued")
	check(Places.earlier({"places":{"x":0}}) and Places.earlier({"places":{"x":0,"planner":2}}),"a start without a stamp counts as earlier")
	var made := Places.generate(recipe(["boiler-scale",81],[260,82],["steel-plate",6]))
	if not check(not made.has("error"),"a place of new stock / "+str(made.get("error",""))): return
	check(int(made.recipe.places.planner) == Places.PLANNER,"the recipe says which planner laid it out")
	# Where each of the three stands on Play, and the frost panel on the layer behind.
	var width: int = made.extent.x
	var found := {}
	for y: int in range(4,1020): for x: int in range(4,width-4):
		var v := value_at(made.play,width,Vector2i(x,y))
		if v in [SCALE,PLATE] and not found.has(v) and value_at(made.play,width,Vector2i(x+3,y+3)) == v: found[v] = Vector2i(x+1,y+1)
	if not check(found.has(SCALE) and found.has(PLATE),"the walls and floors are the stock asked for / "+str(found)): return
	var frost := Vector2i(-1,-1)
	for i: int in range(0,made.scripted.size(),5): if made.scripted[i+4] == FROST and made.scripted[i+2] > 4: frost = Vector2i(made.scripted[i]+1,made.scripted[i+1])
	if not check(frost.x >= 0,"the back wall is coated frost block"): return
	root.size = Vector2i(1280,800)
	set_meta("cybersand_feature","shared_workbench")
	host = load("res://main.tscn").instantiate()
	root.add_child(host)
	current_scene = host
	if not await until(func() -> bool: return host.shared_workbench != null,"the Workbench"): return
	wb = host.shared_workbench
	if not await until(settled,"the first canvas"): return
	if not host.paused: wb.toggle_pause()
	await until(func() -> bool: return host.paused and settled(),"pause")
	var serial: int = host._microscenario_request_serial
	if not check(Places.install(wb,made),"install / "+str(wb.message)): return
	if not await until(func() -> bool: return host._microscenario_request_serial != serial and settled(),"the place opens"): return
	# Read back from the World itself, every cell of it.
	var live := await plane()
	var wrong := 0
	for i: int in range(0,live.size(),3): if live.decode_u16(i) != made.play.decode_u16(i) or live[i+2] != made.play[i+2]: wrong += 1
	check(live.size() == made.play.size() and wrong == 0,"%d cells of the live World differ from the plan" % wrong)
	for v: int in found: check(value_at(live,width,found[v]) == v,"%d / %d is there" % [v & 65535,v >> 16])
	var rear := visible_rear(made,frost)
	check(wb.strata.layer_owner.paint_at("scripted",rear) == FROST,"coated frost block on the layer behind / %d" % wb.strata.layer_owner.paint_at("scripted",rear))
	# Save, open something else, open it again.
	check(wb.save_setup(),"save / "+str(wb.message))
	var file := Setup._path(str(wb._name.text))
	serial = host._microscenario_request_serial
	wb.load_setup()
	if not await until(func() -> bool: return host._microscenario_request_serial != serial and settled(),"it opens again"): return
	check((await plane()) == live,"every cell and finish came back from the file")
	check(wb.strata.layer_owner.paint_at("scripted",rear) == FROST,"and the layer behind")
	check(int(wb.applied.gen_places.places.planner) == Places.PLANNER,"and the planner it came from")
	if file.begins_with("user://"): DirAccess.remove_absolute(file)
	await behaviour(found)

# The topmost rectangle over a cell is the one that shows.
func visible_rear(made: Dictionary, near: Vector2i) -> Vector2i:
	for d: int in 400:
		var at := near+Vector2i(d%20,d/20)
		var top := 0
		for i: int in range(0,made.scripted.size(),5): if Rect2i(made.scripted[i],made.scripted[i+1],made.scripted[i+2],made.scripted[i+3]).has_point(at): top = made.scripted[i+4]
		if top == FROST: return at
	return near

# Steam turns boiler scale to limestone and drops the finish with it. The old plate beside it does not care.
func behaviour(found: Dictionary) -> void:
	var stamp := PackedInt32Array()
	var at := Vector2i(200,40)
	for y: int in 6: for x: int in 24: stamp.append_array([at.x+x,at.y+y,SCALE if x < 12 else PLATE])
	for x: int in 24: stamp.append_array([at.x+x,at.y+6,22])
	check(wb.paint_editor.commit_cells(stamp,"Scale and plate over steam"),"paint the trial / "+str(wb.message))
	await until(func() -> bool: return not wb.paint_editor.busy() and settled(),"the trial lands")
	var before := await plane()
	var width := Setup.extent_of(wb.applied).x
	check(value_at(before,width,at) == SCALE and value_at(before,width,at+Vector2i(12,0)) == PLATE,"both stand as painted")
	var tick: int = host.latest_snapshot.tick_index
	wb.toggle_pause()
	await until(func() -> bool: return host.latest_snapshot.tick_index >= tick+90,"90 turns",60.0)
	wb.toggle_pause()
	await until(func() -> bool: return host.paused and settled(),"pause again")
	var after := await plane()
	var lime := 0
	var plate := 0
	for x: int in 12:
		lime += int(value_at(after,width,at+Vector2i(x,5)) == 38)
		plate += int(value_at(after,width,at+Vector2i(12+x,5)) == PLATE)
	check(lime >= 6,"steam makes limestone of boiler scale: %d of 12" % lime)
	check(plate == 12,"and leaves the plate and its finish alone: %d of 12" % plate)
	check(value_at(after,width,found[SCALE]) == SCALE,"scale without steam stays as it was")

func plane() -> PackedByteArray:
	var asked: Dictionary = wb.request_flatten()
	if not check(asked.get("status") != "refused","read the plane / "+str(asked)): return PackedByteArray()
	await until(func() -> bool: return not wb.is_flatten_pending(),"read the plane")
	return wb._material_baseline.cells
