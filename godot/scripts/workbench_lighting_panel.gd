extends PopupPanel

## Compact control for the opt-in relief and local light. Every slider changes the live picture at once.
## The WebGL preview uses only the authored fixtures, camera and three visible controls.
const FILE := "user://workbench/lighting.json"
const NIGHT := {"on":true,"relief":1.0,"light":1.0,"shadow":0.8,"ambient":0.6,"mirror":0.8,"foliage":0.8,"surface":1.0,"lamps":1.0,"torch":0.0,"flame":1.0,"placed":1.0,"shafts":0.6,"haze":0.15,"bloom":0.35,"exposure":1.0,"contrast":1.0,"colour":1.0}
# What each level costs is set in material_relief.gd: reach of local light, rays and taps of placed lights, bloom levels.
const LEVELS := ["Performance · GTX 1650 Super","Balanced","High · TITAN RTX"]
const ROWS := [["relief","Relief",1.6,"Grooves, seams and rounded edges on built surfaces"],["light","Lamp light",1.6,"Fire, lava, neon and lit lamps light what is near them"],
	["shadow","Shadows",1.0,"Solid cells block that light"],["ambient","Daylight",1.0,"Lower it for night: the lamps do the rest"],
	["mirror","Water mirror",1.0,"Calm liquid reflects what stands above it"],["foliage","Foliage",1.0,"Light through leaves, slow gusts and a faint night glow"],
	["surface","Texture",1.5,"Each material's own surface: bark, leaves, cast metal, stains, rubbed edges, contact shadow"],
	["lamps","Machine lamps",1.6,"Headlamps, engine glow and charge light carried by the machines"],
	["torch","Torch at cursor",1.5,"A warm light that follows the mouse"],
	["placed","Placed lights",1.6,"Every spot, strip, projector and sky key together"],["flame","Flame and smoke",1.0,"Tongues of flame, soft smoke and steam. 0 shows plain cells"],
	["shafts","Beams in air",1.6,"Dust, smoke and steam show a beam passing"],["haze","Distance haze",1.0,"Mist over what lies behind the play layer"],
	["bloom","Bloom",1.6,"Light spilling from the brightest parts"],["exposure","Exposure",1.6,"Never changes by itself"],
	["contrast","Contrast",1.6,"1 leaves the picture as painted"],["colour","Colour",1.6,"0 is grey, 1 as painted"]]
# How light works, what hangs in the air, and help in telling what blocks a player. 0 switches a row off.
const AIR_ROWS := [["area","Glowing surfaces","Every lit panel, tube and fire lights the room as the shape it is. 0 goes back to separate round lamps"],
	["carry","Light carries","How far light goes before clear air has taken most of it"],
	["soft","Shadow softness","Widens or sharpens the edge of every placed light's shadow. 1 is as authored"],
	["bounce","Colour bounce","Lit surfaces pass light on in their own colour. It carries light round corners and makes none"],
	["living","Living light","How strongly plants, coral and fungus shine"],
	["layers","Light keeps its depth","Right: a lamp on a rear layer lights that layer and catches the edges of what stands in front. Left: every lamp shines as if it stood in Play"],
	["cast","Actors cast shadows","Players, walkers and machines throw the shadow of the shape they have at that moment"],
	["ground","Shade behind","What stands in front darkens what hangs behind it"],
	["rim","Edge light","Light behind a body catches its outline"],
	["aim","Beams or glow","Right: narrow beams stand out in the air. Left: light spreads through the room"],
	["air","Air density","Dust, steam and damp between the layers, lit by the lamps around it"],
	["drift","Drifting banks","How uneven the air is"],["settle","Lies on floors","Air gathers over solid ground"],
	["depth","Distance haze","A layer further back loses colour and contrast"],
	["motes","Motes","Specks that show the light they hang in"],
	["sky","Far view","How much of its painted brightness the sky and the far town keep by themselves. 0 waits for daylight"]]
const SHOWS := ["Finished picture","Light alone, on grey","What shines by itself","Light in the air","What is left without light ×12"]
const SWITCHED := ["area","air","depth","ground","rim","bounce","living","layers","cast","motes","sky"]
const MODES := ["Off","Mark what blocks","Show the way through","Distance alone","Show the facts"]
const MODE_TIPS := ["The air follows distance and light only","Haze lies on everything that stops a walker","Haze stands in recesses and scenery. Floors and ladders stay clear",
	"Even air, thicker with every layer","Orange blocks. Green is a one-way deck or ladder. Yellow is loose or liquid. Blue hangs behind"]
const STYLES := ["Haze","Plasma","Cold mist"]
const DEPTH := {"actor":0.2,"style":0.0,"mode":0.0,"select":0.7,"volume":1.0,"far":1.0,"steady":0.6}
const MOST := {"actor":1.0,"mode":4.0,"style":2.0,"quality":2.0,"volume":2.0,"far":2.0,"soft":2.0,"select":1.5,"steady":1.0}
const MACHINES := {"painted":true,"contact":true,"names":false}      # work without Vulkan too
const PREVIEW := "WebGL preview · No shadows, mount damage, material relief or automatic lights."
const PREVIEW_KEYS := ["ambient", "placed", "torch"]
var wb: Control
var values: Dictionary = NIGHT.merged(MACHINES).merged({"quality":1.0,"follow":true,"atmosphere":true}).merged(DEPTH).merged(CyberAirPresets.values("industrial"))
const LOOK := 2                            # of the saved file. 1 had the legacy picture as its default
var _air_page: VBoxContainer
var _air_rows := {}                        # value -> [slider, figure, switch or null]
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
var _on := CheckButton.new()
var _state := Label.new()
var _painted := CheckButton.new()
var _contact := CheckButton.new()
var _names := CheckButton.new()
var _level := OptionButton.new()
var _sliders := {}
var notice: HBoxContainer

func mount(bench: Control) -> void:
	wb = bench
	# A saved choice wins. Explicit fallback launches keep their plain path.
	var asked: bool = "--lighting" in OS.get_cmdline_user_args() or (wb._default_desk and not OS.has_feature("web"))
	asked = asked or (OS.get_name() in ["Windows","Linux","macOS"] and RenderingServer.get_current_rendering_driver_name() == "vulkan")
	values.on = asked
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(FILE)) if FileAccess.file_exists(FILE) else null
	if saved is Dictionary: take(saved)
	for argument: String in OS.get_cmdline_user_args():           # --picture=performance, balanced or high
		if argument.begins_with("--picture="): values.quality = float(maxi(0,["performance","balanced","high"].find(argument.trim_prefix("--picture="))))
		if argument.begins_with("--picture="): values.volume = values.quality
		# --air=industrial and the like: what maps without air of their own start with, this time.
		if argument.begins_with("--air=") and CyberAirPresets.PRESETS.has(argument.trim_prefix("--air=")): values.merge(CyberAirPresets.values(argument.trim_prefix("--air=")),true)
	var box := VBoxContainer.new()
	add_child(box)
	var top := HBoxContainer.new()
	box.add_child(top)
	_on.text = "WebGL light preview" if OS.has_feature("web") else "Relief and local light"
	_on.toggled.connect(func(on: bool) -> void: change("on",on))
	top.add_child(_on)
	var reset := Button.new()
	reset.text = "Night defaults"
	reset.pressed.connect(func() -> void:
		var on: bool = values.on
		values.merge(NIGHT,true)
		values.on = on
		apply())
	top.add_child(reset)
	for text: String in LEVELS: _level.add_item(text)
	_level.tooltip_text = "Performance shortens local light and halves the rays of placed lights. The materials and the lights themselves stay."
	_level.item_selected.connect(func(i: int) -> void:
		values.volume = float(i)
		change("quality",float(i)))
	top.add_child(_level)
	_level.visible = not OS.has_feature("web")
	var bare := Button.new()
	bare.text = "Effects off"
	bare.tooltip_text = "No bloom, haze, beams or grade. Relief, light and shadow stay."
	bare.pressed.connect(func() -> void:
		values.merge({"bloom":0.0,"haze":0.0,"shafts":0.0,"exposure":1.0,"contrast":1.0,"colour":1.0},true)
		apply())
	top.add_child(bare)
	bare.visible = not OS.has_feature("web")
	var place := Button.new()
	place.text = "Lights and backdrops…"
	place.pressed.connect(func() -> void:
		hide()
		wb.light_rig.open(0))
	top.add_child(place)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation",18)
	# Two pages, because one would be taller than a small window.
	var pages := TabContainer.new()
	pages.tabs_visible = not OS.has_feature("web")
	box.add_child(pages)
	grid.name = "Picture"
	pages.add_child(grid)
	for row: Array in ROWS:
		if OS.has_feature("web") and row[0] not in PREVIEW_KEYS: continue
		var line := HBoxContainer.new()
		var label := Label.new()
		label.text = row[1]
		label.custom_minimum_size.x = 120
		line.add_child(label)
		var slider := HSlider.new()
		slider.max_value = row[2]
		slider.step = 0.05
		slider.custom_minimum_size = Vector2(190,20)
		slider.tooltip_text = row[3]
		slider.value_changed.connect(func(v: float) -> void:
			if row[0] == "ambient": _own()
			change(row[0],v))
		line.add_child(slider)
		var figure := Label.new()
		figure.custom_minimum_size.x = 36
		line.add_child(figure)
		_sliders[row[0]] = [slider,figure]
		grid.add_child(line)
	if not OS.has_feature("web"):
		_build_air(pages)
		pages.current_tab = 1
	var machines := HFlowContainer.new()
	box.add_child(machines)
	for row: Array in [[_painted,"Painted machines","Off shows the bare collider shapes","painted"],[_contact,"Contact shadows","Dark where a machine meets the ground, and a landing mark below it","contact"],[_names,"Names in play","Name tags always show while paused. This keeps them on while playing","names"]]:
		row[0].text = row[1]
		row[0].tooltip_text = row[2]
		row[0].toggled.connect(func(on: bool) -> void: change(row[3],on))
		machines.add_child(row[0])
	_state.add_theme_font_size_override("font_size",12)
	box.add_child(_state)
	wb.add_child(self)
	apply(false)
	# Godot changes driver by itself when Vulkan is missing. Say which one is running and what that means.
	var driver := RenderingServer.get_current_rendering_driver_name()
	if OS.has_feature("web"): return
	if asked and not CyberMaterialRelief.available().is_empty():
		_fallback_notice("No Vulkan here, so lighting is off. This is the plain %s picture." % driver)
	elif asked and driver != "vulkan":
		_fallback_notice("No Vulkan here. Lighting runs on %s instead and may look or perform differently." % driver)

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
	for key: String in ["on","follow","atmosphere"]+MACHINES.keys(): if look.get(key) is bool: values[key] = look[key]
	for key: String in NIGHT.keys()+["quality"]+DEPTH.keys()+CyberAirPresets.RANGES.keys():
		if key != "on" and look.get(key) is float and is_finite(look[key]): values[key] = clampf(look[key],0.0,CyberAirPresets.RANGES[key][1] if CyberAirPresets.RANGES.has(key) else MOST.get(key,1.6))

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
	_on.set_pressed_no_signal(values.on and reason.is_empty())
	for key: String in _sliders:
		_sliders[key][0].set_value_no_signal(values[key])
		_sliders[key][1].text = "%.2f" % values[key]
	_show_air()
	_state.text = reason if not reason.is_empty() else "Running on %s." % RenderingServer.get_video_adapter_name() if values.on else "Off. The ordinary picture is unchanged."
	if not values.on and not CyberMaterialRelief.available().is_empty(): _state.text = CyberMaterialRelief.available()
	if OS.has_feature("web") and reason.is_empty():
		_state.text = ("On · " if values.on else "Off · ") + PREVIEW
	if not keep: return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FILE.get_base_dir()))
	var file := FileAccess.open(FILE,FileAccess.WRITE)
	if file != null: file.store_string(JSON.stringify(values.merged({"look":LOOK})))

func _build_air(box: TabContainer) -> void:
	_air_page = VBoxContainer.new()
	_air_page.name = "Light and atmosphere"
	box.add_child(_air_page)
	var line := HFlowContainer.new()
	_air_page.add_child(line)
	var title := Label.new()
	title.text = "Look"
	line.add_child(title)
	for id: String in CyberAirPresets.NAMES: _preset.add_item(CyberAirPresets.NAMES[id])
	_preset.add_item("Your own")
	_preset.add_item("The map's own")
	_preset.tooltip_text = "A starting point. The picture fades to it, and every slider below stays yours to move"
	_preset.item_selected.connect(_pick_preset)
	line.add_child(_preset)
	var keep := Button.new()
	keep.text = "Keep with map"
	keep.tooltip_text = "Save these values in the scene beside its lights. Save start writes the file. Zones of the map stay"
	keep.pressed.connect(keep_with_map)
	line.add_child(keep)
	_tint.custom_minimum_size = Vector2(44,0)
	_tint.edit_alpha = false
	_tint.tooltip_text = "Colour of unlit air"
	_tint.color_changed.connect(func(c: Color) -> void:
		values.follow = false
		values.merge({"tint_r":c.r,"tint_g":c.g,"tint_b":c.b},true)
		apply())
	line.add_child(_tint)
	var help := HFlowContainer.new()
	_air_page.add_child(help)
	for row: Array in [[_mode,MODES,"mode","What blocks a player, from the published colliders and never from how a thing looks"],
			[_style,STYLES,"style","What marks the things that block: haze on them, arcs along them, or mist lying over them"],
			[_volume,["Coarse air","Balanced air","Fine air"],"volume","How finely light and air are worked out. Coarse works the light out every other frame"],
			[_far,["Less detail everywhere","Less detail far out","Full detail everywhere"],"far","What is given up when a cell is hardly a pixel"]]:
		for text: String in row[1]: row[0].add_item(text)
		row[0].tooltip_text = row[3]
		row[0].item_selected.connect(func(i: int) -> void: change(row[2],float(i)))
		help.add_child(row[0])
	for text: String in SHOWS: _show.add_item(text)
	_show.tooltip_text = "Look into the light. Bloom and grading are left out while it is on, and nothing is saved"
	_show.item_selected.connect(func(i: int) -> void: if is_instance_valid(wb.host.material_relief): wb.host.material_relief.settings.show = float(i))
	help.add_child(_show)
	for i: int in MODES.size(): _mode.set_item_tooltip(i,MODE_TIPS[i])
	var grid: GridContainer
	for row: Array in AIR_ROWS+[["actor","Actors in the dark","A player and machines keep this much of their colour without light. 0 leaves them as dark as the room"],["select","Strength of marking","How strongly the choice above shows"],["steady","Steady air","Smooths light and air over a few frames. 0 follows every frame"]]:
		var key: String = row[0]
		if key in ["area","aim","actor"]:
			if key == "aim":
				_atmosphere.text = "Atmosphere"
				_atmosphere.tooltip_text = "Haze, dust and fading with distance. Off leaves every light, shadow and bounce exactly as it is"
				_atmosphere.toggled.connect(func(on: bool) -> void: change("atmosphere",on))
				_air_page.add_child(_atmosphere)
			else:
				var head := Label.new()
				head.text = "Light" if key == "area" else "Reading the picture"
				_air_page.add_child(head)
			grid = GridContainer.new()
			grid.columns = 2
			grid.add_theme_constant_override("h_separation",18)
			_air_page.add_child(grid)
		var cells := HBoxContainer.new()
		var box_: CheckBox = null
		var label := Label.new()
		label.text = row[1]
		label.custom_minimum_size.x = 120
		if key in SWITCHED:
			box_ = CheckBox.new()
			box_.text = row[1]
			box_.custom_minimum_size.x = 120
			box_.tooltip_text = "Off, or back to where it was"
			box_.toggled.connect(_switch.bind(key))
			cells.add_child(box_)
			label.free()
		else: cells.add_child(label)
		var slider := HSlider.new()
		slider.max_value = CyberAirPresets.RANGES[key][1] if CyberAirPresets.RANGES.has(key) else MOST[key]
		slider.step = 0.05
		slider.custom_minimum_size = Vector2(190,20)
		slider.tooltip_text = row[2]
		slider.value_changed.connect(func(v: float) -> void:
			if CyberAirPresets.RANGES.has(key): _own()
			change(key,v))
		cells.add_child(slider)
		var figure := Label.new()
		figure.custom_minimum_size.x = 36
		cells.add_child(figure)
		_air_rows[key] = [slider,figure,box_]
		grid.add_child(cells)
	_air_note.add_theme_font_size_override("font_size",12)
	_air_page.add_child(_air_note)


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
	_own()
	if on: values[key] = float(_before.get(key,CyberAirPresets.RANGES[key][2]))
	else:
		if float(values[key]) > 0.0: _before[key] = values[key]
		values[key] = 0.0
	apply()


## The player's present air becomes the map's. Any zones the map has stay as they are.
func keep_with_map() -> bool:
	if _following(): return true             # it is the map's already
	var air := _map_air().duplicate(true)
	if air.is_empty(): air = CyberAirPresets.fresh()
	var relief: Variant = wb.host.material_relief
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
	_atmosphere.set_pressed_no_signal(values.atmosphere)
	_air_note.text = MODE_TIPS[int(values.mode)]
	_read_back()


func _read_back() -> void:
	_tint.color = Color(shown("tint_r"),shown("tint_g"),shown("tint_b"))
	for key: String in _air_rows:
		var now := shown(key)
		_air_rows[key][0].set_value_no_signal(now)
		_air_rows[key][0].editable = values.atmosphere or key not in CyberAirPresets.ATMOSPHERE
		_air_rows[key][1].text = "%.2f" % now
		if _air_rows[key][2] != null: _air_rows[key][2].set_pressed_no_signal(now > 0.0)
	_sliders.ambient[0].set_value_no_signal(shown("ambient"))
	_sliders.ambient[1].text = "%.2f" % shown("ambient")


func _process(_delta: float) -> void:
	if not visible or not values.on or wb.host.material_relief == null: return
	if OS.has_feature("web"):
		_state.text = "%d visible light points · %s" % [wb.host.material_relief.preview_points, PREVIEW]
		return
	_state.text = "%s · light and shadow %.2f ms of GPU time a frame, before the drawing itself" % [RenderingServer.get_video_adapter_name(),wb.host.material_relief.pass_ms]
	if _air_page != null and _following(): _read_back()      # a zone may have been crossed since
	if _air_page != null and int(values.mode) > 0 and wb.host.material_relief.depth.source == "none": _air_note.text = "Nothing has published colliders yet. Add an actor or turn Breakable on, and this fills in."

func open() -> bool:
	if OS.has_feature("web"): popup_centered_clamped(Vector2i(760,190))
	else: popup_centered(Vector2i(760,300))
	return true
