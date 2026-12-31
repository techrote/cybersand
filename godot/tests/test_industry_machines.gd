extends SceneTree

# Real native material and actor mask controls.
const Machines = preload("res://scripts/industry_machines.gd")
const MachinePanel = preload("res://scripts/industry_machine_panel.gd")
const Liquids = preload("res://scripts/workbench_liquid_equipment.gd")
const Stock = preload("res://scripts/industry_stock.gd")
const Coupling = preload("res://scripts/rigid_body_coupling.gd")
const SIZE := Vector2i(1024,1024)
const DT := 1.0/60.0
var world: Object
var stock: RefCounted
var plant: RefCounted
var liquid: RefCounted
var checks := 0
var failures := 0
var frame := {"actors":[],"suspended":false}


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		push_error("INDUSTRY MACHINES "+label)
	return ok


func row(id: int, kind: String, x: int, options: Dictionary = {}) -> Dictionary:
	return Machines.unit(id,kind,Vector2i(x,120),options)


func reset(units: Array) -> bool:
	if not check(world.diagnostic_reset({"workers":1}),"native World"): return false
	stock = Stock.new()
	var bins := Stock.defaults()
	bins.start = {"28":31,"3":2}
	check(stock.install(0,{"mode":"finite","stock":bins},world),"install finite material bins")
	liquid = Liquids.new()
	var equipment := Liquids.empty_config()
	equipment.valves = [[88,103,1,4]]
	liquid.command(world,{"command":"configure","config":equipment,"serial":1},SIZE)
	check(liquid.configured,"installed liquid device")
	for x: int in range(80,350): world.emit_disc(x,122,0,58)
	var plan := Machines.fresh()
	plan.units = units
	plan.next_id = units.size()+1
	plant = Machines.new()
	var error: String = plant.configure(plan,SIZE)
	return check(error.is_empty(),"plan · "+error)


func step(count := 1) -> void:
	for i: int in count:
		liquid.before_tick(world)
		plant.advance(DT,world,stock,frame,liquid)


func view(id: int) -> Dictionary:
	for u: Dictionary in plant.snapshot().units:
		if u.id == id: return u
	return {}


func act(action: String, x: int, kind := "stone_grinder") -> Dictionary:
	return plant.operate("machine_"+action,{"actor_id":0,"position":Vector2(x,113),"aim":Vector2.RIGHT,
		"machine_kind":kind},world,stock)


func network() -> void:
	if not reset([row(1,"switch",100,{"enabled":false,"drive":"valve:0"}),
		row(2,"hopper",120,{"stored":3,"material":13,"flow":"out","links":[1],"period":1}),
		row(3,"stone_grinder",126,{"period":1}),row(4,"transfer",132,{"period":1}),
		row(5,"hopper",138,{"flow":"in","period":1}),
		row(6,"hopper",154,{"material":23,"stored":2,"flow":"out","links":[1],"when":"none","period":1})]): return
	step()
	check(view(2).state=="interlocked" and view(2).stored==3,"closed branch preserves supply")
	check(world.material_at(157,121)==23 and view(6).stored==1,"inverted branch dispenses native Salt")
	check(world.material_at(88,104)==58,"real closed liquid gate")
	check(act("use",99).accepted,"operate reachable switch")
	world.emit_disc(129,121,0,7)
	step(2)
	check(world.material_at(88,104)==0,"switch drives original Workbench valve")
	check(world.material_at(123,121)==13 and view(3).state=="blocked_output" and view(3).stock==16,"blocked product preserves Stone and cycles")
	world.emit_disc(129,121,0,0)
	step()
	check(view(2).stored==2 and view(3).cycles==1 and view(4).cycles==1 and view(5).stored==1,"supply, grind, transport, store")
	check(view(6).state=="interlocked" and view(6).stored==1,"inverted interlock closes")
	world.emit_disc(100,120,0,0)
	step(3)
	check(view(1).damage==1 and view(2).state=="disconnected" and view(6).state=="disconnected","broken interlock fails both branches closed")
	check(view(5).stored==1 and world.material_at(88,104)==58,"lost drive closes valve")
	check(act("repair",99).accepted and stock.get_amount(0,28)==30,"one Metal repairs one missing cell")
	step(4)
	check(view(5).stored==3 and view(3).stock==13 and view(3).state=="missing_feed","accepted throughput resumes once")
	world.emit_disc(126,122,0,0)
	step()
	check(view(3).state=="unsupported","severed footing")
	world.emit_disc(126,122,0,58)
	step()
	check(view(3).state!="unsupported" and view(3).cycles==3,"support restored without new allowance")
	var before: Dictionary = plant.snapshot()
	frame.suspended = true
	plant.advance(DT,world,stock,frame,liquid)
	frame.suspended = false
	check(before==plant.snapshot(),"pause freezes clocks")
	before.units[0].cell[0] = 0
	check(view(1).cell[0]==100,"snapshot arrays copied")


func recovery() -> void:
	if not reset([]): return
	step()
	check(act("place",100).accepted and stock.get_amount(0,28)==16,"separate placed processor spends exactly 15 Metal")
	var pos: Vector2i = Machines.point(view(1).cell)
	world.emit_disc(pos.x-3,121,0,13)
	step()
	var saved := view(1)
	check(saved.stock==15 and saved.cycles==1,"processor spent one cycle")
	check(act("recover",100).accepted and world.material_at(pos.x,120)==0,"recover removes physical frame")
	step(12)
	check(view(1).remaining==saved.remaining and view(1).state=="packed","packed wear retained")
	check(act("place",160).accepted,"move exact recovered module")
	var moved := view(1)
	check(moved.generation==3 and moved.stock==15 and moved.cycles==1 and moved.cell!=saved.cell
		and plant.snapshot().units.size()==1 and stock.get_amount(0,28)==16,"new site, same identity and resources")
	check(act("place",210,"hopper").accepted,"two independent installations")
	check(act("place",255,"switch").reason=="need_metal","insufficient stock refusal")
	check(world.material_at(266,120)==0 and stock.get_amount(0,28)==1,"refusal does not mint a frame")
	world.emit_disc(166,115,2,58)
	check(act("recover",160).reason=="no_machine_in_reach","cannot pack through a wall")


func belt_and_sensor() -> void:
	if not reset([row(1,"sensor",100,{"material":3}),row(2,"conveyor",120,{"links":[1],"period":1})]): return
	world.emit_disc(116,118,0,2)
	step()
	check(plant.snapshot().belts.is_empty() and world.material_at(116,118)==2,"dry interlock holds native cargo")
	world.emit_disc(97,121,0,3)
	step(8)
	check(plant.snapshot().belts.size()==1 and world.material_at(124,118)==2,"wet sensor runs the belt across eight real cells")
	world.emit_disc(125,118,0,58)
	step()
	check(world.material_at(124,118)==2 and view(2).state=="blocked_output","blocked belt end")
	world.emit_disc(125,118,0,0)
	step()
	check(world.material_at(125,118)==2 and world.material_at(124,118)==0,"cargo physically discharged")


func lamp_feedback() -> void:
	if not reset([row(1,"hopper",114,{"material":3,"stored":1,"flow":"out"}),
		row(2,"sensor",122,{"sensor":"lamp"}),
		row(3,"hopper",144,{"material":2,"stored":1,"flow":"out","links":[2]})]): return
	world.emit_disc(118,121,0,224) # Moist Cell
	world.emit_disc(119,121,0,231) # Signal Lamp
	step()
	check(world.material_at(117,121)==3 and not view(2).signal and view(3).stored==1,"feed initially wet, lamp still dark")
	var level := 0
	for i: int in 80:
		if not world.simulation_tick(): break
		step()
		if view(3).stored==0:
			level = int(world.inspect_pressure_cell(Vector2i(119,121)).state_a)
			break
	check(level>=48 and view(2).signal and world.material_at(147,121)==2,
		"native Water -> Moist Cell -> lit Signal Lamp -> linked Sand outlet")
	world.emit_disc(119,121,0,0)
	step()
	check(not view(2).signal and view(3).state=="interlocked","cut lamp feed disables consumer")


func modes_and_masks() -> void:
	if not reset([row(1,"stone_grinder",100,{"period":1}),row(2,"glass_kiln",120,{"mode":"extended","period":1}),
		row(3,"stone_grinder",140,{"mode":"persistent"}),row(4,"hopper",165,{"material":3,"flow":"in"})]): return
	world.emit_disc(97,121,0,13)
	world.emit_disc(117,121,0,2)
	var states := PackedFloat32Array()
	Coupling.append_input(states,1,Vector2(103.5,121.5),0.0,Vector2.ONE,Vector2.ZERO,0.0,1.0,1)
	world.prepare_rigid_body_coupling(states,false)
	step()
	check(view(1).state=="blocked_output" and world.stored_material_at(97,121)==13,"composed outlet mask stops work")
	check(view(2).state=="no_catalyst" and world.material_at(117,121)==2,"no catalyst, no spend")
	world.prepare_rigid_body_coupling(PackedFloat32Array(),false)
	world.emit_disc(120,117,0,6)
	step()
	check(world.material_at(123,121)==36 and view(2).stock==63,"extended kiln and native molten product")
	for i: int in 16:
		world.emit_disc(97,121,0,13)
		world.emit_disc(103,121,0,0)
		step()
	check(view(1).stock==0 and view(1).cycles==16 and world.stored_material_at(97,121)==13,
		"depleted machine remains inert without consuming feed")
	var amount: int = stock.get_amount(0,3)
	check(act("load",165).accepted and view(4).stored==1 and stock.get_amount(0,3)==amount-stock.water_unit,"one full native Water unit in")
	check(act("unload",165).accepted and view(4).stored==0 and stock.get_amount(0,3)==amount,"one full unit out")
	check(not act("unload",165).accepted and stock.get_amount(0,3)==amount,"empty withdrawal refuses")
	step(2700)
	check(view(1).remaining==0 and view(2).remaining>0 and view(3).remaining==-1,"finite, extended and persistent lifetime")


func safeguards() -> void:
	if not reset([row(1,"switch",100,{"drive":"valve:1"}),
		row(2,"hopper",120,{"links":[1],"stored":2,"flow":"out"}),
		row(3,"hopper",130,{"links":[1],"when":"none","stored":2,"flow":"out"}),
		row(4,"hopper",140,{"material":3,"flow":"in","period":1}),
		row(5,"firewarden",160,{"period":1}),
		row(6,"firewarden",190,{"mode":"persistent","period":1}),
		row(7,"brine_splitter",220,{"period":1}),
		row(8,"hopper",243,{"links":[2],"when":"none","stored":1,"flow":"out"})]): return
	world.emit_disc(157,117,0,6)
	world.emit_disc(187,117,0,6)
	world.water_experiment_fill_rect(Vector2i(137,121),Vector2i.ONE,127,0)
	world.emit_disc(217,121,0,24)
	world.emit_disc(217,120,0,24)
	world.emit_disc(223,120,0,13)
	step()
	check(view(1).state=="disconnected" and view(2).state=="disconnected" and view(3).state=="disconnected"
		and view(2).stored==2 and view(3).stored==2,"missing drive disables both branches before sampling")
	check(view(8).state=="disconnected" and view(8).stored==1 and act("use",100).reason=="disconnected",
		"cascaded inverters cannot confuse a broken circuit with a low state")
	check(view(4).state=="partial_water" and view(4).stored==0 and world.inspect_pressure_cell(Vector2i(137,121)).state_a==127,
		"partial Water remains in the inlet")
	check(view(5).stock==11 and world.material_at(163,121)==3 and act("load",160).reason=="no_storage",
		"finite Firewarden only uses its sealed Water pulses")
	check(view(6).state=="empty" and world.material_at(193,121)==0 and act("load",190).accepted,
		"persistent Firewarden requires real Water")
	check(view(7).state=="blocked_output" and world.material_at(223,121)==0
		and world.material_at(217,121)==24 and world.material_at(217,120)==24,"second product blocked refuses whole recipe")
	world.emit_disc(223,120,0,0)
	step()
	check(view(6).cycles==1 and view(6).stored==0 and world.material_at(193,121)==3,"persistent pulse consumes one cell")
	check(view(7).cycles==1 and world.material_at(223,121)==3 and world.material_at(223,120)==23
		and world.material_at(217,121)==0 and world.material_at(217,120)==0,"both feeds and both products committed")
	world.emit_disc(190,120,0,13)
	step()
	check(act("repair",190).reason=="clear_damage" and stock.get_amount(0,28)==31
		and world.material_at(190,120)==13,"repair refuses a foreign material")
	check(act("recover",190).reason=="repair_first" and act("use",190).reason=="damaged","damaged unit refuses operation and pack")


func living_materials() -> void:
	var cargo := [214,216,236,233,224,231,238]
	var units := [row(1,"hopper",100,{"flow":"in","material":236,"period":1,"inlet":[-4,0]})]
	for i: int in cargo.size():
		var m: int = cargo[i]
		units.append(row(i+2,"hopper",130+18*i,{"flow":"in","material":m,"period":1}))
	if not reset(units): return
	for i: int in cargo.size(): world.emit_disc(127+18*i,121,0,cargo[i])
	step()
	for i: int in cargo.size():
		check(view(i+2).stored==1 and act("unload",130+18*i).accepted and stock.get_amount(0,cargo[i])==1,
			"native material to hopper to hand bin "+str(cargo[i]))
	world.emit_disc(96,122,0,215)
	world.emit_disc(96,121,0,236)
	world.emit_disc(94,121,0,58)
	world.emit_disc(95,121,0,3)
	for i: int in 220:
		if not world.simulation_tick(): break
		if world.stored_material_at(96,120)==236: break
	step()
	check(view(1).state=="used_living_cell" and view(1).stored==0 and world.stored_material_at(96,120)==236
		and world.inspect_pressure_cell(Vector2i(96,120)).state_a==1,"grown Trellis segment cannot be repacked as a fresh root")


func terminal_signal() -> void:
	if not reset([row(1,"stone_grinder",100,{"period":1}),
		row(2,"hopper",106,{"flow":"in","links":[1],"period":1})]): return
	# Leave exactly one operation. The idle turn between deliveries means
	# the last receiver cannot rely on a still-high earlier signal.
	for i: int in 15:
		world.emit_disc(97,121,0,13)
		step(2)
	check(view(2).stored==15 and view(1).stock==1,"fifteen isolated deliveries")
	world.emit_disc(97,121,0,13)
	step()
	check(view(1).stock==0 and view(1).signal and view(2).stored==15
		and world.stored_material_at(103,121)==2,"final batch awaits next sample")
	world.emit_disc(97,121,0,13)
	step()
	check(view(1).state=="exhausted" and not view(1).active and view(2).stored==16
		and world.stored_material_at(103,121)==0,"last accepted operation reaches its receiver")
	world.emit_disc(103,121,0,2)
	step(2)
	check(view(1).cycles==16 and view(2).stored==16 and view(2).state=="disconnected"
		and world.stored_material_at(97,121)==13 and world.stored_material_at(103,121)==2,
		"no replay or extra spend after final delivery")
	# The timer can expire on the same boundary as the signal. A physical
	# cut still wins over an otherwise valid pending delivery.
	if not reset([row(1,"stone_grinder",100,{"period":1}),
		row(2,"hopper",106,{"flow":"in","links":[1],"period":1}),
		row(3,"stone_grinder",130,{"period":1}),
		row(4,"hopper",136,{"flow":"in","links":[3],"period":1})]): return
	step(2698)
	world.emit_disc(97,121,0,13)
	world.emit_disc(127,121,0,13)
	step()
	world.emit_disc(130,120,0,0)
	step()
	check(view(1).state=="expired" and view(2).stored==1,"last installation turn publishes its result")
	check(view(3).state=="damaged" and view(4).state=="disconnected" and view(4).stored==0
		and world.stored_material_at(133,121)==2,"fresh damage overrides the pending signal")


func protect_frames() -> void:
	if not reset([row(1,"hopper",100,{"flow":"in","material":28,"inlet":[4,0],"period":1}),
		row(2,"switch",106),
		row(3,"hopper",112,{"flow":"out","material":3,"stored":1,"links":[2],"period":1}),
		row(4,"transfer",130,{"material":28,"inlet":[6,2],"period":1}),
		row(5,"switch",136),
		row(6,"metal_reclaimer",155,{"inputs":[28,28],"outputs":[13],"inlet":[5,0],"period":1}),
		row(7,"switch",162)]): return
	world.emit_disc(136,122,0,28)
	step()
	check(view(1).state=="protected_frame" and view(1).stored==0 and world.stored_material_at(104,120)==28
		and view(3).cycles==1,"hopper cannot eat a live switch during its signal")
	check(view(4).state=="protected_support" and view(4).cycles==0 and world.stored_material_at(136,122)==28
		and world.stored_material_at(133,121)==0,"transfer leaves another unit's footing in Play")
	check(view(6).state=="protected_frame" and view(6).stock==16 and world.stored_material_at(160,120)==28
		and world.stored_material_at(158,121)==0,"processor cannot reclaim a frame")
	check(act("recover",103).accepted and view(2).packed_by==0,"operator can still pack a protected frame")
	world.emit_disc(104,120,0,28)
	step()
	check(view(1).stored==1 and world.stored_material_at(104,120)==0 and view(3).state=="disconnected",
		"packing releases old addresses for ordinary material")
	check(act("place",95,"switch").accepted and view(2).cell==[106,120],"put the original switch back")
	step()
	check(view(1).stored==1 and view(1).state=="protected_frame" and view(2).damage==0,
		"reinstalled frame immediately protected")
	world.emit_disc(104,120,0,0)
	step()
	check(view(2).state=="damaged" and view(3).state=="disconnected" and act("repair",103).accepted,
		"external cutting and paid repair still act on real Metal")


func protect_belt_footing() -> void:
	if not reset([row(1,"conveyor",120,{"period":1,"material":28}),
		Machines.unit(2,"switch",Vector2i(122,116))]): return
	# The first Metal cell doubles as the footing of an overhead switch.
	for x: int in range(122,125): world.emit_disc(x,118,0,28)
	step()
	check(view(2).active and world.stored_material_at(122,118)==28 and world.stored_material_at(123,118)==0
		and world.stored_material_at(125,118)==28,"belt packet ends before a protected support")
	step()
	check(view(1).cycles==1 and view(1).state=="protected_support" and view(2).active,
		"belt cannot take the support as the leading cargo cell")


func bounded() -> void:
	var units := []
	for i: int in Machines.MAX_UNITS: units.append(row(i+1,"hopper",100+i*7,{"flow":"out","stored":2,"period":1}))
	if not reset(units): return
	for i: int in 5:
		step()
		var snap: Dictionary = plant.snapshot()
		check(not snap.held and snap.reads<=Machines.MAX_READS and snap.writes<=Machines.MAX_WRITES,
			"per-turn bound during simultaneous installation")
	for unit: Dictionary in plant.snapshot().units:
		if not unit.built or unit.stored!=1 or unit.cycles!=1:
			check(false,"deferred frame installs exactly once")
			return
	check(true,"full-capacity plan catches up without duplicate stock")


func authoring() -> void:
	var plan := Machines.fresh()
	var panel := MachinePanel.new()
	panel.size = Vector2(870,400)
	root.add_child(panel)
	for kind: String in Machines.KINDS:
		panel.pick(Vector2i(100+12*panel.value().units.size(),120))
		panel._kind.select(Machines.KINDS.find(kind))
		panel._add()
		await process_frame
		await process_frame
		var size := panel.get_combined_minimum_size()
		if kind in ["switch","sensor"]:
			var labels := []
			for label: Label in panel._fields.find_children("*","Label",true,false): labels.append(label.text)
			check("Life" not in labels and "Ticks" not in labels and "Outlet X" not in labels,"hide inactive fields for "+kind)
		check(size.x<=870 and size.y<=400,"compact "+kind+" at "+str(size))
	plan = panel.value()
	var imported: Dictionary = JSON.parse_string(JSON.stringify(plan))
	check(Machines.problem(imported,SIZE).is_empty(),"all kinds validate after JSON / "+Machines.problem(imported,SIZE))
	check(Machines.canonical(imported)==plan,"all fields round trip")
	panel.configure(imported)
	check(panel.value()==plan,"panel reads canonical copy")
	panel.pick(Vector2i(250,150))
	panel._move()
	check(panel.value().units[0].cell==[250,150] and plan.units[0].cell==[100,120],"move retains stable ID in copied draft")
	panel.free()
	for pair: Array in [["period",0],["cell",[2,0]],["inlet",[0,0]],["links",[1]],["links",[997]],
			["capacity",2.5],["extra",1],["outputs",[3,3]],["kind","unknown"],["stored",1]]:
		var bad := plan.duplicate(true)
		bad.units[0][pair[0]] = pair[1]
		check(not Machines.problem(bad,SIZE).is_empty(),"bad field "+str(pair))


func run() -> void:
	world = ClassDB.instantiate(&"CyberNativeCellWorld")
	network()
	recovery()
	belt_and_sensor()
	lamp_feedback()
	modes_and_masks()
	safeguards()
	living_materials()
	terminal_signal()
	protect_frames()
	protect_belt_footing()
	bounded()
	await authoring()
	print("INDUSTRY_MACHINES checks=%d failures=%d" % [checks,failures])
	quit(1 if failures else 0)
