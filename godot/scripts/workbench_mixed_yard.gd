extends Node

# The yard only submits plain level starts. No route ticks, control leases
# or auxiliary simulation state survive here.
const Breach = preload("res://scripts/workbench_breach.gd")
const Maps := {
	"quay":["Transfer Quay","Share actor space in Structures and enable it. Catch the falling load on Scout. Switch pilots for the boat or Wisp."],
	"deck":["Flight deck","Pilot #1. Hold W for half a second. Switch to #2 and tap W to ease down. Back on #1, ferry Wisp or launch again."],
	"relay":["Harbour relay","Let the deck settle. Drive right with D. Tap H just before deck centre and let go of D. After handoff, W ferries Scout to the east pier."],
	"ferry":["Roll on, roll off","Let the platform settle. Drive right with D, latch H near the centre. Pilot the platform with W."],
	"atlas":["Atlas freight","Deploy feet and brake with G and H. Once steady use M to hook the barrel, K to lift and N to release."],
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
		"deck": doc = preload("res://scripts/workbench_air_deck.gd").build(policy)
		"ferry","relay":
			doc = preload("res://scripts/workbench_ferry.gd").build(policy)
			if id == "relay":
				doc.route_events = [
					{"label":"Leave the pier · D","actor":2,"region":[205,244,25,44],"action":"mark","target":0},
					{"label":"Brake near centre · H","actor":2,"region":[268,248,24,40],"action":"pilot","target":1},
					{"label":"Ferry Scout east · W","actor":1,"region":[329,250,74,56],"action":"together","target":2}]
		"atlas": doc = preload("res://scripts/workbench_lift_dock.gd").build(policy)
		"spillway": doc = Breach.build(policy)
		"quay": doc = preload("res://scripts/workbench_mechanical_scenarios.gd").transfer_quay(policy)
		_: return wb.refuse("Unknown mixed yard.")
	if doc.is_empty() or not wb.apply(doc,false,0,false,false,{},{},false): return false
	_pending = wb._pending_request_serial
	wb._pending_pilot_id = int(doc.selected)

	_id = id
	return true


func installed(serial: int) -> void:
	if serial <= 0 or serial != _pending: return
	_pending = 0
	wb._name.text = "yard-"+_id+"-"+str(int(Time.get_unix_time_from_system()))
	wb.message = Maps[_id][1]
	match _id:
		"atlas": wb._set_view(Vector2(96,205),Vector2i(352,240))
		"spillway": wb._set_view(Vector2(Breach.VIEW.position),Breach.VIEW.size)
		"deck": wb._set_view(Vector2(64,164),Vector2i(344,210))
		"ferry","relay": wb._set_view(Vector2(88,196),Vector2i(336,194))
	print("WB_YARD_READY ",_id," serial=",serial," actors=",wb.applied.actors.size())
