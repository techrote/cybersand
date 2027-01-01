extends Node

# The yard only submits plain level starts. No route ticks, control leases
# or auxiliary simulation state survive here.
const Breach = preload("res://scripts/workbench_breach.gd")
const Lock = preload("res://scripts/workbench_lockflight.gd")

const Maps := {
	"copperlight":["Copperlight · West","D to board, H to latch. W carries Scout east. Then take Atlas #5 at the freight dock. Try Patterns on the skyline."],
	"skyletter":["Copperlight · Airmail","Settle Wisp on the platform, then W to make the delivery. Try hiding the scenery in Paint."],

	"dispatch":["Dispatch · Night shift","Wait for the west ferry to settle. D to board, release D and latch H just before centre. When you take the helm, W to deliver Scout. Then take #5 for a crane lift."],
	"airmail":["Dispatch · Air mail","Land Wisp on the east deck. Wait for the helm transfer, then motor east with W. Bring both actors inside the marker."],
	"lifeline":["Dispatch · Lifeline","Take the tug and tow skiff #2. W to move both into the rescue zone. Z takes up slack."],

	"recovery":["Tideworks · Salvage","Pilot the tug. Inspect the stranded skiff #2 and use Tow. Start gently with W. Use Z to reel in and Y to ease off, then Release."],

	"tideworks":["Tideworks · Long harbour","D to board the west platform. Latch H near deck centre. Take the helm and motor with W. Try Wisp on the east platform and Atlas on the freight quay."],

	"buckets":["Bucket exchange","Pilot #7. Play, H for brake, G for feet. Curl with I+L+O, collect with M and lift with K+J+Y. Switch to #1 and try N."],
	"twins":["Twin Scouts","Play, drive #2 with D, switch to #4, then release and press D again. Try #1 Runner, #3 Wisp and Observer."],
	"quay":["Transfer Quay","Share actor space in Structures and enable it. Catch the falling load on Scout. Switch pilots for the boat or Wisp."],
	"deck":["Flight deck","Pilot #1. Hold W for half a second. Switch to #2 and tap W to ease down. Back on #1, ferry Wisp or launch again."],
	"relay":["Harbour relay","Let the deck settle. Drive right with D. Tap H just before deck centre and let go of D. After handoff, W ferries Scout to the east pier."],
	"ferry":["Roll on, roll off","Let the platform settle. Drive right with D, latch H near the centre. Pilot the platform with W."],
	"atlas":["Atlas freight","Deploy feet and brake with G and H. Once steady use M to hook the barrel, K to lift and N to release."],
	"lockflight":[Lock.NAME,Lock.HELP],
	"spillway":[Breach.LABEL,Breach.HELP]
}
var wb: Control
var _pending := 0
var _id := ""
var _prompt: ConfirmationDialog
var _source := []


func mount(bench: Control) -> void:
	wb = bench
	wb.add_child(self)
	if OS.has_feature("web") and not CyberWebCapabilities.physics().ok: return
	for id: String in Maps:
		wb.actions.register_action("yard."+id,"Mixed yard · "+Maps[id][0],Maps[id][1],request.bind(id))


func _stamp() -> Array:
	return [wb.host.last_uploaded_world_generation,wb.host._microscenario_request_serial,
		wb.host._physical_epoch,wb.paint_editor.art_context_state().source]


func request(id: String) -> bool:
	if not Maps.has(id) or not wb._editable_authored_world(): return false
	if wb.host.workbench_mechanical_active(): return wb.refuse("End Structures first.")
	if not wb.host.paused: return wb.refuse("Pause before replacing the authored start.")
	if not is_instance_valid(_prompt):
		_prompt = ConfirmationDialog.new()
		_prompt.ok_button_text = "Replace map"
		add_child(_prompt)
		_prompt.confirmed.connect(_confirm)
	_prompt.title = Maps[id][0]
	_prompt.dialog_text = Maps[id][1]+"\n\nReplace the current map and actors? Unsaved edits and motion will be lost."
	_prompt.dialog_autowrap = true
	_source = _stamp()
	_id = id
	_prompt.popup_centered(Vector2i(492,244))
	return true


func _confirm() -> void:
	if _source != _stamp() or not wb.host.paused or not wb._editable_authored_world() or wb.host.workbench_mechanical_active():
		wb.refuse("Map changed. Pause, then choose the course again.")
		return
	create(_id)


func create(id: String) -> bool:
	var policy: PackedInt32Array = wb._liquids.bridge.default_liquid_policy()
	var doc := {}
	match id:
		"dispatch","airmail","lifeline": doc = _dispatch(policy,id)
		"copperlight","skyletter": doc = _dispatch(policy,"dispatch" if id=="copperlight" else "airmail")


		"deck": doc = preload("res://scripts/workbench_air_deck.gd").build(policy)
		"tideworks": doc = preload("res://scripts/workbench_tideworks.gd").build(policy)
		"recovery": doc = preload("res://scripts/workbench_tideworks.gd").recovery(policy)


		"ferry","relay":
			doc = preload("res://scripts/workbench_ferry.gd").build(policy)
			if id == "relay":
				doc.route_events = [
					{"label":"Leave the pier · D","actor":2,"region":[205,244,25,44],"action":"mark","target":0},
					{"label":"Brake near centre · H","actor":2,"region":[268,248,24,40],"action":"pilot","target":1},
					{"label":"Ferry Scout east · W","actor":1,"region":[329,250,74,56],"action":"together","target":2}]
		"atlas": doc = preload("res://scripts/workbench_lift_dock.gd").build(policy)
		"spillway": doc = Breach.build(policy)
		"lockflight": doc = Lock.build(policy)

		"buckets": doc = bucket_exchange(policy)
		"quay","twins":
			doc = preload("res://scripts/workbench_mechanical_scenarios.gd").transfer_quay(policy)
			if id == "twins":
				doc.actors.append(preload("res://scripts/workbench_setup.gd").instance("pixeltank_scout",4,Vector2(598,192)))
				doc.next_id = 5
		_: return wb.refuse("Unknown mixed yard.")
	if doc.is_empty(): return false
	if id in ["copperlight","skyletter"]:
		const Docks = preload("res://scripts/depth/workbench_copperlight.gd")
		var builder := Docks.new()
		var document := builder.make(Docks.SUN if id=="copperlight" else Docks.AFTER)
		if document.is_empty(): return wb.refuse(builder.error)
		if not wb.ensure_strata().load_document({"setup":doc,"document":document}): return false
	elif not wb.apply(doc,false,0,false,false,{},{},false): return false
	_pending = wb._pending_request_serial
	wb._pending_pilot_id = int(doc.selected)

	_id = id
	return true


# Both buckets use ordinary terrain tools. The second rig deliberately
# has three different identifiers (authored ID 7, slot 1 and bucket 2).
static func bucket_exchange(policy: PackedInt32Array) -> Dictionary:
	const Setup = preload("res://scripts/workbench_setup.gd")
	const MODEL := "pixeltank_excavator_virtual"
	var doc := Setup.fresh(policy,Vector2i(512,512))
	doc.edits.append([0,232,512,16,Setup.WALL])
	doc.edits.append([196,220,4,12,Setup.WALL])
	doc.edits.append([312,205,4,27,Setup.WALL])
	doc.edits.append([200,205,112,27,Setup.SAND])
	doc.actors.append(Setup.instance(MODEL,1,Vector2(395,175)))
	doc.actors.append(Setup.instance(MODEL,7,Vector2(160,175)))
	doc.next_id = 8
	doc.selected = 7
	return doc


func installed(serial: int) -> void:
	if serial <= 0 or serial != _pending: return
	_pending = 0
	wb._name.text = "yard-"+_id+"-"+str(int(Time.get_unix_time_from_system()))
	wb.message = Maps[_id][1]
	match _id:
		"copperlight","skyletter":
			const Docks = preload("res://scripts/depth/workbench_copperlight.gd")
			var port := Docks.WEST if _id=="copperlight" else Docks.EAST
			wb.set_camera(0)
			wb._set_view(Vector2(port.position),port.size)

		"tideworks","recovery","dispatch","airmail","lifeline":
			const Tideworks = preload("res://scripts/workbench_tideworks.gd")
			var dock := Tideworks.VIEW
			if _id == "airmail": dock = Tideworks.EAST
			if _id in ["recovery","lifeline"]: dock = Tideworks.RESCUE
			wb.set_camera(0)
			wb._set_view(Vector2(dock.position),dock.size)

		"twins","buckets":
			wb.workspace_layout.tabs.current_tab = 1
			if wb.scene_composer == null or not wb.scene_composer.active: wb.workspace_layout.set_collapsed(false)
			if _id == "buckets":
				wb._set_view(Vector2(80,92),Vector2i(396,188))
			else:
				wb._set_view(Vector2(96,34),Vector2i(670,342))
		"atlas": wb._set_view(Vector2(96,205),Vector2i(352,240))
		"spillway": wb._set_view(Vector2(Breach.VIEW.position),Breach.VIEW.size)
		"lockflight":
			wb.set_camera(0)
			wb._set_view(Vector2(Lock.VIEW.position),Lock.VIEW.size)

		"deck": wb._set_view(Vector2(64,164),Vector2i(344,210))
		"ferry","relay": wb._set_view(Vector2(88,196),Vector2i(336,194))
	print("WB_YARD_READY ",_id," serial=",serial," actors=",wb.applied.actors.size())


static func _dispatch(policy: PackedInt32Array, id: String) -> Dictionary:
	const Port = preload("res://scripts/workbench_tideworks.gd")
	var doc := Port.recovery(policy) if id == "lifeline" else Port.build(policy)
	if doc.is_empty(): return {}
	match id:
		"dispatch":
			doc.selected = 2
			doc.route_events = [
				{"label":"Drive onto the deck · D","actor":2,"region":[195,234,30,60],"action":"mark","target":0},
				{"label":"Brake near centre · H","actor":2,"region":[225,232,110,85],"action":"board","target":1},
				{"label":"Ferry Scout east · W","actor":1,"region":[326,230,170,94],"action":"carry","target":2},
				{"label":"Crane #5 · G H, M, K","actor":5,"region":[901,156,75,78],"action":"lift","target":6}]
		"airmail":
			doc.selected = 4
			doc.route_events = [
				{"label":"Set Wisp on deck","actor":4,"region":[587,211,124,105],"action":"board","target":3},
				{"label":"Sail toward the pier · W","actor":3,"region":[676,216,100,103],"action":"carry","target":4}]
		"lifeline":
			doc.selected = 1
			doc.route_events = [
				{"label":"Tow skiff #2 east · W","actor":1,"region":[489,235,242,88],"action":"tow","target":2}]
	return doc
