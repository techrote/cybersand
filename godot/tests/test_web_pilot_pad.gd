extends SceneTree

const Pad = preload("res://scripts/web_pilot_pad.gd")

class Interaction:
	extends RefCounted
	func blocks_human_input() -> bool: return false

class Bench:
	extends VBoxContainer
	var host: Control
	var applied := {"deckwalker":{"actor":2}}
	var pilot_slot := 1
	var id := 2
	var modal := false
	var actor_interaction := Interaction.new()
	var _actor_input_rearm := false
	var _physical_epoch := 3
	var paused := false
	var samples := 0

	func _actor_window_has_focus() -> bool: return true
	func pilot_id() -> int: return id
	func busy() -> bool: return false
	func modal_input_blocked() -> bool: return modal
	func _publish_workbench_keyboard() -> void: samples += 1


var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)


func _initialize() -> void:
	run.call_deferred()


func touch(index: int, point: Vector2, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = point
	event.pressed = down
	root.push_input(event,true)


func run() -> void:
	var bench := Bench.new()
	bench.host = bench
	root.add_child(bench)
	bench.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bar := HBoxContainer.new()
	bench.add_child(bar)
	var pad := Pad.new()
	pad.mount(bench,bar)
	pad.set_open(true)
	for frame in 4: await process_frame
	expect(Pad.CABLE[KEY_X] == "Reel in" and Pad.CABLE[KEY_Z] == "Out", "Cable direction labels follow the pilot sampler")
	expect(pad._buttons.has(KEY_N) and pad._buttons.has(KEY_U),"Runner can drop and recover equipment")
	var left: Button = pad._buttons[KEY_A]
	var jump: Button = pad._buttons[KEY_SPACE]
	touch(1,left.get_global_rect().get_center(),true)
	touch(2,jump.get_global_rect().get_center(),true)
	expect(pad.held(KEY_A) and pad.held(KEY_SPACE),"Two independent contacts")
	expect(not Input.is_key_pressed(KEY_A) and not Input.is_key_pressed(KEY_SPACE),"No synthetic editor keys")
	touch(1,Vector2(8,500),false)
	expect(not pad.held(KEY_A) and pad.held(KEY_SPACE),"Release outside original button")
	bench.modal = true
	await process_frame
	await process_frame
	expect(not pad.held(KEY_SPACE),"Modal revokes touch")
	touch(2,jump.get_global_rect().get_center(),false)
	bench.modal = false
	await process_frame
	await process_frame
	touch(3,left.get_global_rect().get_center(),true)
	expect(pad.held(KEY_A),"Press after dismissal")
	bench.id = 3
	expect(not pad.held(KEY_A),"No carry into next pilot")
	bench.id = 2
	bench._physical_epoch += 1
	expect(not pad.held(KEY_A),"No carry into next session")
	bench._physical_epoch -= 1
	touch(3,Vector2(10,420),false)
	bench.paused = true
	touch(4,jump.get_global_rect().get_center(),true)
	bench.paused = false
	expect(not pad.held(KEY_SPACE),"Paused presses cannot arm")
	touch(4,jump.get_global_rect().get_center(),false)
	touch(5,jump.get_global_rect().get_center(),true)
	expect(pad.held(KEY_SPACE),"Press before hiding")
	pad.set_open(false)
	expect(not pad.held(KEY_SPACE),"Hiding revokes held edges")
	expect(bench.samples>=5,"Ordinary sampler receives press and release edges")
	bench.queue_free()
	await process_frame
	print("WEB PILOT PAD ",checks," checks ",failures," failures")
	quit(1 if failures else 0)
