extends RefCounted

# Read on demand. Keep weak IDs and captions only while the palette is open.
# The original field still owns input, admission, acknowledgement and storage.
# The allowlist is deliberately limited to *opening* an existing editor.
# Commands that change the scene, a control or a document need a second,
# explicit action in Commands or at their real button.
const EDITORS := {
	"tools.actors":["Configuration","PixelTanks fleet chassis amphibious Centipede Scout tracks PixelBoats PixelFlyers actor",
		"Select an instance first. Physics tuning and capacity are staged until applied. Save start preserves admitted setup, not controller history."],
	"tools.water":["Water Lab","WaveFlow Fast Lip PressureFlow FreeMass Inertial Cellular PF gas Waterwall",
		"Apply solver / tuning while paused. Save start stores the material law. Wave tuning, spill, spray and workers stay in this session."],
	"tools.engine":["Engine Lab","performance pacing tickrate vsync simulation parallel profiler",
		"Live session experiments. Restore baseline to undo. Saved worker preferences apply on a later start."],
	"tools.mechanics":["Structures / Mechanics","ObjectShard M5 share actor space segments timber destruction rubble",
		"Experimental. Shared play needs a paused Whole canvas. Inspect active ownership before replacement. Close returns to authoring."],
	"tools.boats":["Boating","PixelBoats maritime inlet hydro flotation bow rise damping heave pitch thrust wave voyage",
		"Inspect the active vessel. Use the panel's apply or load controls. Save start stores authored setup, not a live voyage."],
	"tools.boat_physics":["Boating · Physics Lab","PixelBoats hydrodynamics buoyancy flooding cargo",
		"Inspect the current vessel. Experimental controls depend on vessel and session. Close to return."],
	"tools.pixelflyers":["Flight & Wind Lab","PixelFlyers aircraft Wisp atmosphere weather gust aerodynamics payload",
		"Check staged weather against applied conditions. Select a supported aircraft. Close to return to the canvas."],
	"tools.creative":["Creative","paint brush stamps pattern gradient texture transparent paste curve bend gallery secondary material",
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
	"course.edit":["Course","checkpoints route events gates pilot pause release mark trigger",
		"Use PAINT Select for a region. Apply 1–16 ordered rows or clear the course. Save start stores rows, not progress."]
}

# For lazily mounted, contextual sections provide real destinations even before
# the first visit. Mounted field names outrank these hints in a narrow search.
const SECTIONS := [
	["tools.actors","Actors","Model, duplicate at X/Y and Track Runs","tracked vehicle terrain slope stairs crawler course load travel kit"],
	["tools.actors","Controllers","Control source and cadence","policy ambient manual pilot command enabled"],
	["tools.actors","Equipment","Equipment","usable devices emitters"],
	["tools.actors","Physics","Actor tuning · Travel kit and support friction","PixelTanks virtual tracks outriggers mass inertia grab spring damping"],
	["tools.actors","Capacity","Actor, body and proxy limits","logical budget"],
	["tools.actors","Diagnostics","Actor diagnostics","observation"],
	["tools.pixelflyers","Flight & atmosphere","Weather and wind","gust direction density"]
]
const SCOPE_HELP := "Pause → Apply area. Whole canvas restores all cells. Borders are in cells. Limited areas exclude Structures and persistence. New canvases start Whole."
const ACTOR_HELP := "Staged for the inspected instance. Apply settings restarts it. Defaults restores tuning. Save start stores admitted settings."
var rows: Dictionary = {}
var _fields: Dictionary = {}


func clear() -> void:
	rows.clear()
	_fields.clear()


func _roots(wb: Control) -> Dictionary:
	var mechanics: Variant = wb.host.get("workbench_mechanics")
	return {
		"tools.actors":wb._actor_panel, "tools.water":wb.water_lab.window,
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
		if is_instance_valid(roots[id]):
			_walk(roots[id],id,spec[0],spec[2])
	# Limit traversal to Workbench controls. Never scan the World, modal
	# confirmations, file pickers or tool-owned child windows.
	_walk(wb,"","Workbench","")
	for id: String in entries:
		if id in EDITORS or id == "workspace.find": continue
		var entry: Dictionary = entries[id]
		var key := "command."+id
		_add(key,entry.label,"Commands",id+" "+str(entry.shortcut),entry.description,"")
		rows[key].command = id
	_fields.clear()


func _spec(control: Control, label: String, help: String, aliases: String = "", applied: String = "") -> void:
	_fields[control.get_instance_id()] = {"label":label,"help":help,"aliases":aliases,"applied":applied}


func _specs(wb: Control) -> void:
	var scope: RefCounted = wb.simulation_scope
	var area := "Active · %s" % scope.TITLES[scope.MODES.find(scope.mode)]
	if scope.mode in ["buffered","tiles"]: area += " · %s cells" % scope.margin
	_spec(scope.picker,"Simulation area",SCOPE_HELP,"scope camera visible buffered tiles",area)
	_spec(scope.horizontal,"Simulation border X ±",SCOPE_HELP,"scope horizontal margin",area)
	_spec(scope.vertical,"Simulation border Y ±",SCOPE_HELP,"scope vertical margin",area)
	_spec(wb._name,"Authored start name","Choose a name before Save or Load. Existing saves have independent names.")
	_spec(wb._material,"Material","Current brush material. Select a different material to change it.","paint catalogue")
	_spec(wb._brush,"Radius","Live brush radius in cells. Use [ and ] to adjust.","paint size")
	_spec(wb._material_options,"Material options","Experimental. Checkmarks report acknowledged native state. Reopen the menu to review. Some options block physical saves.","wet sand damp cohesion drying quench mud slurry evaluation profiles")
	_spec(wb.workspace_layout.workspace_menu,"Workspace","Session preferences. Explicitly save preferences to keep supported choices.","text size scale presets layout studio keyboard launcher")
	for i: int in wb._position.size():
		_spec(wb._position[i],"Position "+["X","Y"][i],"Staged coordinates in cells. Use body position to read the selected actor.")
	for i: int in wb._extent.size():
		_spec(wb._extent[i],"New "+["width","height"][i],"Staged canvas size in cells. Check area limits before New blank.")
	var options: Dictionary = wb.actor(wb.applied,wb.selected_id()).get("options",{})
	for key: String in wb._fields:
		_spec(wb._fields[key],key.replace("_multiplier"," ×").capitalize(),ACTOR_HELP,key,
			"Applied · "+str(options[key]) if options.has(key) else "Select a supported actor to tune.")
	if is_instance_valid(wb._actor_panel):
		var panel: Window = wb._actor_panel
		_spec(panel.model,"Actor model","Place or replace explicitly. Filter the catalogue by Family.")
		_spec(panel._courses,"Track Runs","Select a tracked model before proposing a course. Loading replaces the start.","PixelTanks terrain")
		_spec(panel.support_friction,"Support friction","Requires virtual tracks and outriggers. Apply actor tuning restarts the actor.","PixelTanks outrigger feet",
			"Applied · "+str(options.support_friction) if options.has("support_friction") else "No explicit override.")
		_spec(panel.track_trial,"Travel kit · experimental","Virtual tracks only. Clear and apply tuning for stock behaviour.","PixelTanks tracks",
			"Applied · "+("on" if options.get("track_trial",false) else "off"))
	var spray: RefCounted = wb.water_spray
	_spec(spray._worker_threads,"Pool workers","Staged native workers. Apply solver / tuning. Session only.","threads")
	for pair: Array in [[spray._wave_fields,spray._wave_applied_fields],[spray._spill_fields,spray._spill_applied],[spray._spill_toggles,spray._spill_applied]]:
		for key: String in pair[0]:
			var actual: Label = pair[1].get(key)
			_spec(pair[0][key],"","Staged until applied. Session only.",key.replace("_"," "),
				actual.text if is_instance_valid(actual) else "")


func _add(key: String, label: String, path: String, aliases: String, help: String, opener: String) -> void:
	rows[key] = {"caption":label+"   ·   "+path,"label":label.to_lower(),"opener":opener,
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
	rows[key].applied = spec.get("applied","")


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


func describe(row: Dictionary) -> String:
	var notes: PackedStringArray = [row.caption]
	if row.has("field"):
		var control := instance_from_id(row.field) as Control
		if not is_instance_valid(control): return "This field was replaced. Reopen Find controls."
		if control is Range:
			var spin := control as SpinBox
			var unit := " "+spin.suffix if spin and not spin.suffix.is_empty() else ""
			var low := "open" if control.allow_lesser else str(control.min_value)
			var high := "open" if control.allow_greater else str(control.max_value)
			notes.append("Field · %s%s    range %s–%s    step %s" % [control.value,unit,low,high,control.step])
		elif control is OptionButton:
			notes.append("Selected · %s    %d choices" % [control.text,control.item_count])
		elif control is BaseButton and control.toggle_mode:
			notes.append("Checked · "+("on" if control.button_pressed else "off"))
		if not row.applied.is_empty(): notes.append(row.applied)
		if (control is BaseButton and control.disabled) or (control is SpinBox and not control.editable):
			notes.append("Disabled in this context.")
		if control is SpinBox or control is Slider or control is CheckButton or control is CheckBox:
			if not control.tooltip_text.is_empty(): notes.append(control.tooltip_text.left(300))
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


func reveal(owner: Node, row: Dictionary, expected: Dictionary) -> void:
	var wb: Control = owner.wb
	var root: Node = wb
	var target := instance_from_id(row.field) as Control if row.has("field") else null
	if row.has("field") and (not is_instance_valid(target) or not target.is_inside_tree()):
		wb.refuse("This control was replaced. Reopen Find controls.")
		return
	if not row.opener.is_empty():
		if not EDITORS.has(row.opener): return
		root = _roots(wb).get(row.opener)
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
	else:
		wb.workspace_layout.set_collapsed(false)
	if not row.has("field"): return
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
