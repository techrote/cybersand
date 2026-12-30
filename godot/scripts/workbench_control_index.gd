extends RefCounted

# Read on demand. Keep weak IDs and captions only while the palette is open.
# The original field still owns input, admission, acknowledgement and storage.
# The allowlist is deliberately limited to *opening* an existing editor.
# Commands that change the scene, a control or a document need a second,
# explicit action in Commands or at their real button.
const EDITORS := {
	"tools.actors":["Configuration","PixelTanks fleet chassis amphibious Centipede Scout tracks PixelBoats PixelFlyers actor",
		"Select an instance first. Physics tuning and capacity are staged until applied. Save start preserves admitted setup, not controller history."],
	"tools.ambient":["Ambient controller","NPC behaviour personality modules peers drives",
		"Inspect an actor with procedural locomotion. Apply the profile to the intended actor before saving."],
	"tools.water":["Water Lab","WaveFlow Fast Lip PressureFlow FreeMass Inertial Cellular PF gas Waterwall",
		"Apply solver / tuning while paused. Save start stores the material law. Wave tuning, spill, spray and workers stay in this session."],
	"tools.engine":["Engine Lab","performance pacing tickrate vsync simulation parallel profiler",
		"Live session experiments. Restore baseline to undo. Saved worker preferences apply on a later start."],
	"tools.mechanics":["Structures / Mechanics","ObjectShard Lab supports ties joins seams foreground bonds strength impact body mass M5 share actor space segments timber destruction rubble",
		"Stage structural edits and Apply while paused. Save start keeps applied authoring. Live trials and Advanced scheduling are session only."],
	"tools.boats":["Boating","PixelBoats maritime inlet hydro flotation bow rise damping heave pitch thrust wave voyage",
		"Inspect the active vessel. Use the panel's apply or load controls. Save start stores authored setup, not a live voyage."],
	"tools.boat_physics":["Boating · Physics Lab","PixelBoats hydrodynamics buoyancy flooding cargo",
		"Inspect the current vessel. Experimental controls depend on vessel and session. Close to return."],
	"tools.pixelflyers":["Flight & Wind Lab","PixelFlyers aircraft Wisp atmosphere weather gust aerodynamics payload",
		"Check staged weather against applied conditions. Select a supported aircraft. Close to return to the canvas."],
	"tools.creative":["Creative","paint brush stamps pattern gradient texture transparent paste curve bend gallery secondary material reaction recipe mechanism chain fuse sprinkler",
		"Session brush settings affect subsequent gestures. Cancel the preview before changing tools."],
	"tools.materials":["Materials Lab","material catalogue gameplay reactions chemistry biological experimental",
		"Inspect before replacing a scene. Authored starts capture construction, not ongoing reactions."],
	"tools.strata":["Strata Theatre","layer depth plane backdrop scenery theatre play edit",
		"Ordinary Workbench only. Check the current play layer and return to edit before authoring."],
	"tools.generator":["New from generator","worldgen seed profile origin preview architecture",
		"Staged preview. Confirm replacement explicitly or cancel. Save the installed start separately."],
	"tools.architecture":["Architecture","buildings district hierarchy seed layers",
		"Stage geometry in the editor. Review the preview before applying. Close to return."],
	"tools.art":["Art batches","agent provider prompts tools approval history",
		"Inspect requests and approvals here. Stop before manual undo. Save start records admitted edits."],
	"tools.batch":["Batch Lab","tiles mask agent canvas capture export",
		"Review the batch in its own panel before approval. Close to return."],
	"tools.assembly":["Reciprocal assembly","experiment reciprocal evidence",
		"Open the existing experiment panel. Review its admission and evidence state before running."],
	"course.edit":["Course · From selection","checkpoints route events gates pilot pause release mark trigger",
		"Use PAINT Select for a region, or find Draw course to draw directly. Save start stores up to 16 steps, not progress."]
}

# Only these Studio and Runs destinations are indexed. Their widgets are
# outside Workbench, and many don't exist until first use. Never enumerate
# the host, library contents, user titles, run names or free-form fields.
const DESTINATIONS := {
	"paint":["Studio paint","brush shapes selection transforms ruler","Edit the current plane. Switch to Layers for the palette and plane controls."],
	"scene":["Scene library","actor model fleet search place stamps","Choose a model and place it while paused. Use Cast to inspect installed actors."],
	"kits":["Cast kits","pack group formation stamp actors","Pick up to 16 actors and an anchor. Named kits stay in this profile."],
	"cast":["Cast inspector","pilot takeover hand back observer duplicate mass inertia","Inspect, pilot or tune an installed actor. Save start preserves its admitted settings."],
	"drive":["Drive instruments","load transfer bearing contacts deck tow","Watch physical support and the current pilot’s gear. Inspect another actor to choose a tow partner."],
	"course":["Draw course","on map checkpoints work orders board carry lift tow handoff","Pause, draw a box and add or apply the step. Save start keeps the route. Try course returns to Drive."],
	"layers":["Studio layers","material palette scripted effects background play plane visibility locks","Play is physical. Other planes are visual. Enable STRATA for per-plane visibility and locking."],
	"runs":["Playtest runs","path compare frame pacing performance p95 p99 native Hz FPS","Record to pause or a time limit. Results are session-local unless exported. Closing the panel leaves recording alone."],
	"shelf":["Control shelf","restore standard settings","Show the full Workbench controls."],
	"tools":["Studio tools","show restore workspace","Recover the current tool rail."]
}
const DRIVE_KEYS := [
	["tracks","Brake latch and ride height","PixelTanks parking crawler chassis suspension brace","Tracked kit · A/D drive, S brake, H toggle latch, Q/E ride, Shift brace. Check the live latch state in Drive."],
	["tools","Crane, bucket and winch","grapple outriggers support feet excavator blade scoop lift","On equipped tracks · V winch, B anchor. Crane · G feet, M hook, K lift, N drop. Bucket · I/K tool, M load, N dump."],
	["tow","Tow line and reel","PixelBoats tug attach release vessel thrust pitch","Boat · W/S thrust, A/D pitch. Inspect a partner for Attach, or use T for nearest / release. Z reels in, Y pays out."],
	["flight","Aircraft trim and payload","PixelFlyers flight cargo collect Wisp","Aircraft · W/S thrust, A/D turn, Q/E trim, V release, C collect."]
]
const LINKS := [
	["scene","search","Find actor model","fleet filters Wisp Scout"],
	["cast","cast","Installed actors","roster pilot inspect"],
	["cast","_mass","Cast mass multiplier","physics tuning"],
	["cast","_inertia","Cast inertia multiplier","physics tuning"],
	["kits","members","Kit members","group selection"],
	["kits","anchor","Kit anchor","pivot origin"],
	["kits","stored","Saved kits","profile load stamp"],
	["drive","links","Support pairs","bearing contacts cargo platform"],
	["drive","take","Transfer pilot","deck handoff"],
	["drive","share","Share Structures","ObjectShard mechanics"],
	["drive","_retry","Restart course","retry shift"],
	["course","events","Course order","sequence steps gates"],
	["course","label_field","Course label","name step"],
	["course","action","Course action","board carry lift tow together pause release mark"],
	["course","actor","Course pilot","subject actor"],
	["course","snap","Checkpoint grid","snap step nudge"],
	["layers","search","Find material","palette swatch ID"],
	["layers","secondary","Secondary swatch","brush material B"],
	["layers","target","Active plane","lock visibility strata"],
	["runs","_span","Run duration","record timer"],
	["runs","trail","Pilot paths","trails compare"],
	["runs","compare","Pin reference","pin A compare run"],
	["runs","_latest","Export run","JSON results"]
]

# For lazily mounted, contextual sections provide real destinations even before
# the first visit. Mounted field names outrank these hints in a narrow search.
const SECTIONS := [
	["tools.actors","Actors","Model, duplicate at X/Y and Track Runs","tracked vehicle terrain slope stairs crawler course load travel kit"],
	["tools.actors","Controllers","Control source and cadence","policy ambient manual pilot command enabled"],
	["tools.actors","Equipment","Equipment","usable devices emitters"],
	["tools.actors","Physics","Actor tuning · Travel kit and support friction","PixelTanks virtual tracks outriggers mass inertia grab spring damping"],
	["tools.actors","Capacity","Actor, body and proxy limits","logical budget"],
	["tools.actors","Diagnostics","Actor diagnostics","observation"],
	["tools.pixelflyers","Flight & atmosphere","Weather and wind","gust direction density"],
	["tools.pixelflyers","Material laboratory","Aircraft material laboratory","structure damage payload"],
	["tools.pixelflyers","Telemetry","Flight telemetry","airspeed forces"],
	["tools.boat_physics","Tow and salvage","Tow and salvage","winch attachment line tension"],
	["tools.boat_physics","Flooding","Flooding and ballast","bilge trim depth"],
	["tools.boat_physics","Anchor and drogue","Anchor and drogue","tether"],
	["tools.ambient","Personality","NPC personality","drives"],
	["tools.ambient","Places and peers","Places and peers","actor relations"],
	["tools.ambient","Library and group","Behaviour library","group profile"]
]
const SCOPE_HELP := "Pause → Apply area. Whole canvas restores all cells. Borders are in cells. Limited areas exclude Structures and persistence. New canvases start Whole."
const ACTOR_HELP := "Staged for the inspected instance. Apply settings restarts it. Defaults restores tuning. Save start stores admitted settings."
var rows: Dictionary = {}
var _fields: Dictionary = {}
var _bench_id := 0


func clear() -> void:
	rows.clear()
	_fields.clear()
	_bench_id = 0


func _roots(wb: Control) -> Dictionary:
	var mechanics: Variant = wb.host.get("workbench_mechanics")
	return {
		"tools.actors":wb._actor_panel, "tools.ambient":wb._ambient_profile_editor, "tools.water":wb.water_lab.window,
		"tools.engine":wb.engine_lab, "tools.mechanics":mechanics._panel if is_instance_valid(mechanics) else null,
		"tools.boats":wb.pixelboats.window, "tools.boat_physics":wb.pixelboats.laboratory.window,
		"tools.pixelflyers":wb.pixel_flight.panel, "tools.creative":wb.paint_editor._creative_popup,
		"tools.materials":wb._materials_lab_window, "tools.strata":wb.strata._window if is_instance_valid(wb.strata) else null,
		"tools.generator":wb._generated_dialog, "tools.architecture":wb.architecture_lab,
		"tools.art":wb.art_batches, "tools.batch":wb.batch_lab, "tools.assembly":wb.reciprocal_panel,
		"course.edit":wb.route.editor
	}


func collect(wb: Control, entries: Dictionary) -> void:
	clear()
	_bench_id = wb.get_instance_id()
	var roots := _roots(wb)
	_specs(wb)
	for id: String in EDITORS:
		if not entries.has(id): continue
		var spec: Array = EDITORS[id]
		_add(id,spec[0],"Open panel",spec[1],spec[2],id)
		for section: Array in SECTIONS:
			if section[0] == id:
				_add(id+"."+section[1],section[2],spec[0]+" › "+section[1],section[3],spec[2],id)
				rows[id+"."+section[1]].section = section[1]
		if id != "tools.ambient" and is_instance_valid(roots[id]):
			_walk(roots[id],id,spec[0],spec[2])
	_destinations(entries)
	# Limit traversal to Workbench controls. Never scan the World, modal
	# confirmations, file pickers or tool-owned child windows.
	_walk(wb,"","Workbench","")
	for id: String in entries:
		if id in EDITORS or id == "workspace.find" or rows.has(id): continue
		var entry: Dictionary = entries[id]
		var key := "command."+id
		_add(key,entry.label,"Commands",id+" "+str(entry.shortcut),entry.description,"")
		rows[key].command = id
	_fields.clear()


func _destinations(entries: Dictionary) -> void:
	for mode: String in DESTINATIONS:
		var id := "nav."+mode
		if not entries.has(id): continue
		var spec: Array = DESTINATIONS[mode]
		var path := "Studio" if mode not in ["runs","shelf"] else "Workbench"
		_add(id,spec[0],path,spec[1],spec[2],id)
		rows[id].mode = mode
		if mode == "drive":
			for item: Array in DRIVE_KEYS:
				var hint := id+".keys."+str(item[0])
				_add(hint,item[1],path+" › Drive",item[2],item[3],id)
				rows[hint].mode = mode
		for link: Array in LINKS:
			if link[0] != mode: continue
			var key := id+"."+str(link[1])
			_add(key,link[2],path+" › "+str(spec[0]),link[3],spec[2],id)
			rows[key].mode = mode
			rows[key].endpoint = link[1]


# Resolve only allowlisted endpoints, including immediately after a cold mount.
func _endpoint(wb: Control, row: Dictionary) -> Control:
	if not row.has("endpoint"): return null
	var root: Variant
	var composer: RefCounted = wb.scene_composer
	match row.mode:
		"runs": root = wb.run_desk
		"layers": root = wb.workspace_layout.studio
		"cast": root = composer
		"scene": root = composer.library if composer else null
		"kits": root = composer.kits if composer else null
		"drive": root = composer.live if composer else null
		"course": root = composer.designer if composer else null
	if not is_instance_valid(root): return null
	var field := root.get(row.endpoint) as Control
	return field if is_instance_valid(field) and field.is_inside_tree() else null


func _spec(control: Control, label: String, help: String, aliases: String = "", binding: String = "", actual: Label = null) -> void:
	_fields[control.get_instance_id()] = {"label":label,"help":help,"aliases":aliases,"binding":binding,
		"readout":actual.get_instance_id() if is_instance_valid(actual) else 0}


func _specs(wb: Control) -> void:
	var scope: RefCounted = wb.simulation_scope
	_spec(scope.picker,"Simulation area",SCOPE_HELP,"scope camera visible buffered tiles basin","scope")
	_spec(scope.horizontal,"Simulation border X ±",SCOPE_HELP,"scope horizontal margin","scope")
	_spec(scope.vertical,"Simulation border Y ±",SCOPE_HELP,"scope vertical margin","scope")
	_spec(wb._camera,"Camera mode","Free, follow or overview. Focus centres on the inspected actor.","view navigation zoom")
	_spec(wb._name,"Authored start name","Choose a name before Save or Load. Existing saves have independent names.")
	_spec(wb._material,"Material","Current brush material. Select a different material to change it.","paint catalogue")
	_spec(wb._brush,"Radius","Live brush radius in cells. Use [ and ] to adjust.","paint size")
	_spec(wb._material_options,"Material options","Experimental. Checkmarks report acknowledged native state. Reopen the menu to review. Some options block physical saves.","wet sand damp cohesion drying quench mud slurry evaluation profiles")
	_spec(wb.workspace_layout.workspace_menu,"Workspace","Session preferences. Explicitly save preferences to keep supported choices.","text size scale presets layout studio keyboard launcher")
	for i: int in wb._position.size():
		_spec(wb._position[i],"Position "+["X","Y"][i],"Staged coordinates in cells. Use body position to read the selected actor.")
	for i: int in wb._extent.size():
		_spec(wb._extent[i],"New "+["width","height"][i],"Staged canvas size in cells. Check area limits before New blank.")
	for key: String in wb._fields:
		_spec(wb._fields[key],key.replace("_multiplier"," ×").capitalize(),ACTOR_HELP,key,key)
	if is_instance_valid(wb._actor_panel):
		var panel: Window = wb._actor_panel
		for key: String in panel.tuning:
			_spec(panel.tuning[key],key.replace("_multiplier"," ×").capitalize(),ACTOR_HELP,key,key)
		_spec(panel.model,"Actor model","Place or replace explicitly. Filter the catalogue by Family.")
		_spec(panel._courses,"Track Runs","Select a tracked model before proposing a course. Loading replaces the start.","PixelTanks terrain")
		_spec(panel.support_friction,"Support friction","Requires virtual tracks and outriggers. Apply actor tuning restarts the actor.","PixelTanks outrigger feet","support_friction")
		_spec(panel.track_trial,"Travel kit · experimental","Virtual tracks only. Clear and apply tuning for stock behaviour.","PixelTanks tracks","track_trial")
	var spray: RefCounted = wb.water_spray
	_spec(spray._worker_threads,"Pool workers","Staged native workers. Apply solver / tuning. Session only.","threads")
	for pair: Array in [[spray._wave_fields,spray._wave_applied_fields],[spray._spill_fields,spray._spill_applied],[spray._spill_toggles,spray._spill_applied]]:
		for key: String in pair[0]:
			var actual: Label = pair[1].get(key)
			_spec(pair[0][key],"","Staged until applied. Session only.",key.replace("_"," "),"",actual)


func _add(key: String, label: String, path: String, aliases: String, help: String, opener: String) -> void:
	rows[key] = {"caption":label+"   ·   "+path,"label":label.to_lower(),"opener":opener,"path":path,
		"search":(label+" "+path+" "+aliases).to_lower(),"help":help}


func _walk(node: Node, opener: String, path: String, help: String) -> void:
	if node.is_queued_for_deletion(): return
	if node is TabContainer:
		for i: int in node.get_tab_count():
			_walk(node.get_tab_control(i),opener,path+" › "+node.get_tab_title(i),help)
		return
	for child: Node in node.get_children():
		if not child is Control or child.is_queued_for_deletion(): continue
		if child is SpinBox or child is Slider or child is BaseButton or child is LineEdit or child is TextEdit:
			_field(child,opener,path,help)
		elif child is Container or child is Panel or child.get_class() == "Control":
			var nested := path+" › Details" if child == node.get("_details") else path
			_walk(child,opener,nested,help)


func _field(field: Control, opener: String, path: String, help: String) -> void:
	var id := field.get_instance_id()
	var key := "field."+str(id)
	if rows.has(key): return
	var spec: Dictionary = _fields.get(id,{})
	var label: String = spec.get("label","")
	var aliases: String = spec.get("aliases","")
	if field is Button and not field is OptionButton and label.is_empty():
		label = field.text.strip_edges()
	if label.is_empty() and field.get_index() > 0:
		var before := field.get_parent().get_child(field.get_index()-1)
		if before is Label and before.text.length() < 82: label = before.text.strip_edges()
	if field is OptionButton:
		# Include the engine-owned catalogue without exposing free-form paths,
		# saved names or text entered into provider and experiment fields.
		if opener in ["","tools.water","tools.actors","tools.boats","tools.pixelflyers"]:
			for i: int in field.item_count: aliases += " "+field.get_item_text(i)
		if label.is_empty(): label = field.text
	if field is LineEdit or field is TextEdit:
		if not field.editable: return
		if field is LineEdit and field.secret: return
		if label.is_empty(): label = field.placeholder_text
	if label.is_empty() and not str(field.name).begins_with("@"): label = str(field.name).capitalize()
	if label.is_empty(): label = field.get_class()
	if not spec.get("help","").is_empty(): help = spec.help
	_add(key,label.left(90),path,aliases,help,opener)
	rows[key].field = id
	rows[key].applied = ""
	if spec.has("binding"):
		rows[key].binding = spec.binding
		rows[key].readout = spec.readout
		if spec.binding not in ["","scope"]:
			var wb := instance_from_id(_bench_id) as Control
			rows[key].inspect_id = wb.selected_id()


func matching(terms: PackedStringArray) -> Array[String]:
	var result: Array[String] = []
	var related: Array[String] = []
	for key: String in rows:
		var row: Dictionary = rows[key]
		var match_all := true
		var label_only := not terms.is_empty()
		for term: String in terms:
			if not row.search.contains(term):
				match_all = false
				break
			if not row.label.contains(term): label_only = false
		if not match_all: continue
		if label_only and row.has("field"): result.append(key)
		else: related.append(key)
	result.append_array(related)
	return result


static func _area(wb: Control) -> String:
	var scope: RefCounted = wb.simulation_scope
	var row: Dictionary = wb.host.simulation_worker.workbench_scope_status()
	var requested: String = scope.TITLES[scope.MODES.find(scope.mode)]
	if scope.mode in ["buffered","tiles"]: requested += " · ±%d / ±%d cells" % [scope.margin.x,scope.margin.y]
	if scope.basin: requested += " + Signal Reach"
	var prefix := "Requested · "+requested+"\nActive · "
	# Never advance the tile-follow cache while inspecting a setting.
	if not scope.acknowledged(wb.host,row,false): return prefix+"pending acknowledgement"
	if not str(row.get("fallback","")).is_empty(): return prefix+"Whole canvas · "+str(row.fallback)
	if row.get("independent",false): return prefix+"Camera + basin · %d cells" % row.active_cells
	var rect: Rect2i = row.get("region",Rect2i())
	if not rect.has_area(): return prefix+"Whole canvas"
	return prefix+"%d × %d cells at %d, %d" % [rect.size.x,rect.size.y,rect.position.x,rect.position.y] \
		+ (" · expanded for actors" if row.get("expanded",false) else "")


static func _who(id: int) -> String:
	return "#%d" % id if id > 0 else "none"


func _context(wb: Control, row: Dictionary, notes: PackedStringArray) -> void:
	var id: int = wb.selected_id()
	var binding := str(row.get("binding",""))
	if binding == "scope":
		notes.append(_area(wb))
		return
	if row.get("readout",0):
		var actual := instance_from_id(row.readout) as Label
		if is_instance_valid(actual) and not actual.text.is_empty(): notes.append(actual.text)
	if row.get("mode","") == "cast":
		if row.get("endpoint","") == "_mass": binding = "mass_multiplier"
		if row.get("endpoint","") == "_inertia": binding = "inertia_multiplier"
	if not binding.is_empty() or row.opener in ["nav.scene","nav.cast","nav.kits","nav.drive","nav.course",
			"tools.actors","tools.ambient","tools.boats","tools.boat_physics","tools.pixelflyers"]:
		var actors := "Pilot %s · Inspect %s" % [_who(wb.pilot_id()),_who(id)]
		if row.opener in ["tools.boats","tools.boat_physics","nav.drive"]:
			actors += " · Boat lab "+_who(wb.navigator.boat_target())
		notes.append(actors)
	if not binding.is_empty():
		var options: Dictionary = wb.actor(wb.applied,id).get("options",{})
		if options.has(binding): notes.append("Applied · "+str(options[binding]))
		elif binding == "track_trial": notes.append("Applied · no travel kit")
		elif binding == "support_friction": notes.append("No explicit support friction override.")
		else: notes.append("Select a supported actor to tune.")
	if row.opener == "nav.runs":
		var recorder: RefCounted = wb.run_desk.recorder
		notes.append("Recording" if recorder.recording else "Armed · waiting for Play" if recorder.active else "Recorder idle")
	if row.opener == "nav.course": notes.append("Authored start · %d / 16 steps" % wb.applied.get("route_events",[]).size())
	if row.opener in ["nav.paint","nav.layers","tools.strata"]:
		var plane: String = wb.strata.active_layer() if is_instance_valid(wb.strata) and wb.strata.enabled() else "play"
		notes.append("Target · "+plane.capitalize()+(" · native physics" if plane == "play" else " · decorative"))
	if row.opener == "tools.pixelflyers" and not wb.pixel_flight.pending.is_empty():
		notes.append("Pending · "+str(wb.pixel_flight.pending.get("operation","aircraft change")))


func describe(row: Dictionary) -> String:
	var notes: PackedStringArray = [row.caption]
	var wb := instance_from_id(_bench_id) as Control if _bench_id else null
	var control := instance_from_id(row.field) as Control if row.has("field") else null
	if row.has("field") and not is_instance_valid(control): return "This field was replaced. Reopen Find controls."
	if is_instance_valid(wb) and row.has("endpoint"): control = _endpoint(wb,row)
	if is_instance_valid(control):
		var staged: bool = not str(row.get("binding","")).is_empty() or row.get("readout",0) != 0 \
			or row.get("endpoint","") in ["_mass","_inertia","action","actor","snap","anchor"]
		if control is Range:
			var spin := control as SpinBox
			var unit := " "+spin.suffix if spin and not spin.suffix.is_empty() else ""
			var low := "open" if control.allow_lesser else str(control.min_value)
			var high := "open" if control.allow_greater else str(control.max_value)
			notes.append(("Staged" if staged else "Field")+" · %s%s    range %s–%s    step %s" % [control.value,unit,low,high,control.step])
		elif control is OptionButton:
			if row.get("endpoint","") == "stored":
				notes.append("%d choices · names shown in Kits" % control.item_count)
			else:
				notes.append(("Staged" if staged else "Selected")+" · %s    %d choices" % [control.text,control.item_count])
		elif control is BaseButton and control.toggle_mode:
			notes.append(("Staged" if staged else "Checked")+" · "+("on" if control.button_pressed else "off"))
		if (control is BaseButton and control.disabled) or (control is SpinBox and not control.editable):
			notes.append("Disabled in this context.")
		if control is SpinBox or control is Slider or control is CheckButton or control is CheckBox:
			if not control.tooltip_text.is_empty(): notes.append(control.tooltip_text.left(300))
	if is_instance_valid(wb): _context(wb,row,notes)
	if not row.help.is_empty(): notes.append(row.help)
	notes.append("Enter to inspect in Commands · Esc to close" if row.has("command") else "Enter to reveal · Esc to close")
	return "\n".join(notes)


func _show_tabs(control: Control) -> void:
	var child: Node = control
	while child != null and not child is Window:
		var parent := child.get_parent()
		if parent is TabContainer:
			for i: int in parent.get_tab_count():
				if child == parent.get_tab_control(i) and not parent.is_tab_disabled(i) and not parent.is_tab_hidden(i):
					parent.current_tab = i
		child = parent


func _reveal_shelf(wb: Control, control: Control) -> void:
	var layout: Node = wb.workspace_layout
	if layout.canvas_only: layout.toggle_canvas()
	if layout.quick_actions.is_ancestor_of(control) and wb.navigator.compact: wb.navigator.set_compact(false)
	if control in layout._camera_controls and not layout.group_visible("camera"): layout.toggle_group("camera")
	if control in layout._lab_controls and not layout.group_visible("labs"): layout.toggle_group("labs")
	if layout._paint_row.is_ancestor_of(control) and is_instance_valid(layout.studio) and layout.studio.scene_mode:
		wb.navigator.goto("paint")
	if layout.shelf.is_ancestor_of(control): layout.set_collapsed(false)


func reveal(owner: Node, row: Dictionary, expected: Dictionary) -> void:
	var wb: Control = owner.wb
	var root: Node = wb
	if expected != owner._identity():
		wb.refuse("The World changed. Reopen Find controls.")
		return
	if row.has("inspect_id") and row.inspect_id != wb.selected_id():
		wb.refuse("Inspected actor changed. Reopen Find controls.")
		return
	var target := instance_from_id(row.field) as Control if row.has("field") else null
	if row.has("field") and (not is_instance_valid(target) or not target.is_inside_tree()):
		wb.refuse("This control was replaced. Reopen Find controls.")
		return
	if row.has("mode"):
		if not DESTINATIONS.has(row.mode) or row.opener != "nav."+str(row.mode): return
		if not owner.invoke(row.opener,expected) or not row.has("endpoint"): return
		target = _endpoint(wb,row)
		root = wb.run_desk if row.mode == "runs" else wb.workspace_layout.studio
		if not is_instance_valid(target) or not is_instance_valid(root):
			wb.refuse("Control unavailable in this workspace.")
			return
	elif not row.opener.is_empty():
		if not EDITORS.has(row.opener): return
		root = _roots(wb).get(row.opener)
		if row.opener == "tools.ambient" and is_instance_valid(root) and root.visible and root._instance_id != wb.selected_id():
			wb.refuse("Ambient is editing another actor. Finish or close that profile first.")
			return
		if not is_instance_valid(root) or not root.visible:
			if not owner.invoke(row.opener,expected): return
			root = _roots(wb).get(row.opener)
		if not is_instance_valid(root) or not root.visible: return
		if root is Window: root.grab_focus()
		if row.has("section"):
			for tabs: TabContainer in root.find_children("*","TabContainer",true,false):
				for i: int in tabs.get_tab_count():
					if tabs.get_tab_title(i) == row.section and not tabs.is_tab_disabled(i) and not tabs.is_tab_hidden(i):
						tabs.current_tab = i
						return
			wb.refuse("This section is unavailable in the current panel.")
			return
	elif is_instance_valid(target):
		_reveal_shelf(wb,target)
	if not row.has("field") and not row.has("endpoint"): return
	if not is_instance_valid(target) or not root.is_ancestor_of(target) or target.is_queued_for_deletion():
		wb.refuse("This panel was refreshed. Search again for the current controls.")
		return
	_show_tabs(target)
	if wb._details.is_ancestor_of(target): wb._details.show()
	# Newly restored tabs need one layout pass before scrolling to a field.
	await wb.get_tree().process_frame
	if not is_instance_valid(owner) or not is_instance_valid(wb) or not wb.is_inside_tree(): return
	if expected != owner._identity() or owner.palette.visible or not is_instance_valid(target): return
	if not target.is_visible_in_tree():
		wb.refuse("Control unavailable for the current selection. Check the highlighted panel's context.")
		return
	var parent: Node = target.get_parent()
	while parent != null and not parent is Window:
		if parent is ScrollContainer: parent.ensure_control_visible(target)
		parent = parent.get_parent()
	if target is SpinBox and target.editable: target.get_line_edit().grab_focus()
	elif target.focus_mode != Control.FOCUS_NONE: target.grab_focus()
