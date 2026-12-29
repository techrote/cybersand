extends Control

## Collapse Theatre: a tower of real material comes down while its liquids and
## reactions keep running. Nobody plays it. The viewer watches, pauses, steps,
## slows it, restarts it, or takes the camera, and the World stays an ordinary
## editable Workbench World throughout.
##
## Nothing here moves a body. It does three things between completed turns:
##   - asks the load model which joint gives next, and cuts it for real
##   - breaks a piece along its own crack lines when a blow is hard enough
##   - hands pieces that have come to rest back to the World
## Every blow is read from the momentum the pieces really lost.
const Setup = preload("res://scripts/workbench_setup.gd")
const Model = preload("res://scripts/workbench_structure_model.gd")
const Crew = preload("res://scripts/workbench_collapse_crew.gd")
static var Coherent: Array = preload("res://scripts/workbench_mechanical_material.gd").COHERENT_MATERIAL_IDS
const FILE := "res://data/collapse/theatre.json"
const META := &"cybersand_collapse_theatre"
const TINT := Color("ff8a4c")
const BODY_CHOICES: Array[int] = [16,24,32,48,64,96,128]
const BODIES := 48         # Loose pieces at once, unless the show or the viewer says otherwise.
const SPARE := 2           # Slots no floor is released into: a floor being crushed is two pieces for a moment.
const HANG := 36           # Rows a piece may be taller than its room: the column that still hangs from it.
const SPEEDS := {"Full speed":60,"Half":30,"Quarter":15,"Tenth":6}
const BLOW := 9.0          # Cells per second lost in one turn before it counts as a blow.
const CRACK := 46.0        # The same, before a piece breaks.
const REST_TURNS := 40     # Still this long before a piece may be laid.
const SCRAP := 64.0       # Cells. Native crumbles nothing larger.
const LAY_AGAIN := 90      # Turns before a piece that found no room is asked again.
const CRUSH_APART := 7     # Turns between two floors being crushed: one edit at a time, and the eye can follow.
const MIX_EVERY := 10
const SPECKS_EVERY := 6
const GROWTH_EVERY := 6
const STRIP := [["rubble",[13,29,213,134],Color("d8d0c0")],["water",[3],Color("4aa3ff")],["acid",[12],Color("b7ff3c")],["fire, lava",[6,8,34],Color("ff7a2e")],["smoke",[4,22],Color("8c93a8")]]
const QuickLiquids = preload("res://scripts/quick_liquids.gd")
const LOOSE := [[13,5],[29,5],[213,5],[134,2]] # Stone rubble, rust, cullet and ash: cells a turn each may fall.
enum Phase {OFF,OPENING,READY,RUNNING}

var wb: Control
var data: Dictionary = {}
var phase := Phase.OFF
var model: RefCounted
var show_id := "west"
var tier := "show"
var slots := BODIES       # What this World was opened with.
var bodies := 0            # What the viewer asked for. 0 leaves it to the tier.
var waits := PackedInt32Array() # Turns each failed floor stood before a body was free for it.
var water := ""            # The viewer's choice of Water law, or the tier's.
var one_update := true     # The solver may take several steps a turn; the World hears of them once.
var fall := 0              # 0 is the tower as drawn. Any other number is another one, a little stronger here and weaker there.
var events: Array = []
var pieces := {}           # body id -> what the show knows about it
var waiting: Array = []    # {"cells","loose","since"}: given way, still standing until a body is free for the piece
var handback := "all"     # For matched measurements only: "lay" never makes rubble of a piece, "none" never returns one.
var slices := [140.0,330.0,540.0] # Corner speeds, in cells a second, above which a turn is cut in two, three and four.
var together := true       # Every piece that is due a new outline gets it on the same turn.
var shed := 160            # Parts of this many cells or fewer are rubble from the start, never bodies.
var rubble := Vector3i(40,30,40) # Cells of rubble left of a hundred crushed, chipped off, cut. The rest is destroyed.
var swift := true          # Liquids and rubble fall several cells a turn, as fast as what they fall with.
var crew: RefCounted = Crew.new()
var crewed := true         # For measurements: the same tier without its machines.
var idle := false          # The same, with nobody at the controls.
var _cut_free := {}
var _specks_alone := false # The engine clears them itself.
var _stood := PackedByteArray()
var growth_clings := true # Plants hang on where the building stood; else they fall with their floor.
var _bears := {}           # module -> the load its own walls were built to pass on
var _bear := 0.3           # The share of that they still bear once the floor is loose,
var _crush := 0.06         # and how much of them goes each turn, times how far they are over it.
var _strain: Array = []    # loose floors whose walls are gone this turn, by weight on them
var _crushed_at := -CRUSH_APART
var laid := 0
var crumbled := 0
var peak := {"loose":0,"awake":0}
var history := PackedInt32Array() # loose, awake for each turn
var mix := PackedInt32Array()     # cells of each STRIP material group, every MIX_EVERY turns
var _wind_to := -1                # The turn being wound forward to, after which it pauses.
var directing := true
var _home := {}            # which module an authored cell belongs to, by joint and by box
var _seen := -1
var _tries := 0
var _next_try := 0
var _autoplay := false
var _speed := "Full speed"
var _prior_hz := -1
var _view: Array = []
var _shot: Dictionary = {}
var _quiet := 0
var _happened := {}      # event -> the turn it first happened; the camera cuts on these
var _written: Array = []
var _card: PanelContainer
var _bar: HBoxContainer
var _sheet: Control
var _sheet_shows: Array = []
var _bar_shows: Array = []
var _status: Label
var _notice := ""
var _notice_until := 0

func mount(bench: Control) -> void:
	wb = bench
	name = "CollapseTheatre"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_priority = -10 # The camera is written before Main resolves this frame's mapping.
	z_index = 45           # Over loose pieces, under paint guides.
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	wb.host.world_view.add_child(self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	wb.actions.register_action("theatre.open","Collapse Theatre","Watch a tower come down through its own floors, tanks and joints.",open)
	set_process(false)
	if wb.get_tree().has_meta(META):
		var pending: Dictionary = wb.get_tree().get_meta(META)
		wb.get_tree().remove_meta(META)
		_adopt(pending)
	elif "--collapse-theatre" in OS.get_cmdline_user_args() and not wb.get_tree().has_meta(&"cybersand_theatre_opened"):
		wb.get_tree().set_meta(&"cybersand_theatre_opened",true)
		_open_when_ready.call_deferred()


func _open_when_ready() -> void:
	while is_instance_valid(wb) and wb.is_inside_tree() and (wb.applied.is_empty() or wb.busy() or not wb.host.paused): await wb.get_tree().process_frame
	for word: String in OS.get_cmdline_user_args():
		if word.begins_with("--theatre-show="): show_id = word.trim_prefix("--theatre-show=")
		if word.begins_with("--theatre-tier="): tier = word.trim_prefix("--theatre-tier=")
		if word.begins_with("--theatre-fall="): fall = int(word.trim_prefix("--theatre-fall="))
		if word.begins_with("--theatre-water="): water = word.trim_prefix("--theatre-water=")
		if word.begins_with("--theatre-bodies="): bodies = int(word.trim_prefix("--theatre-bodies="))
	if is_instance_valid(wb) and wb.is_inside_tree() and phase == Phase.OFF: start(show_id,tier,"--theatre-play" in OS.get_cmdline_user_args(),fall)


static func read() -> Dictionary:
	var row: Variant = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	return row if row is Dictionary and row.get("format") == "cybersand-collapse-theatre" and int(row.get("version",0)) == 1 else {}


static func build(row: Dictionary, policy: PackedInt32Array) -> Dictionary:
	var doc: Dictionary = Setup.fresh(policy,Vector2i(int(row.extent[0]),int(row.extent[1])))
	Setup.stamp_looks(doc,true)
	doc.brush = 4
	return doc


## The tower's cells and looks, checked against the hash in its file.
static func cells(row: Dictionary) -> Dictionary:
	var play: Dictionary = row.play
	var raw := FileAccess.get_file_as_bytes(FILE.get_base_dir().path_join(str(play.file)+".play")).decompress(int(play.bytes),FileAccess.COMPRESSION_DEFLATE)
	if raw.size() != int(play.bytes): return {}
	var baseline := preload("res://scripts/workbench_material_baseline.gd").restore_plane(1,
		Vector2i(int(row.extent[0]),int(row.extent[1])),raw,play.sha256)
	return {} if baseline.has("error") else baseline


## A show and a tier are the same drawing with a few boxes of one material
## swapped for another: which acid room is loaded, what is flooded.
static func dress(row: Dictionary, sheet: Dictionary, show_name: String, tier_name: String) -> Dictionary:
	var raw: PackedByteArray = sheet.cells.duplicate()
	var width: int = sheet.extent.x
	var changed := 0
	for list: Array in [row.shows,row.tiers]:
		for choice: Dictionary in list:
			if choice.id != (show_name if list == row.shows else tier_name): continue
			for swap: Array in choice.swaps:
				for y: int in range(int(swap[1]),int(swap[1])+int(swap[3])):
					for x: int in range(int(swap[0]),int(swap[0])+int(swap[2])):
						var at := (y*width+x)*3
						if raw.decode_u16(at) != int(swap[4]): continue
						var replacement := CyberMaterialFinish.from_legacy(int(swap[5]))
						raw.encode_u16(at,CyberMaterialFinish.material_of(replacement))
						raw[at+2] = CyberMaterialFinish.finish_of(replacement)
						changed += 1
	if changed == 0: return sheet
	var digest := HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	digest.update(raw)
	return sheet.merged({"cells":raw,"sha256":digest.finish().hex_encode()},true)


static func choice(list: Array, id: String) -> Dictionary:
	for row: Dictionary in list: if row.id == id: return row
	return {}


func running() -> bool:
	return phase != Phase.OFF


func ctl() -> Node:
	return wb.host.workbench_mechanics


func ticks() -> int:
	return ctl().completed_intervals if running() and ctl() != null else 0


## The command. It says what it is about to replace and waits for an answer.
func open() -> bool:
	if data.is_empty(): data = read()
	if data.is_empty(): return wb.refuse("The Collapse Theatre file is missing or from another version.")
	_build_card()
	_card.show()
	show()
	return true


func _build_card() -> void:
	if _card != null: return
	_card = PanelContainer.new()
	_card.name = "Card"
	var style := StyleBoxFlat.new()
	style.bg_color = Color("0a1620f2")
	style.border_color = TINT
	style.border_width_top = 4
	style.set_content_margin_all(14)
	_card.add_theme_stylebox_override("panel",style)
	_card.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_card.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(_card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",8)
	_card.add_child(column)
	var title := Label.new()
	title.text = "Collapse Theatre"
	title.add_theme_font_size_override("font_size",22)
	column.add_child(title)
	var about := Label.new()
	about.custom_minimum_size.x = 430
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(about)
	var picks := HBoxContainer.new()
	picks.add_theme_constant_override("separation",8)
	column.add_child(picks)
	var chosen := {"Show":show_id,"Tier":tier}
	var tell := func() -> void: about.text = str(choice(data.shows,chosen.Show).hint)+"\n"+str(choice(data.tiers,chosen.Tier).hint)
	for list: Array in [["Show",data.shows],["Tier",data.tiers]]:
		var pick := OptionButton.new()
		pick.name = list[0]
		pick.focus_mode = Control.FOCUS_NONE
		for row: Dictionary in list[1]:
			pick.add_item(row.name)
			if row.id == chosen[list[0]]: pick.selected = pick.item_count-1
		pick.item_selected.connect(func(index: int) -> void:
			chosen[list[0]] = list[1][index].id
			tell.call())
		picks.add_child(pick)
	tell.call()
	var warning := Label.new()
	warning.text = "The tower replaces the map that is open now. Save it first if you want it back."
	warning.add_theme_color_override("font_color",Color("ffd9a8"))
	column.add_child(warning)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation",8)
	column.add_child(buttons)
	for item: Array in [["Replace the map and open",func() -> void: if start(chosen.Show,chosen.Tier,false) and is_instance_valid(_card): _card.hide()],["Keep my map",func() -> void: _put_card_away()]]:
		var button := Button.new()
		button.name = str(item[0]).get_slice(" ",0)
		button.text = item[0]
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(item[1])
		buttons.add_child(button)


func _put_card_away() -> void:
	_card.hide()
	if not running(): hide()


func start(show_name: String, chosen_tier: String = "show", play: bool = true, which: int = 0) -> bool:
	if data.is_empty(): data = read()
	if data.is_empty(): return wb.refuse("The Collapse Theatre file is missing or from another version.")
	var lent: bool = wb.districts.give_back()
	var law: String = water if not water.is_empty() else str(choice(data.tiers,chosen_tier).get("water","wave"))
	var doc := build(data,_water_policy(law))
	Crew.enlist(doc,choice(data.tiers,chosen_tier).get("crew",[]) if crewed else [])
	if choice(data.shows,show_name).is_empty() or choice(data.tiers,chosen_tier).is_empty(): return wb.refuse("No such show: "+show_name+", "+chosen_tier)
	var sheet := cells(data)
	if sheet.is_empty(): return wb.refuse("The tower's cells are damaged.")
	sheet = dress(data,sheet,show_name,chosen_tier)
	var error := Setup.validate(doc)
	if not error.is_empty(): return wb.refuse(error)
	var request := {"show":show_name,"tier":chosen_tier,"play":play,"fall":which,"speed":_speed,"bodies":bodies,"water":water}
	if wb.host.workbench_mechanical_active() or wb._mechanical_owner_retired():
		wb.get_tree().set_meta(META,request)
		if wb.host.workbench_restart(doc,{},sheet,false,"collapse-theatre"): return true
		wb.get_tree().remove_meta(META)
		return wb.refuse("Could not restart: "+str(wb.host.microscenario_error))
	if not wb.host.paused and not wb.toggle_pause(): return false
	# The Water settings staged above count only where the World now has another law.
	var other_law: bool = lent or bool(wb.host.microscenario_liquid_setup.get("workbench_wave_flow",false)) == (law == "pressure")
	if not wb.apply(doc,false,0,false,false,{},sheet,other_law): return false
	_adopt(request)
	return true


# Which law moves the Water. Wave Flow is the ordinary one. "pressure" is
# PressureFlow with bulk transport: whole falling runs drop together, and air is
# trapped, squeezed and drawn out as a gas of its own.
func _water_policy(law: String) -> PackedInt32Array:
	var policy: PackedInt32Array = wb._liquids.bridge.default_liquid_policy()
	var options: Dictionary = wb.host.workbench_water_options
	if law == "pressure":
		for choice_: Dictionary in wb._liquids.bridge.liquid_policy_assignment_choices(policy,Setup.WATER):
			if str(choice_.get("family","")) == "pressure_flow_v1" and str(choice_.get("variant","")) == "cached_dormant" and bool(choice_.get("accepted",false)): policy = PackedInt32Array(choice_.request)
		options.merge({"workbench_wave_flow":false,"workbench_ballistic":true,"pressure_bulk_transport":true,"pressure_bulk_ballistic_pour":8,"pressure_bulk_inertia":true,"pressure_gas_cadence":4,"pressure_gas_atmosphere_recheck":8},true)
	else: options["workbench_wave_flow"] = true
	return policy


func restart(play: bool = true) -> bool:
	return start(show_id,tier,play,fall)


func leave() -> void:
	phase = Phase.OFF
	_restore_speed()
	if is_instance_valid(wb.workspace_layout): wb.workspace_layout.set_collapsed(false)
	hide()
	set_process(false)
	if ctl() != null:
		ctl().overlap_alone = false
		ctl().spectated = false
		if ctl().turn_finished.is_connected(_turn_finished): ctl().turn_finished.disconnect(_turn_finished)
	wb.message = "Theatre closed. Structures still owns this World; Restore start to edit from the beginning."


func _exit_tree() -> void:
	_restore_speed() # Engine settings outlive Main.


func _adopt(request: Dictionary) -> void:
	if data.is_empty(): data = read()
	show_id = str(request.show)
	tier = str(request.tier)
	fall = int(request.get("fall",0))
	bodies = int(request.get("bodies",0))
	water = str(request.get("water",""))
	slots = bodies if bodies > 0 else int(choice(data.tiers,tier).get("bodies",BODIES))
	_autoplay = bool(request.play)
	_speed = str(request.get("speed","Full speed"))
	model = Model.build(data)
	events.clear()
	pieces.clear()
	waiting.clear()
	waits.clear()
	crew.muster(choice(data.tiers,tier).get("crew",[]) if crewed else [])
	if idle: for member: Dictionary in crew.members: member.program = [] if member.kind in ["tracks","flywheel"] else member.program.slice(0,1).map(func(row: Dictionary) -> Dictionary: return row.merged({"until":99999},true))
	_cut_free.clear()
	_strain.clear()
	_crushed_at = -CRUSH_APART
	_bears.clear()
	model.impact = float(choice(data.shows,show_id).get("impact",Model.IMPACT))
	_bear = float(choice(data.shows,show_id).get("bear",_bear))
	_crush = float(choice(data.shows,show_id).get("crush",_crush))
	model.vary(fall)
	if fall > 0:
		# Tough floors stay whole and end up leaning on each other. Weak ones are ground to a heap.
		var chance := RandomNumberGenerator.new()
		chance.seed = hash("floors %d" % fall)
		_bear *= pow(2.0,chance.randf_range(-0.6,1.6))
	for row: Dictionary in data.modules:
		if not row.has("crush"): continue
		_bears[row.id] = 0.0
		for joint: Dictionary in data.joints: if joint.a == row.id and joint.get("kind","stand") == "stand": _bears[row.id] += float(joint.rating)
	history.clear()
	mix.clear()
	_wind_to = int(request.get("wind_to",-1))
	laid = 0
	crumbled = 0
	peak = {"loose":0,"awake":0}
	directing = true
	_written = []
	_view = []
	_shot = {}
	_happened = {"start":0}
	_seen = -1
	_tries = 0
	phase = Phase.OPENING
	if _card != null: _card.hide()
	_build_bar()
	show()
	set_process(true)


func _opening() -> void:
	if wb.applied.is_empty() or wb.busy() or not wb.host.paused: return
	if staffed() and wb.host.physical_actor_session == null: return
	wb.host.prepare_workbench_mechanics()
	if not ctl().active():
		if ctl()._enable_pending or Time.get_ticks_msec() < _next_try: return
		_next_try = Time.get_ticks_msec()+80
		_tries += 1
		ctl().set_body_capacity(slots)
		if ctl()._mixed != null: ctl()._mixed.button_pressed = staffed()
		if _tries > 60:
			_say("The tower could not be opened: "+str(wb.message),9000)
			phase = Phase.OFF
			return
		ctl().falls = true
		ctl().enable_from_drive()
		return
	slots = int(ctl().material._owner._body_capacity) # What the World really has.
	_specks_alone = ctl().use_collapse({"together":together,"shed":shed,"quick":swift,"rubble":[rubble.x,rubble.y,rubble.z],"slices":slices,"one_update":one_update})
	_stood = ctl().material._world.get_cells() # What was here before anything fell.
	_apply_growth()
	ctl().spectated = not piloted()
	ctl().overlap_alone = not piloted() # The World steps while the frame before it is drawn.
	if not ctl().turn_finished.is_connected(_turn_finished): ctl().turn_finished.connect(_turn_finished)
	phase = Phase.READY
	ctl()._overlay.layer.warm()
	_set_speed(_speed)
	_present()


## Machines in the building, whoever drives them.
func staffed() -> bool:
	return not crew.members.is_empty()


## One of them has a person at the controls.
func piloted() -> bool:
	return false


## The World is live and paused. Frame it, and say how to go on.
func _present() -> void:
	wb.workspace_layout.set_collapsed(true)
	wb.set_camera(0)
	if staffed(): wb.release_pilot() # The idle keyboard would hold one of them still.
	if _autoplay: play()
	else: _say("Press Play or P. Middle-drag and wheel take the camera at any time.",6000)


## Between turns, before anything is asked of the load model.
func _before_edits(_tick: int) -> void:
	pass


func play() -> void:
	if phase == Phase.READY and wb.toggle_pause():
		phase = Phase.RUNNING
		_note("start",{"show":show_id,"tier":tier,"fall":fall})


# ---- between completed turns

var trace_costs := false
var turn_costs := {}
var _piece_area := 0

# The turn is published and no loan is open, so one guarded edit may follow.
# Never more than one a turn.
func _turn_finished() -> void:
	if phase not in [Phase.READY,Phase.RUNNING] or ctl() == null or not ctl().active() or ctl().material.pending(): return
	var tick := ticks()
	if tick == _seen: return
	_seen = tick
	if phase == Phase.READY and not wb.host.paused: phase = Phase.RUNNING
	var started := Time.get_ticks_usec() if trace_costs else 0
	if tick%MIX_EVERY == 0: _read_mix()
	if trace_costs:
		turn_costs = {"turn":tick, "mix_usec":Time.get_ticks_usec()-started}
		started = Time.get_ticks_usec()
	if _wind_to >= 0 and tick >= _wind_to: _arrived()
	_read_pieces(tick)
	if trace_costs:
		turn_costs.pieces_usec = Time.get_ticks_usec()-started-int(turn_costs.piles_usec)
		started = Time.get_ticks_usec()
	_read_joints(tick)
	if trace_costs:
		turn_costs.joints_usec = Time.get_ticks_usec()-started
		started = Time.get_ticks_usec()
	_before_edits(tick)
	_let_go(model.advance())
	if trace_costs:
		turn_costs.model_usec = Time.get_ticks_usec()-started
		started = Time.get_ticks_usec()
	_one_edit(tick)
	if trace_costs: turn_costs.edit_usec = Time.get_ticks_usec()-started
	ctl().fit_steps(_fastest(),staffed())
	if not crew.members.is_empty() and is_instance_valid(wb.host.physical_actor_session): crew.step(wb.host.physical_actor_session,tick,wb.pilot_id())


func _fastest() -> float:
	var fastest := 0.0
	for piece: Dictionary in pieces.values(): if float(piece.get("mass",0.0)) > SCRAP: fastest = maxf(fastest,float(piece.get("reach",0.0)))
	return fastest


func _shards() -> Array:
	return ctl().material._frame.get("shards",[]).filter(func(shard: Dictionary) -> bool: return shard.get("has_body",false))


func _read_mix() -> void:
	var ids := PackedInt32Array()
	for row: Array in STRIP: ids.append_array(PackedInt32Array(row[1]))
	var counts: PackedInt64Array = ctl().material._world.get_material_counts(ids)
	if counts.size() != ids.size(): return
	var at := 0
	for row: Array in STRIP:
		var sum := 0
		for id: int in row[1]:
			sum += counts[at]
			at += 1
		mix.append(sum)


# ---- winding. The same start always gives the same collapse, whatever the frame
# rate, so any moment can be had again by running up to it quickly.

func wind(tick: int) -> void:
	if tick <= ticks():
		if not start(show_id,tier,true,fall): return
		if wb.get_tree().has_meta(META): wb.get_tree().get_meta(META).wind_to = tick
		else: _wind_to = tick
	else:
		_wind_to = tick
		if phase == Phase.READY: play()
		elif wb.host.paused: wb.toggle_pause()
		_set_pace()


func _set_pace() -> void:
	if ctl() != null: ctl().turns_a_frame = 8 if _wind_to >= 0 else 1
	if _prior_hz < 0: _prior_hz = Engine.physics_ticks_per_second
	Engine.physics_ticks_per_second = 480 if _wind_to >= 0 else int(SPEEDS.get(_speed,60))


func _arrived() -> void:
	_wind_to = -1
	_set_pace()
	if not wb.host.paused: wb.toggle_pause()
	_say("%.1f s · Play carries on from here" % (ticks()/60.0),2600)


# What each piece did in the turn that just completed. A piece that lost speed
# it had was stopped by something: that is the blow, and whatever part of the
# standing building it was touching feels it.
func _read_pieces(tick: int) -> void:
	var live := {}
	var awake := 0
	_piece_area = 0
	for shard: Dictionary in ctl().material._frame.get("shards",[]):
		if not shard.get("has_body",false): continue
		_piece_area += int(shard.width)*int(shard.height)
		var id := int(shard.id)
		live[id] = true
		var speed := Vector2(shard.vx,shard.vy)
		var pose := Transform2D(float(shard.rotation),Vector2(shard.position_x,shard.position_y))
		var box := pose*Rect2(0,0,float(shard.width),float(shard.height))
		if not pieces.has(id):
			var origin: Variant = ctl().material._authored.get(id)
			var parent: Dictionary = pieces.get(int(shard.get("parent_id",0)),{})
			pieces[id] = {"module":_module_at(origin,shard) if origin != null else str(parent.get("module","")),"cracks":0,"speed":speed,"still":0,"asked":-LAY_AGAIN,"born":tick}
		var piece: Dictionary = pieces[id]
		var lost: Vector2 = piece.speed+Vector2(0,Model.FALL)-speed
		piece.speed = speed
		piece.box = box
		piece.mass = float(shard.mass)
		piece.still = piece.still+1 if speed.length() < 0.6 and absf(float(shard.angular_velocity)) < 0.02 else 0
		piece.blow = lost.length()
		piece.reach = speed.length()+absf(float(shard.angular_velocity))*Vector2(shard.width,shard.height).length()*0.5
		if not shard.sleeping: awake += 1
		piece.push = piece.mass*piece.blow if piece.blow >= BLOW and tick-int(piece.born) >= 2 else 0.0
	for id: int in pieces.keys(): if not live.has(id): pieces.erase(id)
	var started := Time.get_ticks_usec() if trace_costs else 0
	_read_piles()
	if trace_costs: turn_costs.piles_usec = Time.get_ticks_usec()-started
	peak.loose = maxi(peak.loose,live.size())
	peak.awake = maxi(peak.awake,awake)
	history.append(live.size())
	history.append(awake)
	_quiet = _quiet+1 if awake <= 2 and _happened.has("freed") else 0
	if _quiet == 60 and not _happened.has("quiet"): _happened["quiet"] = tick


# What lies on what, from the top down. A pile's whole weight ends on whatever
# is still standing under it, and only a piece with nothing loose under it can
# be laid.
func _read_piles() -> void:
	for module: Dictionary in model.modules.values(): module.rest = 0.0
	var down: Array = pieces.values()
	down.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return p.box.get_center().y < q.box.get_center().y)
	for piece: Dictionary in down:
		piece.pile = piece.mass
		piece.force = float(piece.get("push",0.0))
	_strain.clear()
	# Which boxes meet is asked of every pair; the engine looks them all up at once.
	var boxes := PackedFloat32Array()
	for piece: Dictionary in down: boxes.append_array(PackedFloat32Array([piece.box.position.x,piece.box.position.y,piece.box.size.x,piece.box.size.y]))
	var held_: Array = model.modules.values().filter(func(m: Dictionary) -> bool: return m.held)
	var fixed := PackedFloat32Array()
	for module: Dictionary in held_: fixed.append_array(PackedFloat32Array([module.box.position.x,module.box.position.y,module.box.size.x,module.box.size.y]))
	var met: PackedInt32Array = ctl().material._world.pile_contacts(boxes,fixed,2.0)
	var next := 0
	for i: int in down.size():
		var piece: Dictionary = down[i]
		var under: Array = []
		for at: int in range(next+1,next+1+met[next]): under.append(down[met[at]])
		next += met[next]+1
		piece.on_loose = not under.is_empty()
		piece.on_held = met[next] > 0
		var standing: Array = []
		for at: int in range(next+1,next+1+met[next]): if held_[met[at]].box.get_center().y > piece.box.get_center().y: standing.append(held_[met[at]])
		next += met[next]+1
		var share: float = piece.pile/maxi(1,under.size()+standing.size())
		# A blow goes the same way as the weight: through whatever lies between to
		# whatever still stands.
		var blow: float = piece.force/maxi(1,under.size()+standing.size())
		for other: Dictionary in under:
			other.pile += share
			other.force += blow
		for module: Dictionary in standing:
			module.rest += share
			if blow > 0.0: model.strike(module.id,blow)
		# A loose floor under too much weight loses its walls a little every turn,
		# faster the more there is. Only what lies on something is under any.
		if piece.get("crushed",false) or not _bears.has(piece.module) or (under.is_empty() and standing.is_empty() and int(piece.still) < 4): continue
		var over: float = (piece.pile-piece.mass+piece.force/Model.FALL*model.impact)/(_bears[piece.module]*_bear)-1.0
		if over > 0.0: piece.strain = float(piece.get("strain",0.0))+_crush*minf(over,4.0)
		if float(piece.get("strain",0.0)) >= 1.0: _strain.append(piece)


func _module_at(origin: Vector2i, shard: Dictionary) -> String:
	# The authored place of its first own cell says which module a piece is from.
	var first: int = ctl().material._first_structural_cell(shard)
	var at := Vector2(origin+Vector2i(first%int(shard.width),first/int(shard.width)))+Vector2(0.5,0.5)
	for module: Dictionary in model.modules.values(): if module.box.grow(1.0).has_point(at): return module.id
	return ""


static func spread(rects: Array) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for r: Array in rects:
		for y: int in range(int(r[1]),int(r[1])+int(r[3])):
			for x: int in range(int(r[0]),int(r[0])+int(r[2])): out.append(Vector2i(x,y))
	return out


# Acid and fire take cells out of a joint. Read the World's own cells, a few
# joints a turn: a column is as strong as the thinnest row left in it.
func _read_joints(tick: int) -> void:
	var world: Object = ctl().material._world
	for i: int in range((-tick)&15,data.joints.size(),16):
		var row: Dictionary = data.joints[i]
		var joint: Dictionary = model.joints[row.id]
		if not joint.intact: continue
		var down: bool = joint.stand or bool(row.get("hang",false)) # A cable is read like a column: row by row.
		var thinnest := 1.0
		for r: Array in row.cells:
			var lines: int = int(r[3]) if down else int(r[2])
			var across: int = int(r[2]) if down else int(r[3])
			for line: int in lines:
				var left := 0
				for step: int in across:
					var cell := Vector2i(int(r[0])+(step if down else line),int(r[1])+(line if down else step))
					if int(world.stored_material_at(cell.x,cell.y)) in Coherent: left += 1
				thinnest = minf(thinnest,float(left)/across)
		if thinnest < joint.whole-0.2 or (thinnest <= 0.02 and joint.whole > 0.02): _note("eaten",{"joint":row.id,"left":snappedf(thinnest,0.01)})
		model.erode(row.id,thinnest)


func _one_edit(tick: int) -> void:
	# Lamps and windows melt, drip and set in mid-air. One such drop is fixed
	# ground to the solver and would hold up a floor: it shatters and falls instead.
	if not _specks_alone and tick%SPECKS_EVERY == 0 and not pieces.is_empty():
		var dropped: Dictionary = ctl().drop_specks()
		if dropped.get("accepted",false):
			_note("specks",{"cells":dropped.get("removed_cells",0)})
			return
	# No edit has succeeded since this turn's census.
	var room: int = slots-pieces.size()
	if not waiting.is_empty():
		# One batch, one geometry rebuild, however much goes at once. A floor
		# that has given way keeps its columns until a body is free for it: the
		# highest go first, and nothing is ever left hanging in the air.
		var list: Array = []
		var freed: Array = []
		var stood: Array = []
		var kept: Array = []
		var space := _space()
		for row: Dictionary in waiting:
			var need := 0
			for id: String in row.loose: need += _space_for(id)
			if freed.size()+row.loose.size() > room-SPARE-_unborn(tick) or need > space: kept.append(row)
			else:
				space -= need
				list.append_array(spread(row.cells))
				for id: String in row.loose: list.append_array(_touching(id))
				freed.append_array(row.loose)
				for id: String in row.loose: stood.append(tick-int(row.since))
		if not list.is_empty():
			var result: Dictionary = ctl().sever(list,true)
			if result.get("accepted",false) or result.get("reason","") == "nothing_to_cut":
				waiting = kept
				for id: String in freed: _cut_free[id] = tick
				waits.append_array(PackedInt32Array(stood))
				_note("cut",{"cells":result.get("removed_cells",0),"gone":freed,"waited":stood,"usec":result.get("cut_usec",0)})
			else: _note("cut refused",{"reason":result.get("reason","")})
			return
	# Scraps that acid, fire and cracks leave are not worth a body each.
	for id: int in pieces if handback == "all" else {}:
		var scrap: Dictionary = pieces[id]
		if scrap.mass > SCRAP or tick-int(scrap.born) < 2 or tick-int(scrap.asked) < 20: continue
		scrap.asked = tick
		if ctl().lay(id,true).get("accepted",false): crumbled += 1
		return
	# A crushed floor: cut under its top slab, then grind up everything below that.
	# The slab stays a piece. Every other cell becomes a grain of rubble where it was.
	for id: int in pieces:
		var ground: Dictionary = pieces[id]
		if int(ground.get("grind",0)) <= 0: continue
		ground.grind = int(ground.grind)-1
		var result: Dictionary = ctl().lay(id,true)
		if result.get("accepted",false):
			crumbled += 1
			_note("crushed",{"module":ground.module,"cells":int(ground.mass),"usec":result.get("cut_usec",0)})
			return
		if int(ground.grind) == 0: _note("crush refused",{"module":ground.module,"reason":result.get("reason","")})
	if handback == "all" and room > 0 and not _strain.is_empty() and tick-_crushed_at >= CRUSH_APART:
		_strain.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return p.pile > q.pile or (p.pile == q.pile and p.module < q.module))
		var piece: Dictionary = _strain[0]
		var id: int = pieces.find_key(piece)
		piece.crushed = true
		_crushed_at = tick
		var result: Dictionary = ctl().crack(id,spread(_module_row(piece.module).crush))
		if result.get("accepted",false):
			var slabs: Array = result.get("new_body_ids",[])
			piece.grind = 12
			_note("crush",{"module":piece.module,"pile":int(piece.pile),"pieces":slabs,"usec":result.get("cut_usec",0)})
			for slab: int in slabs: pieces[slab] = {"module":piece.module,"cracks":int(piece.cracks),"crushed":true,"speed":piece.speed,"still":0,"asked":-LAY_AGAIN,"born":tick}
		return
	if room > 2 and waiting.is_empty() and _unborn(tick) == 0:
		var worst := 0
		for id: int in pieces:
			var piece: Dictionary = pieces[id]
			if piece.get("blow",0.0) < CRACK or tick-int(piece.born) < 4: continue
			if int(piece.cracks) >= _module_row(piece.module).get("cracks",[]).size(): continue
			if worst == 0 or piece.blow > pieces[worst].blow: worst = id
		if worst > 0:
			var row: Dictionary = _module_row(pieces[worst].module)
			var result: Dictionary = ctl().crack(worst,spread(row.cracks[int(pieces[worst].cracks)]))
			var next := int(pieces[worst].cracks)+1
			pieces[worst].cracks = next
			if result.get("accepted",false):
				_note("crack",{"module":row.id,"body":worst,"blow":snappedf(pieces[worst].blow,0.1),"pieces":result.get("new_body_ids",[]),"usec":result.get("cut_usec",0)})
				for id: int in result.get("new_body_ids",[]):
					pieces[id] = {"module":row.id,"cracks":next,"speed":pieces[worst].speed,"still":0,"asked":-LAY_AGAIN,"born":tick}
			return
	var rest := 0
	for id: int in pieces:
		var piece: Dictionary = pieces[id]
		# Laid against a floor that may still fall, it would become one with it.
		if int(piece.still) < REST_TURNS or piece.get("on_loose",true) or piece.get("on_held",true) or tick-int(piece.asked) < LAY_AGAIN: continue
		if rest == 0 or piece.box.end.y > pieces[rest].box.end.y: rest = id # The lowest first: the pile is built from below.
	if rest > 0 and handback != "none":
		pieces[rest].asked = tick
		var result: Dictionary = ctl().lay(rest)
		if result.get("accepted",false):
			laid += 1
			_note("laid",{"body":rest,"module":pieces[rest].module,"cells":int(pieces[rest].mass),"usec":result.get("cut_usec",0)})
		else: _note("lay refused",{"body":rest,"reason":result.get("reason","")})


# Joints that gave this turn, and everything that follows at once from it. What
# has to be cut is worked out here; the cut itself waits for its turn.
func _let_go(gone: Array) -> void:
	if gone.is_empty(): return
	var burst: Array = [] # Joints that failed under something that still stands on others.
	var own := {}         # What must be cut for each floor that nothing carries any more.
	var loose: Array = []
	var broken_: Array = gone.map(func(row: Dictionary) -> Array: return [_joint_row(row.joint),_break(row,gone)])
	for row: Dictionary in gone:
		var after: Dictionary = model.release(row)
		loose.append_array(after.loose)
		_note("joint",{"joint":row.joint,"why":row.why,"stress":snappedf(row.stress,0.01),"freed":after.loose})
		for id: String in after.loose: own[id] = []
		# Columns that stood on a floor that has gone burst as well. One a floor
		# only loses its foot: it hangs there and decides which way that floor tips.
		var hangs := {}
		for foot: String in after.feet:
			var above: String = model.joints[foot].a
			var r: Array = _joint_row(foot).cells[0]
			var hang: bool = not hangs.has(above) and (order_of(above)+order_of(foot))%3 == 0
			if hang: hangs[above] = true
			var cut: Array = [r[0],int(r[1])+int(r[3])-3,r[2],3] if hang else r
			# If the floor above goes too it goes first, and takes them with it.
			own[above if own.has(above) else model.joints[foot].b].append(cut)
	for pair: Array in broken_:
		if own.has(pair[0].a): own[pair[0].a].append_array(pair[1])
		else: burst.append_array(pair[1])
	for id: String in loose:
		for tie: Dictionary in data.joints: if tie.get("kind","") == "tie" and id in [tie.a,tie.b]: own[id].append_array(tie.cells)
	if not burst.is_empty(): waiting.append({"cells":burst,"loose":[],"since":ticks()})
	loose.sort_custom(func(p: String, q: String) -> bool: return model.modules[p].box.position.y < model.modules[q].box.position.y)
	for id: String in loose: waiting.append({"cells":own[id],"loose":[id],"since":ticks()})
	if not loose.is_empty(): _say(", ".join(loose.slice(0,3).map(func(id: String) -> String: return str(_module_row(id).name)))+(" and %d more" % (loose.size()-3) if loose.size() > 3 else "")+(" gives" if loose.size() == 1 else " give")+" way",1600)


# Wreckage that has come to rest against a floor holds on to it, the way any two
# coherent cells do. A floor that falls has to be parted from it: the row or
# column of cells just outside its box, except what is building.
func _touching(id: String) -> Array[Vector2i]:
	var world: Object = ctl().material._world
	var box := Rect2i(model.modules[id].box)
	var out: Array[Vector2i] = []
	var ring: Array[Vector2i] = []
	for x: int in range(box.position.x,box.end.x): ring.append(Vector2i(x,box.position.y-1))
	for y: int in range(box.position.y,box.end.y): ring.append_array([Vector2i(box.position.x-1,y),Vector2i(box.end.x,y)] as Array[Vector2i])
	for cell: Vector2i in ring:
		if cell.x < 0 or cell.y < 0 or cell.x >= int(data.extent[0]) or not int(world.stored_material_at(cell.x,cell.y)) in Coherent or _authored_at(cell): continue
		out.append(cell)
	return out


func _authored_at(cell: Vector2i) -> bool:
	for module: Dictionary in model.modules.values(): if module.held and Rect2i(module.box).has_point(cell): return true
	for row: Dictionary in data.joints: if model.joints[row.id].intact: for r: Array in row.cells: if Rect2i(int(r[0]),int(r[1]),int(r[2]),int(r[3])).has_point(cell): return true
	return false


# The engine admits a piece by its bounding box as well as by the slot it takes.
# A floor keeps its columns until both are certain.
func _space_for(id: String) -> int:
	var box: Rect2 = model.modules[id].box
	return int((box.size.x+2)*(box.size.y+HANG))


func _space() -> int:
	var used := _piece_area
	for id: String in _cut_free: used += _space_for(id)
	return int(ctl().material._owner._native_world.object_shard_status().get("max_total_area",65536))-used


# Floors cut free whose piece has not been admitted as a body yet.
func _unborn(tick: int) -> int:
	for piece: Dictionary in pieces.values(): _cut_free.erase(piece.module)
	for id: String in _cut_free.keys(): if tick-int(_cut_free[id]) > 30: _cut_free.erase(id)
	return _cut_free.size()


static func order_of(id: String) -> int: return absi(hash(id))%7


# A column that fails bursts from end to end. When the last columns under a
# module go together, the one furthest from the weakest punches through at the
# top instead. It stays standing, and what it carried has to go round it.
func _break(row: Dictionary, gone: Array) -> Array:
	var joint: Dictionary = model.joints[row.joint]
	var own: Array = _joint_row(row.joint).cells
	if not joint.stand or row.why == "eaten through": return own
	var stands: Array = model.joints.values().filter(func(j: Dictionary) -> bool: return j.stand and j.a == joint.a)
	if stands.size() < 2 or stands.any(func(j: Dictionary) -> bool: return j.intact and not gone.any(func(g: Dictionary) -> bool: return g.joint == j.id)): return own
	var weakest: Dictionary = stands.reduce(func(p: Dictionary, q: Dictionary) -> Dictionary: return q if q.whole < p.whole or (q.intact != p.intact and not q.intact) else p)
	var from: float = _joint_row(weakest.id).cells[0][0]
	var pivot := ""
	var furthest := -1.0
	for j: Dictionary in stands:
		var away := absf(float(_joint_row(j.id).cells[0][0])-from)
		if j.intact and away > furthest:
			furthest = away
			pivot = j.id
	return [[own[0][0],own[0][1],own[0][2],3]] if pivot == row.joint and pivot != weakest.id else own


func _joint_row(id: String) -> Dictionary:
	for row: Dictionary in data.joints: if row.id == id: return row
	return {}


func _module_row(id: String) -> Dictionary:
	for row: Dictionary in data.modules: if row.id == id: return row
	return {}


func _note(kind: String, detail: Dictionary) -> void:
	if kind == "eaten" and not _happened.has("eaten"): _happened["eaten"] = ticks()
	for id: String in detail.get("freed",[]):
		var event := "plaza" if id.begins_with("plaza") else "freed"
		if not _happened.has(event): _happened[event] = ticks()
	events.append(detail.merged({"kind":kind,"tick":ticks()}))


func _say(words: String, milliseconds: int = 3200) -> void:
	_notice = words
	_notice_until = Time.get_ticks_msec()+milliseconds
	queue_redraw()


# ---- speed. Every turn is still 1/60 s; slow motion runs fewer of them a second

func _set_speed(label: String) -> void:
	_speed = label
	_set_pace()


func _restore_speed() -> void:
	if _prior_hz > 0: Engine.physics_ticks_per_second = _prior_hz
	_prior_hz = -1


# ---- camera

# The director frames whatever is moving. Anybody else moving the camera since
# the last write is the viewer taking over, and the director lets go.
func _direct() -> void:
	var now := [wb.host.camera_origin,wb.host.current_view_size]
	if not _written.is_empty() and (now[0].distance_to(_written[0]) > 0.01 or now[1] != _written[1] or wb._camera.selected != 0):
		directing = false
		_refresh_bar()
		return
	var shot: Dictionary = {}
	var tick := ticks()
	for row: Dictionary in data.get("shots",[]).filter(func(r: Dictionary) -> bool: return not r.has("show") or show_id in r.show): # The last one whose event has happened and whose wait is over.
		if _happened.has(row.on) and tick >= int(_happened[row.on])+int(row.wait) and (shot.is_empty() or int(_happened[row.on])+int(row.wait) >= int(_happened[shot.on])+int(shot.wait)): shot = row
	if shot.is_empty(): shot = {"on":"start","wait":0,"at":[data.extent[0]*0.5,data.extent[1]*0.5],"scale":1}
	var target := Vector2(shot.at[0],shot.at[1])
	var close := float(shot.scale)
	# A close frame follows whatever is moving most near it.
	if close > 1.0:
		var sum := Vector2.ZERO
		var weight := 0.0
		for piece: Dictionary in pieces.values():
			if not piece.has("box") or piece.box.get_center().distance_to(target) > 260.0: continue
			var pull: float = piece.mass*minf(piece.speed.length(),90.0)
			sum += piece.box.get_center()*pull
			weight += pull
		if weight > 40000.0: target = target.lerp(sum/weight,0.65)
	var size_: Vector2 = (wb.host.world_view.size/close).ceil() if close > 1.0 else Vector2(data.extent[0],data.extent[1])
	if _shot != shot:
		_shot = shot
		_view = [target,size_]
		if shot.has("say"): _say(str(shot.say),4200)
	_view = [Vector2(_view[0]).lerp(target,0.05),size_]
	wb._set_view(Vector2(_view[0])-Vector2(_view[1])*0.5,Vector2i(_view[1]))
	_written = [wb.host.camera_origin,wb.host.current_view_size]


func _process(_delta: float) -> void:
	if phase == Phase.OPENING: _opening()
	if phase in [Phase.READY,Phase.RUNNING]:
		if directing: _direct()
		if ctl() != null and not ctl().fault.is_empty(): _say("Structures held: "+ctl().fault+" · Restart to watch it again.",2000)
	_refresh_bar()
	queue_redraw()
	var now := [ticks()/6,_pointer,_wind_to,_strip()]
	if _sheet != null and now != _sheet_shows:
		_sheet_shows = now
		_sheet.queue_redraw()


# ---- what the viewer sees and presses

func key_input(event: InputEvent) -> bool:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE and _card != null and _card.visible:
		_put_card_away()
		return true
	if running() and event is InputEventMouse:
		var at: Vector2 = get_global_transform_with_canvas().affine_inverse()*event.position
		_pointer = at if _strip().has_point(at) else Vector2(-1,-1)
		if _pointer.x < 0 or not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT: return false
		if event.pressed and _wind_to < 0: wind(maxi(1,_turn_at(at.x)))
		return true
	if not running() or not event is InputEventKey or not event.pressed or event.echo: return false
	match event.keycode:
		KEY_SPACE:
			if phase == Phase.READY and wb.host.paused: play()
			else: wb.toggle_pause()
			return true
		KEY_BACKSPACE:
			restart()
			return true
		KEY_B,KEY_R: return true # A burst or an actor reset would be somebody else's edit.
	return false


func _build_bar() -> void:
	if _bar != null: return
	var plate := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("0a1620e6")
	style.border_color = TINT
	style.border_width_left = 4
	style.set_content_margin_all(6)
	plate.add_theme_stylebox_override("panel",style)
	plate.position = Vector2(8,6)
	add_child(plate)
	_sheet = Control.new()
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sheet.draw.connect(func() -> void: if running() and wb.host.view_content_rect().has_area(): _draw_strip())
	add_child(_sheet)
	_bar = HBoxContainer.new()
	_bar.add_theme_constant_override("separation",10)
	plate.add_child(_bar)
	for list: Array in [["Show",data.shows],["Tier",data.tiers]]:
		var pick := OptionButton.new()
		pick.name = list[0]
		pick.focus_mode = Control.FOCUS_NONE
		for row: Dictionary in list[1]:
			pick.add_item(row.name)
			pick.set_item_tooltip(pick.item_count-1,row.hint)
		pick.tooltip_text = "Choosing one restarts the tower."
		pick.item_selected.connect(func(index: int) -> void: start(list[1][index].id if list[0] == "Show" else show_id,list[1][index].id if list[0] == "Tier" else tier,true))
		_bar.add_child(pick)
	var many := OptionButton.new()
	many.name = "Bodies"
	many.focus_mode = Control.FOCUS_NONE
	many.tooltip_text = "How many pieces may be loose at once. A floor that fails while all are taken stands until one is free. Choosing restarts the tower."
	for count: int in BODY_CHOICES: many.add_item("%d loose" % count,count)
	many.select(maxi(0,BODY_CHOICES.find(slots)))
	many.item_selected.connect(func(index: int) -> void: bodies = many.get_item_id(index); restart())
	_bar.add_child(many)
	_status = Label.new()
	_bar.add_child(_status)
	for item: Array in [["Play",func() -> void: play() if phase == Phase.READY and wb.host.paused else wb.toggle_pause()],["Step",func() -> void: wb.step_once()],["Restart",func() -> void: restart()],["Another fall",func() -> void: start(show_id,tier,true,fall+1)],["Director",func() -> void: directing = true; _written = []; _view = []]]:
		var button := Button.new()
		button.name = item[0]
		button.text = item[0]
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(item[1])
		_bar.add_child(button)
	var green := CheckButton.new()
	green.name = "Growth"
	green.text = "Growth clings"
	green.focus_mode = Control.FOCUS_NONE
	green.tooltip_text = "On: plants, moss and fungi hang on where the building stood, as if rooted behind it. Off: what has lost its floor falls."
	green.button_pressed = growth_clings
	green.toggled.connect(func(on: bool) -> void: growth_clings = on; _apply_growth())
	_bar.add_child(green)
	var pace := OptionButton.new()
	pace.name = "Pace"
	pace.focus_mode = Control.FOCUS_NONE
	for label: String in SPEEDS: pace.add_item(label)
	pace.selected = SPEEDS.keys().find(_speed)
	pace.item_selected.connect(func(index: int) -> void: _set_speed(SPEEDS.keys()[index]))
	_bar.add_child(pace)
	var close := Button.new()
	close.text = "Close"
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(leave)
	_bar.add_child(close)


func _apply_growth() -> void:
	if not ctl().active(): return
	var world: Object = ctl().material._world
	if growth_clings: world.set_growth_anchor(Setup.extent_of(wb.applied),_stood)
	else: world.set_growth_anchor(Vector2i.ZERO,PackedByteArray())
	world.set_growth_fall(GROWTH_EVERY)


func _refresh_bar() -> void:
	if _bar == null: return
	# Every new text is laid out again with the whole bar: ten times a second reads as well as sixty.
	var now := [phase,wb.host.paused,directing,show_id,tier,ticks()/6 if not wb.host.paused else ticks()]
	if now == _bar_shows: return
	_bar_shows = now
	_bar.get_parent().visible = phase in [Phase.READY,Phase.RUNNING]
	var loose: int = history[-2] if history.size() > 1 else 0
	var awake: int = history[-1] if history.size() > 1 else 0
	_status.text = ("Fall %d   " % fall if fall > 0 else "")+"%5.1f s   %d standing   %d loose, %d moving   %d laid" % [ticks()/60.0,model.held() if model != null else 0,loose,awake,laid]
	_bar.get_node("Play").text = "Play" if wb.host.paused else "Pause"
	_bar.get_node("Director").visible = not directing
	_bar.get_node("Growth").visible = tier == "extreme"
	for list: Array in [["Show",data.get("shows",[]),show_id],["Tier",data.get("tiers",[]),tier]]:
		for index: int in list[1].size(): if list[1][index].id == list[2]: (_bar.get_node(list[0]) as OptionButton).selected = index


func _draw() -> void:
	if not running() or wb.applied.is_empty(): return
	var area: Rect2 = wb.host.view_content_rect()
	if not area.has_area() or Time.get_ticks_msec() >= _notice_until: return
	var font := get_theme_default_font()
	var width := font.get_string_size(_notice,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x+28
	var corner := Vector2(area.get_center().x-width/2,area.end.y-54)
	draw_rect(Rect2(corner,Vector2(width,32)),Color("0a1620ee"))
	draw_rect(Rect2(corner,Vector2(4,32)),TINT)
	draw_string(font,corner+Vector2(16,22),_notice,HORIZONTAL_ALIGNMENT_LEFT,-1,18,Color("ffe2cc"))


# ---- the strip: what was loose, what it was made into, and what went when

var _pointer := Vector2(-1,-1)


func _strip() -> Rect2:
	var area: Rect2 = wb.host.view_content_rect()
	return Rect2(8,area.end.y-116,252,108)


func _span() -> int: return maxi(900,ticks()+60)


func _turn_at(x: float) -> int:
	var box := _strip().grow_individual(-8,0,-8,0)
	return clampi(int((x-box.position.x)/box.size.x*_span()),0,_span())


# On a sheet of its own: it changes a few times a second, the captions every frame.
func _draw_strip() -> void:
	var plate := _strip()
	var box := plate.grow_individual(-8,-48,-8,-6)
	var span := float(_span())
	var font := get_theme_default_font()
	_sheet.draw_rect(plate,Color("0a1620d8"))
	_sheet.draw_rect(Rect2(plate.position,Vector2(4,plate.size.y)),TINT)
	var place := func(turn: float, share: float) -> Vector2: return Vector2(box.position.x+turn/span*box.size.x,box.end.y-share*box.size.y)
	var step := maxi(1,int(span/box.size.x))
	for which: int in 2: # Every loose piece, and brighter the ones still moving.
		var hill := PackedVector2Array([Vector2(box.position.x,box.end.y)])
		for turn: int in range(0,history.size()/2,step): hill.append(place.call(float(turn),float(history[turn*2+which])/slots))
		hill.append(Vector2(hill[-1].x,box.end.y))
		if peak.loose > 0 and hill.size() > 4:
			for i: int in range(1,hill.size()-2):
				var wide := hill[i+1].x-hill[i].x
				_sheet.draw_rect(Rect2(hill[i],Vector2(wide,box.end.y-hill[i].y)),Color(TINT,0.28))
	var groups := STRIP.size()
	var samples := mix.size()/groups
	var x := plate.position.x+12
	var y := plate.position.y+13
	for group: int in groups:
		var top := 1
		for i: int in samples: top = maxi(top,mix[i*groups+group])
		var line := PackedVector2Array()
		for i: int in samples: line.append(place.call(float((i+1)*MIX_EVERY),float(mix[i*groups+group])/top))
		if line.size() > 1: _sheet.draw_polyline(line,STRIP[group][2],1.5,true)
		var words := "%s %d" % [STRIP[group][0],mix[-groups+group] if samples > 0 else 0]
		var long := font.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x
		if x+long > plate.end.x-6:
			x = plate.position.x+12
			y += 15
		_sheet.draw_string(font,Vector2(x,y),words,HORIZONTAL_ALIGNMENT_LEFT,-1,12,STRIP[group][2])
		x += long+14
	for event: Dictionary in events:
		var colour: Color = {"joint":Color("ffe2cc"),"crushed":Color("ff5a3c"),"laid":Color("7fe3a0")}.get(event.kind,Color.TRANSPARENT)
		if colour.a > 0.0: _sheet.draw_rect(Rect2(place.call(float(event.tick),1.0)-Vector2(1,2),Vector2(2,5)),colour)
	if _pointer.x >= 0:
		var turn := _turn_at(_pointer.x)
		_sheet.draw_line(Vector2(_pointer.x,box.position.y),Vector2(_pointer.x,box.end.y),Color.WHITE)
		var words := "%.1f s · click to %s" % [turn/60.0,"see it again" if turn <= ticks() else "wind forward"]
		_sheet.draw_string(font,Vector2(plate.position.x+6,plate.position.y-6),words,HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color.WHITE)
	if _wind_to >= 0: _sheet.draw_string(font,Vector2(plate.position.x+6,plate.position.y-22),"Winding to %.1f s …" % (_wind_to/60.0),HORIZONTAL_ALIGNMENT_LEFT,-1,14,TINT)


## What happened, for the receipts and the debrief.
func report() -> Dictionary:
	return {"show":show_id,"tier":tier,"fall":fall,"ticks":ticks(),"standing":model.held(),"broken":model.broken.size(),"laid":laid,"crumbled":crumbled,"peak":peak.duplicate(),"bodies":slots,"waits":Array(waits),
		"still_waiting":waiting.map(func(row: Dictionary) -> int: return ticks()-int(row.since) if not row.loose.is_empty() else -1).filter(func(turns: int) -> bool: return turns >= 0),
		"waiting":waiting.size(),"events":events.duplicate(true)}
