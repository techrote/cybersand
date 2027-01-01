extends PopupPanel

## Compact control for the opt-in relief and local light. Every slider changes the live picture at once.
## Four pages, by what a value belongs to: the lamps, what their light falls on, the air between, and the finished picture.
## The WebGL preview uses only the authored fixtures, camera and three visible controls.
const FILE := "user://workbench/lighting.json"
const NIGHT := {"on":true,"relief":1.0,"light":1.0,"shadow":0.8,"ambient":0.6,"mirror":0.8,"foliage":0.8,"surface":1.0,"lamps":1.0,"torch":0.0,"flame":1.0,"placed":1.0,"shafts":0.6,"haze":0.15,"bloom":0.35,"glow_from":0.42,"exposure":1.0,"contrast":1.0,"colour":1.0}
# What each level costs is set in material_relief.gd: reach of local light, rays and taps of placed lights, bloom levels.
const LEVELS := ["Performance · GTX 1650 Super","Balanced","High · TITAN RTX"]
# value, label, what it does. Ranges are in CyberAirPresets.RANGES, CyberPilotLight.RANGES or MOST, otherwise 0 to 1.6.
const PAGES := {
	"Sources":[["ambient","Daylight","Lower it for night: the lamps do the rest"],["light","Lamp light","All light from lamps, fire and glowing things together"],
		["placed","Placed lights","Every spot, tube, panel, projector and sky key together"],["lamps","Machine lamps","Headlamps, engine glow and charge light carried by the machines"],
		["area","Glowing surfaces","Every lit panel, tube and fire lights the room as the shape it is. 0 goes back to separate round lamps"],["living","Living light","How strongly plants, coral and fungus shine"],
		["carry","Light carries","How far light goes before clear air has taken most of it"],["bounce","Colour bounce","Lit surfaces pass light on in their own colour. It carries light round corners and makes none"],
		["shadow","Shadows","Solid cells block light"],["soft","Shadow softness","Widens or sharpens the edge of every placed light's shadow. 1 is as authored"],
		["layers","Light keeps its depth","Right: a lamp on a rear layer lights that layer and catches the edges of what stands in front. Left: every lamp shines as if it stood in Play"],["cast","Actors cast shadows","Players, walkers and machines throw the shadow of the shape they have at that moment"],
		["cues","Aim and tool light","A fine line along a tool's own aim, a mark where it ends, and a short glow where something was done. 0 draws the plain marks"],["torch","Light at cursor","For looking around while editing. It follows the mouse and not the pilot"]],
	"Surfaces":[["gloss","Highlights","Each lamp by itself, tight on glaze and glass, broad on worn metal, hardly there on brick"],["wet","Wet surfaces","What water has been on is darker and glossier until it dries"],
		["reflect","Reflections","Water and wet or polished floors show the lit picture above them"],["mirror","Water mirror","The same for water alone"],
		["damp","Rain-wet","As if it had been raining: upward faces, streaks and dripping ledges. A look, and no water"],["touch","Contact shade","Shade where things stand close together. Light from all round loses most"],
		["relief","Relief","Grooves, seams and rounded edges on built surfaces"],["surface","Texture","Each material's own surface: bark, leaves, cast metal, stains, rubbed edges"],
		["rim","Edge light","Light behind a body catches its outline"],["foliage","Foliage","Light through leaves, slow gusts and a faint night glow"]],
	"Atmosphere":[["air","Air density","Dust, steam and damp between the layers, lit by the lamps around it"],["aim","Beams or glow","Right: narrow beams stand out in the air. Left: light spreads through the room"],
		["drift","Drifting banks","How uneven the air is"],["settle","Lies on floors","Air gathers over solid ground"],
		["depth","Distance haze","A layer further back loses colour and contrast"],["ground","Shade behind","What stands in front darkens what hangs behind it"],
		["motes","Motes","Specks that show the light they hang in"],["sky","Far view","How much of its painted brightness the sky and the far town keep by themselves. 0 waits for daylight"],
		["haze","Screen mist","An older, flatter mist over everything behind Play. It works without the rest of this page"],["shafts","Screen beams","An older brightening of placed beams. It works without the rest of this page"]],
	"Picture":[["bloom","Bloom","Light spilling from the brightest parts"],["glow_from","Bloom starts at","How bright something has to be before it spills any"],
		["exposure","Exposure","Never changes by itself"],["contrast","Contrast","Around the middle tones"],["colour","Colour","0 is grey"],["flame","Flame and smoke","Tongues of flame, soft smoke and steam. 0 shows plain cells"],
		["actor","Actors in the dark","A player and machines keep this much of their colour without light. 0 leaves them as dark as the room"],["select","Strength of marking","How strongly the marking chosen below shows"],["steady","Steady light","Smooths light and air over a few frames. 0 follows every frame"]]}
const SHOWS := ["Finished picture","Light alone, on grey","What shines by itself","Light in the air","What is left without light ×12"]
const SWITCHED := ["area","air","depth","ground","rim","bounce","living","layers","cast","motes","sky","gloss","wet","damp","reflect","touch","cues"]
const MODES := ["Off","Mark what blocks","Show the way through","Distance alone","Show the facts"]
const MODE_TIPS := ["The air follows distance and light only","Haze lies on everything that stops a walker","Haze stands in recesses and scenery. Floors and ladders stay clear",
	"Even air, thicker with every layer","Orange blocks. Green is a one-way deck or ladder. Yellow is loose or liquid. Blue hangs behind"]
const STYLES := ["Haze","Plasma","Cold mist"]
const DEPTH := {"actor":0.2,"style":0.0,"mode":0.0,"select":0.7,"volume":1.0,"far":1.0,"steady":0.6,"cues":0.6,"trails":0.0}
const MOST := {"actor":1.0,"mode":4.0,"style":2.0,"quality":2.0,"volume":2.0,"far":2.0,"select":1.5,"steady":1.0,"ambient":1.0,"shadow":1.0,"mirror":1.0,"foliage":1.0,"surface":1.5,"torch":1.5,"flame":1.0,"haze":1.0,"glow_from":0.95,"cues":1.5,"trails":1.0}
const MACHINES := {"painted":true,"contact":true,"names":false}      # work without Vulkan too
const TORCH := [["flash_power","Power","How bright the pilot's torch is"],["flash_width","Width°","How far its cone opens"],["flash_reach","Reach","Cells"],["flash_warm","Warmth","From cold white to lamp yellow"]]
const PREVIEW := "WebGL preview · No shadows, mount damage, material relief or automatic lights."
const PREVIEW_KEYS := ["ambient", "placed", "torch"]
const LOOK := 3                            # of the saved file. 1 had the legacy picture as its default, 2 knew nothing of surfaces
const LATER := ["shape","gloss","wet","damp","reflect","touch"]     # values a file of version 2 does not have
var wb: Control
var values: Dictionary = NIGHT.merged(MACHINES).merged({"quality":1.0,"follow":true,"atmosphere":true,"surfaces":{}}).merged(DEPTH).merged(CyberAirPresets.values("industrial")).merged(_torch())
var _air_page: Control                     # any page but the web's own
var _air_rows := {}                        # value -> [slider, figure, switch or null]: what a look sets, and everything beside it
var _sliders := {}                         # the same rows, for the values of the picture itself
var _before := {}                          # what a row was at before it was switched off
var _preset := OptionButton.new()
var _mode := OptionButton.new()
var _style := OptionButton.new()
var _volume := OptionButton.new()
var _far := OptionButton.new()
var _show := OptionButton.new()               # never saved: a way of looking, not a look
var _tint := ColorPickerButton.new()
var _air_note := Label.new()
var _atmosphere := CheckButton.new()
var _shape := CheckButton.new()
var _trails := CheckButton.new()
var _flash := CheckButton.new()
var _focus := CheckButton.new()
var _flash_key := OptionButton.new()
var _torch_rows := {}
var _on := CheckButton.new()
var _state := Label.new()
var _painted := CheckButton.new()
var _contact := CheckButton.new()
var _names := CheckButton.new()
var _level := OptionButton.new()
var tuner: VBoxContainer
var notice: HBoxContainer


static func _torch() -> Dictionary:
	var out := {"flash":false,"flash_key":"L"}
	for key: String in CyberPilotLight.RANGES: out[key] = CyberPilotLight.RANGES[key][2]
	return out


static func _most(key: String) -> float:
	return CyberAirPresets.RANGES[key][1] if CyberAirPresets.RANGES.has(key) else MOST.get(key,1.6)


func mount(bench: Control) -> void:
	wb = bench
	# A saved choice wins. Explicit fallback launches keep their plain path.
	var asked: bool = "--lighting" in OS.get_cmdline_user_args() or (wb._default_desk and not OS.has_feature("web"))
	asked = asked or (OS.get_name() in ["Windows","Linux","macOS"] and RenderingServer.get_current_rendering_driver_name() == "vulkan")
	values.on = asked
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(FILE)) if FileAccess.file_exists(FILE) else null
	if saved is Dictionary:
		saved.erase("flash")           # the torch is lit by a map or by hand, never by a file
		take(saved)
	for argument: String in OS.get_cmdline_user_args():           # --picture=performance, balanced or high
		if argument.begins_with("--picture="): values.quality = float(maxi(0,["performance","balanced","high"].find(argument.trim_prefix("--picture="))))
		if argument.begins_with("--picture="): values.volume = values.quality
		# --air=industrial and the like: what maps without air of their own start with, this time.
		if argument.begins_with("--air=") and CyberAirPresets.PRESETS.has(argument.trim_prefix("--air=")): values.merge(CyberAirPresets.values(argument.trim_prefix("--air=")),true)
	var web := OS.has_feature("web")
	var box := VBoxContainer.new()
	add_child(box)
	var top := HBoxContainer.new()
	box.add_child(top)
	_on.text = "WebGL light preview" if web else "Relief and local light"
	_on.toggled.connect(func(on: bool) -> void: change("on",on))
	top.add_child(_on)
	_button(top,"Night defaults","The Sources, Surfaces and Picture values this started with",func() -> void:
		var on: bool = values.on
		values.merge(NIGHT,true)
		values.on = on
		apply())
	for text: String in LEVELS: _level.add_item(text)
	_level.tooltip_text = "Performance shortens local light and halves the rays of placed lights. The materials and the lights themselves stay."
	_level.item_selected.connect(func(i: int) -> void:
		values.volume = float(i)
		change("quality",float(i)))
	top.add_child(_level)
	_level.visible = not web
	_button(top,"Effects off","No bloom, screen mist, screen beams or grade. Relief, light and shadow stay.",func() -> void:
		values.merge({"bloom":0.0,"haze":0.0,"shafts":0.0,"exposure":1.0,"contrast":1.0,"colour":1.0},true)
		apply()).visible = not web
	_button(top,"Lights and backdrops…","Place and turn lamps in the World",func() -> void:
		hide()
		wb.light_rig.open(0))
	if web: _build_preview(box)
	else: _build_pages(box)
	var machines := HFlowContainer.new()
	box.add_child(machines)
	for row: Array in [[_painted,"Painted machines","Off shows the bare collider shapes","painted"],[_contact,"Contact shadows","Dark where a machine meets the ground, and a landing mark below it","contact"],[_names,"Names in play","Name tags always show while paused. This keeps them on while playing","names"]]:
		_check(machines,row[0],row[1],row[2],func(on: bool) -> void: change(row[3],on))
	_state.add_theme_font_size_override("font_size",12)
	box.add_child(_state)
	wb.add_child(self)
	apply(false)
	# Godot changes driver by itself when Vulkan is missing. Say which one is running and what that means.
	var driver := RenderingServer.get_current_rendering_driver_name()
	if web: return
	if asked and not CyberMaterialRelief.available().is_empty():
		_fallback_notice("No Vulkan here, so lighting is off. This is the plain %s picture." % driver)
	elif asked and driver != "vulkan":
		_fallback_notice("No Vulkan here. Lighting runs on %s instead and may look or perform differently." % driver)


func _button(parent: Control, text: String, hint: String, act: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.tooltip_text = hint
	b.pressed.connect(act)
	parent.add_child(b)
	return b


func _check(parent: Control, box: CheckButton, text: String, hint: String, act: Callable) -> void:
	box.text = text
	box.tooltip_text = hint
	box.toggled.connect(act)
	parent.add_child(box)


func _build_preview(box: VBoxContainer) -> void:
	var grid := _grid(box)
	for row: Array in PAGES.Sources: if row[0] in PREVIEW_KEYS: _row(grid,row)


func _grid(parent: Control) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation",18)
	parent.add_child(grid)
	return grid


func _row(grid: GridContainer, row: Array) -> void:
	var key: String = row[0]
	var cells := HBoxContainer.new()
	var box_: CheckBox = null
	if key in SWITCHED:
		box_ = CheckBox.new()
		box_.text = row[1]
		box_.custom_minimum_size.x = 168
		box_.tooltip_text = "Off, or back to where it was"
		box_.toggled.connect(_switch.bind(key))
		cells.add_child(box_)
	else:
		var label := Label.new()
		label.text = row[1]
		label.custom_minimum_size.x = 168
		cells.add_child(label)
	var slider := HSlider.new()
	slider.max_value = _most(key)
	slider.step = 0.05
	slider.custom_minimum_size = Vector2(180,20)
	slider.tooltip_text = row[2]
	slider.value_changed.connect(func(v: float) -> void:
		if key == "ambient" or CyberAirPresets.RANGES.has(key): _own()
		change(key,v))
	cells.add_child(slider)
	var figure := Label.new()
	figure.custom_minimum_size.x = 36
	cells.add_child(figure)
	(_sliders if NIGHT.has(key) else _air_rows)[key] = [slider,figure,box_]
	grid.add_child(cells)


func _build_pages(box: VBoxContainer) -> void:
	# A look sets values of every page, so it stands above them.
	var line := HFlowContainer.new()
	box.add_child(line)
	var title := Label.new()
	title.text = "Look"
	line.add_child(title)
	for id: String in CyberAirPresets.NAMES: _preset.add_item(CyberAirPresets.NAMES[id])
	_preset.add_item("Your own")
	_preset.add_item("The map's own")
	_preset.tooltip_text = "A starting point. The picture fades to it, and every slider below stays yours to move"
	_preset.item_selected.connect(_pick_preset)
	line.add_child(_preset)
	_button(line,"Keep with map","Save these values in the scene beside its lights. Save start writes the file. Zones of the map stay",keep_with_map)
	_tint.custom_minimum_size = Vector2(44,0)
	_tint.edit_alpha = false
	_tint.tooltip_text = "Colour of unlit air"
	_tint.color_changed.connect(func(c: Color) -> void:
		values.follow = false
		values.merge({"tint_r":c.r,"tint_g":c.g,"tint_b":c.b},true)
		apply())
	line.add_child(_tint)
	for text: String in SHOWS: _show.add_item(text)
	_show.tooltip_text = "Look into the light. Bloom and grading are left out while it is on, and nothing is saved"
	_show.item_selected.connect(func(i: int) -> void: if is_instance_valid(wb.host.material_relief): wb.host.material_relief.settings.show = float(i))
	line.add_child(_show)
	var pages := TabContainer.new()
	box.add_child(pages)
	_air_page = pages
	for name_: String in PAGES:
		var page := VBoxContainer.new()
		page.name = name_
		pages.add_child(page)
		if name_ == "Atmosphere": _check(page,_atmosphere,"Atmosphere","Off: nothing hangs in the air. No haze, dust, mist, beams or fading with distance, whichever page set them. Every value is kept for when it comes back, and every light, shadow and bounce stays",func(on: bool) -> void: change("atmosphere",on))
		var grid := _grid(page)
		for row: Array in PAGES[name_]: _row(grid,row)
		match name_:
			"Sources": _build_torch(page)
			"Surfaces":
				page.add_child(HSeparator.new())
				tuner = preload("res://scripts/workbench_surface_tuner.gd").new()
				page.add_child(tuner)
			"Picture": _build_help(page)
	tuner.mount(self)


func _build_torch(page: VBoxContainer) -> void:
	var line := HFlowContainer.new()
	page.add_child(line)
	_check(line,_shape,"Lamps shine from their real shape","A tube or a panel lights from all of its length, and every headlamp has shadows of its own. Off gives tubes three points, as before",func(on: bool) -> void:
		_own()
		change("shape",float(on)))
	_check(line,_flash,"Pilot's torch","The piloted actor carries it and it points at the cursor, or where the right stick points",func(on: bool) -> void: change("flash",on))
	_check(line,_focus,"Hot middle","A bright core with a softer spill round it. Off is an even cone",func(on: bool) -> void: change("flash_focus",float(on)))
	var label := Label.new()
	label.text = "Key"
	line.add_child(label)
	for key: String in CyberPilotLight.KEYS: _flash_key.add_item(key)
	_flash_key.tooltip_text = "Works while playing, when the pilot, a tool or the editor does not want that key. Right stick click works too"
	_flash_key.item_selected.connect(func(i: int) -> void: change("flash_key",CyberPilotLight.KEYS.keys()[i]))
	line.add_child(_flash_key)
	var grid := _grid(page)
	for row: Array in TORCH:
		var cells := HBoxContainer.new()
		var name_ := Label.new()
		name_.text = "Torch · "+row[1]
		name_.custom_minimum_size.x = 168
		cells.add_child(name_)
		var limit: Array = CyberPilotLight.RANGES[row[0]]
		var slider := HSlider.new()
		slider.min_value = limit[0]
		slider.max_value = limit[1]
		slider.step = 0.05 if limit[1] <= 4.0 else 2.0
		slider.custom_minimum_size = Vector2(180,20)
		slider.tooltip_text = row[2]
		slider.value_changed.connect(func(v: float) -> void: change(row[0],v))
		cells.add_child(slider)
		var figure := Label.new()
		figure.custom_minimum_size.x = 36
		cells.add_child(figure)
		_torch_rows[row[0]] = [slider,figure]
		grid.add_child(cells)


func _build_help(page: VBoxContainer) -> void:
	var help := HFlowContainer.new()
	page.add_child(help)
	for row: Array in [[_mode,MODES,"mode","What blocks a player, from the published colliders and never from how a thing looks"],
			[_style,STYLES,"style","What marks the things that block: haze on them, arcs along them, or mist lying over them"],
			[_volume,["Coarse air","Balanced air","Fine air"],"volume","How finely light and air are worked out. Coarse works the light out every other frame"],
			[_far,["Less detail everywhere","Less detail far out","Full detail everywhere"],"far","What is given up when a cell is hardly a pixel"]]:
		for text: String in row[1]: row[0].add_item(text)
		row[0].tooltip_text = row[3]
		row[0].item_selected.connect(func(i: int) -> void: change(row[2],float(i)))
		help.add_child(row[0])
	for i: int in MODES.size(): _mode.set_item_tooltip(i,MODE_TIPS[i])
	_check(help,_trails,"Fading copies behind a fast runner","A matter of style, for the actors whose painting offers it. They never cast a shadow",func(on: bool) -> void: change("trails",float(on)))
	_air_note.add_theme_font_size_override("font_size",12)
	page.add_child(_air_note)


# Stays until dismissed: the status line is replaced by the next action.
func _fallback_notice(text: String) -> void:
	notice = HBoxContainer.new()
	var label := Label.new()
	label.text = text
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	notice.add_child(label)
	var dismiss := Button.new()
	dismiss.text = "Dismiss"
	dismiss.focus_mode = Control.FOCUS_NONE
	dismiss.pressed.connect(notice.hide)
	notice.add_child(dismiss)
	wb.add_child(notice)

# From a file: what is not a known switch or a strength within reach is left as it was.
func take(look: Dictionary) -> void:
	# A file from when the legacy picture was the default, and nobody had chosen anything else, gets the present default.
	if not look.has("look") and ["area","air","depth","ground","rim","bounce","motes"].all(func(key: String) -> bool: return look.get(key) is float and look[key] == 0.0):
		look = look.merged(CyberAirPresets.values("industrial"),true)
	# And one from before surfaces, where the legacy picture was chosen on purpose, goes on showing it.
	elif look.get("area") is float and look.area == 0.0 and look.get("layers") is float and look.layers == 0.0 and not look.has("shape"):
		var legacy := CyberAirPresets.values("before")
		for key: String in LATER: look[key] = legacy[key]
	for key: String in ["on","follow","atmosphere","flash"]+MACHINES.keys(): if look.get(key) is bool: values[key] = look[key]
	for key: String in NIGHT.keys()+["quality"]+DEPTH.keys()+CyberAirPresets.RANGES.keys():
		if key != "on" and look.get(key) is float and is_finite(look[key]): values[key] = clampf(look[key],0.0,_most(key))
	for key: String in CyberPilotLight.RANGES:
		if look.get(key) is float and is_finite(look[key]): values[key] = clampf(look[key],CyberPilotLight.RANGES[key][0],CyberPilotLight.RANGES[key][1])
	if look.get("flash_key") is String and CyberPilotLight.KEYS.has(look.flash_key): values.flash_key = look.flash_key
	if CyberMaterialSurface.valid(look.get("surfaces")): values.surfaces = CyberMaterialSurface.canonical(look.surfaces)

func change(key: String, value: Variant) -> void:
	if values.get(key) == value: return
	values[key] = value
	apply()

# A map may ask for its own light. It is used only while the user has the pass switched on.
func suggest(look: Dictionary) -> void:
	for key: String in NIGHT:
		if key != "on" and look.has(key): values[key] = float(look[key])
	for key: String in DEPTH.keys()+CyberAirPresets.RANGES.keys(): if look.has(key): values[key] = float(look[key])
	if look.has("follow"): values.follow = bool(look.follow)
	if look.has("atmosphere"): values.atmosphere = bool(look.atmosphere)
	if look.get("flash") is bool: values.flash = look.flash
	apply(false)

func apply(keep: bool = true) -> void:
	var wanted: Dictionary = values.duplicate() if values.on else {}
	for key: String in ["on"]+MACHINES.keys(): wanted.erase(key)
	var overlay: Control = wb.host.physical_actor_overlay
	if overlay != null: overlay.show_machines(values.painted,values.contact)
	_painted.set_pressed_no_signal(values.painted)
	_contact.set_pressed_no_signal(values.contact)
	_names.set_pressed_no_signal(values.names)
	_level.select(int(values.quality))
	var reason: String = wb.host.set_material_relief(wanted)
	# The key may put the torch out as well as this page.
	if is_instance_valid(wb.host.material_relief) and wb.host.material_relief.pilot_light != null: wb.host.material_relief.pilot_light.changed = func(on: bool) -> void:
		values.flash = on
		_show_torch()
		_write()
	_on.set_pressed_no_signal(values.on and reason.is_empty())
	_show_air()
	_state.text = reason if not reason.is_empty() else "Running on %s." % RenderingServer.get_video_adapter_name() if values.on else "Off. The ordinary picture is unchanged."
	if not values.on and not CyberMaterialRelief.available().is_empty(): _state.text = CyberMaterialRelief.available()
	if OS.has_feature("web") and reason.is_empty():
		_state.text = ("On · " if values.on else "Off · ") + PREVIEW
	if keep: _write()


func _write() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FILE.get_base_dir()))
	var file := FileAccess.open(FILE,FileAccess.WRITE)
	var kept := values.merged({"look":LOOK})
	kept.erase("flash")
	if file != null: file.store_string(JSON.stringify(kept))


# A hand on a slider takes over from the map, starting where the picture stands.
func _own() -> void:
	if not _following(): return
	values.follow = false
	var relief: Variant = wb.host.material_relief
	if is_instance_valid(relief): for key: String in ["ambient"]+CyberAirPresets.RANGES.keys(): values[key] = float(relief.wanted().get(key,values[key]))


func _following() -> bool:
	return values.follow and not _map_air().is_empty()


# What the picture has now. While the map's own look is followed that is the map's, zone by zone, and not what was last
# set here. Looking at it does not take it over; a hand on a slider does, see _own().
func shown(key: String) -> float:
	var relief: Variant = wb.host.material_relief
	if not _following() or not is_instance_valid(relief): return float(values[key])
	return float(relief.wanted().get(key,values[key]))


func _map_air() -> Dictionary:
	return wb.strata.air() if is_instance_valid(wb.strata) else {}


## What tunes the surfaces now: the map's own, then the player's on top.
func surface_sets() -> Array:
	return [wb.strata.surfaces() if is_instance_valid(wb.strata) else {},values.surfaces]


func world_input(event: InputEvent) -> bool:
	return tuner != null and tuner.world_input(event)


func _pick_preset(i: int) -> void:
	var ids := CyberAirPresets.NAMES.keys()
	values.follow = i == ids.size()+1
	if i < ids.size():
		values.merge(CyberAirPresets.values(ids[i]),true)
		# A mood brings its own daylight and gives the former one back when it leaves.
		var mood: Dictionary = CyberAirPresets.PRESETS[ids[i]]
		if mood.has(CyberAirPresets.DAY):
			if not _before.has("ambient"): _before.ambient = values.ambient
			values.ambient = mood[CyberAirPresets.DAY]
		elif _before.has("ambient"):
			values.ambient = _before.ambient
			_before.erase("ambient")
	apply()


func _switch(on: bool, key: String) -> void:
	if CyberAirPresets.RANGES.has(key): _own()
	if on: values[key] = float(_before.get(key,CyberAirPresets.RANGES[key][2] if CyberAirPresets.RANGES.has(key) else DEPTH[key]))
	else:
		if float(values[key]) > 0.0: _before[key] = values[key]
		values[key] = 0.0
	if on and values[key] == 0.0: values[key] = 0.6           # rain-wet is off until somebody wants it
	apply()


## The player's present look becomes the map's. Any zones the map has stay as they are.
func keep_with_map() -> bool:
	if _following(): return true             # it is the map's already
	var air := _map_air().duplicate(true)
	if air.is_empty(): air = CyberAirPresets.fresh()
	var now := {}
	for key: String in CyberAirPresets.RANGES: now[key] = snappedf(float(values[key]),0.001)
	air.preset = _preset_of(now,"industrial")
	air["values"] = {CyberAirPresets.DAY:snappedf(float(values.ambient),0.001)}
	var base := CyberAirPresets.values(air.preset)
	for key: String in now: if not is_equal_approx(now[key],base[key]): air["values"][key] = now[key]
	var done: bool = wb.ensure_strata().set_scenery({"air":air})
	if done: values.follow = true
	apply()
	return done


func _preset_of(now: Dictionary, otherwise: String) -> String:
	for id: String in CyberAirPresets.NAMES:
		var all := CyberAirPresets.values(id)
		if all.keys().all(func(key: String) -> bool: return absf(float(now[key])-float(all[key])) < 0.011): return id
	return otherwise


func _show_air() -> void:
	_read_back()
	if _air_page == null: return
	var own := _map_air()
	var ids := CyberAirPresets.NAMES.keys()
	var id := _preset_of(values,"")
	_preset.set_item_disabled(ids.size()+1,own.is_empty())
	_preset.select(ids.size()+1 if values.follow and not own.is_empty() else ids.find(id) if not id.is_empty() else ids.size())
	_mode.select(int(values.mode))
	_style.select(int(values.style))
	_style.disabled = int(values.mode) != 1
	_volume.select(int(values.volume))
	_far.select(int(values.far))
	_trails.set_pressed_no_signal(values.trails > 0.0)
	_atmosphere.set_pressed_no_signal(values.atmosphere)
	_air_note.text = MODE_TIPS[int(values.mode)]
	_show_torch()


func _show_torch() -> void:
	if _torch_rows.is_empty(): return
	_flash.set_pressed_no_signal(values.flash)
	_flash.disabled = shown("shape") <= 0.0
	_focus.set_pressed_no_signal(values.flash_focus > 0.5)
	_flash_key.select(CyberPilotLight.KEYS.keys().find(values.flash_key))
	for key: String in _torch_rows:
		_torch_rows[key][0].set_value_no_signal(values[key])
		_torch_rows[key][1].text = ("%.2f" if CyberPilotLight.RANGES[key][1] <= 4.0 else "%d") % values[key]


func _read_back() -> void:
	_tint.color = Color(shown("tint_r"),shown("tint_g"),shown("tint_b"))
	_shape.set_pressed_no_signal(shown("shape") > 0.0)
	for rows: Dictionary in [_air_rows,_sliders]:
		for key: String in rows:
			var now := shown(key)
			rows[key][0].set_value_no_signal(now)
			# Held off by the one switch, not lost: the value stays where it was and says so.
			var held: bool = not values.atmosphere and (key in CyberAirPresets.ATMOSPHERE and key != "sky" or key in ["haze","shafts"])
			rows[key][0].editable = not held
			rows[key][1].text = "off" if held else "%.2f" % now
			if rows[key][2] != null: rows[key][2].set_pressed_no_signal(now > 0.0)


func _process(_delta: float) -> void:
	if not visible or not values.on or wb.host.material_relief == null: return
	if OS.has_feature("web"):
		_state.text = "%d visible light points · %s" % [wb.host.material_relief.preview_points, PREVIEW]
		return
	var relief: CyberMaterialRelief = wb.host.material_relief
	_state.text = "%s · light and shadow %.2f ms of GPU time a frame, before the drawing itself" % [RenderingServer.get_video_adapter_name(),relief.pass_ms]
	if relief.emitters != null: _state.text += " · %d lamps in %d sections" % [relief.emitters.lamp_count(),relief.emitters.count()]
	if _following(): _read_back()      # a zone may have been crossed since
	if int(values.mode) > 0 and relief.depth.source == "none": _air_note.text = "Nothing has published colliders yet. Add an actor or turn Breakable on, and this fills in."

func open() -> bool:
	if OS.has_feature("web"): popup_centered_clamped(Vector2i(760,190))
	else: popup_centered(Vector2i(860,300))
	return true
