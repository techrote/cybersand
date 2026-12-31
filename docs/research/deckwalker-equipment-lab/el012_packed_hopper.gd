extends SceneTree
# EL012: game-only finite stocked module relocation and owner/bin custody.
const Machines = preload("res://scripts/industry_machines.gd")
const Stock = preload("res://scripts/industry_stock.gd")
const SIZE := Vector2i(256,256)
const AREA := Rect2i(Vector2i.ZERO,SIZE)
const WATER := 3
const METAL := 28
const WALL := 58
const A := 11
const B := 22
const FULL := 255
var world: Object
var stock: RefCounted
var plant: RefCounted
var checks := 0
var failures := 0
var label := ""
var metal_b := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, why: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		push_error("EL012 "+label+" "+why)

func paint(p:Vector2i,m:int) -> void:
	world.emit_disc(p.x,p.y,0,m)

func view() -> Dictionary:
	return plant.snapshot().units[0]

func act(action:String,owner:int,x:int) -> Dictionary:
	return plant.operate("machine_"+action,{"actor_id":owner,"position":Vector2(x,113),"aim":Vector2.RIGHT,"machine_kind":"hopper"},world,stock)

func world_water() -> int:
	return int(world.water_experiment_observation(AREA.position,AREA.size).water_integer)

func frame_metal(box:Rect2i) -> int:
	var n:=0
	for y:int in range(box.position.y,box.end.y):
		for x:int in range(box.position.x,box.end.x):
			n+=int(world.stored_material_at(x,y)==METAL)
	return n

func census() -> void:
	check(plant.snapshot().units.size()==1,"one registered unit")
	check(view().id==1 and view().stored>=0 and view().stored<=view().capacity,"stable identity and bounded slots")
	check(stock.get_amount(A,WATER)+stock.get_amount(B,WATER)+FULL*int(view().stored)+world_water()==5*FULL,"exact total native World plus hopper plus actor bins")
	check(stock.get_amount(A,METAL)==0 and stock.get_amount(B,METAL)==metal_b,"no minted construction stock")

func step(count:int=1) -> void:
	for i:int in count:
		plant.advance(1.0/60.0,world,stock,{"actors":[],"suspended":false})
		check(world.simulation_tick(),"real World turn")
		census()

func setup(b_metal:int=0) -> void:
	check(world.diagnostic_reset({"workers":1,"extent":SIZE}),"reset")
	world.set_simulation_window_enabled(true)
	world.set_simulation_window(Vector2i.ZERO,SIZE,0,0)
	for x:int in range(30,191):
		paint(Vector2i(x,122),WALL)
	# The second site lies in a long dry catch basin bounded above the world floor.
	for x:int in range(125,192): paint(Vector2i(x,150),WALL)
	for y:int in range(122,151):
		paint(Vector2i(125,y),WALL)
		paint(Vector2i(191,y),WALL)
	stock=Stock.new()
	var bins:=Stock.defaults()
	bins.hold=1
	bins.start={"3":1}
	check(stock.install(A,{"mode":"finite","stock":bins},world),"install A")
	var b_bins:=bins.duplicate(true)
	metal_b=b_metal
	if b_metal>0:
		b_bins.hold=b_metal
		b_bins.start["28"]=b_metal
	check(stock.install(B,{"mode":"finite","stock":b_bins},world),"install B")
	check(stock.water_unit==FULL,"native unit")
	var plan:=Machines.fresh()
	plan.next_id=2
	plan.units=[Machines.unit(1,"hopper",Vector2i(80,120),{"material":WATER,"stored":3,"capacity":4,"flow":"out","enabled":false,"mode":"finite","period":1})]
	plant=Machines.new()
	check(plant.configure(plan,SIZE).is_empty(),"authored finite plan")
	step()

func trial(mode:String) -> void:
	label=mode
	setup()
	var old:=view().duplicate(true)
	var old_box:Rect2i=old.box
	check(frame_metal(old_box)==15 and old.stored==3,"initial real frame and stock")
	# A view-only staged pose: not actor locomotion.
	var a:=act("recover",A,75)
	check(a.accepted and a.generation==2 and a.changed_cells==15,"owner packs physical frame")
	check(frame_metal(old_box)==0 and view().packed_by==A and view().stored==3,"exact frame removal and retained stock")
	step(8)
	check(view().remaining==old.remaining and view().cycles==old.cycles and view().stock==old.stock and view().state=="packed","packed clocks and inventory retained")
	check(act("unload",B,75).reason=="no_machine_in_reach","other actor cannot unload a packed unit")
	check(act("place",B,150).reason=="need_metal","other actor cannot redeploy owner's unit")
	check(act("place",A,210).reason=="no_clear_support","owner cannot place without physical support")
	check(view().generation==2 and view().packed_by==A,"failed placement does not advance generation")
	census()
	a=act("place",A,150)
	check(a.accepted and a.generation==3 and a.changed_cells==15,"owner redeploys on real footing")
	var moved:=view().duplicate(true)
	var moved_box:Rect2i=moved.box
	var outlet:Vector2i=moved.outlet
	check(moved.id==old.id and moved.cell!=old.cell and moved.packed_by==-1,"same unit at new site")
	check(moved.remaining==old.remaining and moved.cycles==old.cycles and moved.stock==old.stock and moved.stored==3,"exact state survives move")
	check(frame_metal(old_box)==0 and frame_metal(moved_box)==15,"only new frame exists")
	check(act("unload",B,150).reason=="no_room","nearby full actor bin rejects unload")
	check(act("load",A,150).accepted and view().stored==4 and stock.get_amount(A,WATER)==0,"load one whole native packet")
	check(act("load",A,150).reason=="full","capacity refusal before withdrawal")
	check(act("unload",A,150).accepted and view().stored==3 and stock.get_amount(A,WATER)==FULL,"exact native packet back")
	check(act("load",A,150).accepted and view().stored==4 and stock.get_amount(A,WATER)==0,"reinsert one packet")
	census()
	paint(outlet,WALL)
	check(act("use",A,150).accepted,"enable moved module")
	step(5)
	check(view().stored==4 and view().cycles==0 and view().state=="blocked_output" and world_water()==0,"blocked moved outlet retains all stock")
	if mode=="clear":
		# Clear a delivery path through the support line, not the machine's own footing.
		paint(outlet,0)
		paint(outlet+Vector2i.DOWN,0)
	step(40)
	if mode=="clear":
		check(view().stored==0 and view().cycles==4 and view().stock==old.stock-4 and world_water()==4*FULL,"finite four-packet native discharge after clear")
	else:
		check(view().stored==4 and view().cycles==0 and world_water()==0,"matched blocked control never discharges")
	print(JSON.stringify({"mode":mode,"old":old.cell,"moved":moved.cell,"old_generation":old.generation,"new_generation":view().generation,"packed_remaining":old.remaining,"stored":view().stored,"cycles":view().cycles,"stock":view().stock,"world":world_water(),"A":stock.get_amount(A,WATER),"B":stock.get_amount(B,WATER),"tick":world.get_tick_index(),"state":view().state}))

func ownership() -> void:
	label="paid_fresh"
	setup(15)
	var old_box:Rect2i=view().box
	var packed:=act("recover",A,75)
	check(packed.accepted and packed.id==1 and packed.generation==2,"pack exact original")
	var fresh:=act("place",B,105)
	check(fresh.accepted and fresh.id==2 and fresh.generation==1,"different owner pays for separate unit")
	var units:Array=plant.snapshot().units
	check(units.size()==2 and units[0].packed_by==A and units[0].stored==3 and units[1].stored==0 and units[1].material==2,"no theft of packed water or identity")
	check(stock.get_amount(B,METAL)==0 and frame_metal(old_box)==0 and frame_metal(units[1].box)==15,"exact paid new frame")
	var moved:=act("place",A,150)
	units=plant.snapshot().units
	check(moved.accepted and moved.id==1 and moved.generation==3 and units[0].stored==3 and units[1].stored==0,"original owner can separately deploy retained stock")
	plant.advance(1.0/60.0,world,stock,{"actors":[],"suspended":false})
	check(world.simulation_tick(),"native World step after dual placement")
	units=plant.snapshot().units
	check(units.size()==2 and frame_metal(units[0].box)==15 and frame_metal(units[1].box)==15 and frame_metal(old_box)==0,"two distinct surviving physical frames")
	check(stock.get_amount(A,WATER)+stock.get_amount(B,WATER)+FULL*int(units[0].stored)+world_water()==5*FULL,"water custody survives fresh purchase")
	print(JSON.stringify({"mode":label,"ids":[units[0].id,units[1].id],"generations":[units[0].generation,units[1].generation],"materials":[units[0].material,units[1].material],"stored":[units[0].stored,units[1].stored],"cells":[units[0].cell,units[1].cell],"B_metal":stock.get_amount(B,METAL),"world":world_water()}))

func run() -> void:
	if not ClassDB.class_exists(&"CyberNativeCellWorld"):
		push_error("EL012 native World absent")
		quit(1)
		return
	world=ClassDB.instantiate(&"CyberNativeCellWorld")
	for mode:String in ["clear","blocked"]: trial(mode)
	ownership()
	print("EL012 checks=%d failures=%d" % [checks,failures])
	quit(0 if failures==0 else 1)
