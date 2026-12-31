class_name CyberPhysicalUsableEquipment
extends RefCounted

# Main-thread ownership for one physical piece of equipment. The cellular owner
# receives copied poses/identities and returns receipts; it never sees this rig.
const Heads = preload("res://scripts/industry_heads.gd")
const Layout = preload("res://scripts/industry_machine_layout.gd")
const Catalog = preload("res://scripts/usable_catalog.gd")
const Boats = preload("res://scripts/pixelboat_profile.gd")
const VERSION: int = 1
const MAX_PARTS: int = 8
const SETTLE_SPEED: float = 3.0
const SETTLE_ANGULAR_SPEED: float = 0.45
const SETTLE_TICKS: int = 8
const MAX_SETTLE_TICKS: int = 360
const ACTION_KEYS: Array[String] = ["usable_index", "instance_id", "equipment_epoch", "aim",
	"power", "trigger", "alternate", "drop", "attach", "cycle", "interact", "machine_kind",
	"machine_use","machine_place","machine_recover","machine_repair","machine_load","machine_unload","refill","deposit"]
const INDUSTRY_KEYS := ["machine_use","machine_place","machine_recover","machine_repair","machine_load","machine_unload","refill","deposit"]
const BUTTON_KEYS: Array[String] = ["trigger", "alternate", "drop", "attach", "cycle", "interact",
	"machine_use","machine_place","machine_recover","machine_repair","machine_load","machine_unload","refill","deposit"]

var actor_id: int = -1
var instance_id: String = ""
var equipment_epoch: int = 1
var usable_index: int = -1
var body_id: int = 0
var state: String = "none"
var charge: float = 100.0
var cooldown: float = 0.0
var last_result: String = "none"
var accepted_uses: int = 0
var refused_uses: int = 0
var last_recoil: Vector2 = Vector2.ZERO
var last_receipt: Dictionary = {}
var processor_state: Dictionary = {"state": "inactive"}
var _rig
var _run_id: String = ""
var _epoch: int = 0
var _generation: int = 0
var _tick: int = 0
var _deadline: int = -1
var _request_sequence: int = 0
var _pending: Dictionary = {}
var _requests: Array = []
var _buttons: Dictionary = {}
var _rearm: bool = false
var _requested_aim: Vector2 = Vector2.RIGHT
var _deploy_intent: bool = false
var _settle_ticks: int = 0
var _deploy_ticks: int = 0
var _deploy_power: float = 1.0
var _last_readback_tick: int = -1
var _cell_patch: Dictionary = {}
var _projectiles: Array = []
var salvage: RefCounted
var _absent: bool = false
var _rack_enabled := false
var _heads := PackedInt32Array()
var _power := 1.0
var _interaction := {}
var _industry := {}
var _stock := {}
var _stowed := {}
var _machines := {}
var _machine_kind := "stone_grinder"
var _wet := false
var _jam := 0.0
var _configured := false
var _definitions := {}


func _head() -> Dictionary:
	return _definitions.get(usable_index,{}) if not _industry.is_empty() else Catalog.entry(usable_index)


func damage(amount: float) -> void:
	# Called only by the accepted contact owner on a fresh equipment hit.
	if _industry.is_empty() or not is_finite(amount) or amount <= 0: return
	_jam = maxf(_jam,clampf(amount * 0.04,0.08,1.5))
	last_result = "impact_jam"


static func definition(base: Dictionary, _loadout: Dictionary = {}) -> Dictionary:
	var data: Dictionary = base.duplicate(true)
	if str(data.get("equipment_preparation", "mounted")) == "none":
		# Boats own a separate bounded apparatus graph; generic absence retains
		# its single-body contract. Only the canonical boat topology is admitted.
		var valid_topology: bool=data.get("parts",[]).size()==1 and data.get("joints",[]).is_empty()
		if StringName(str(data.get("id",""))) in Boats.IDS:
			var expected:=Boats.definition(StringName(str(data.id)))
			valid_topology=data.get("parts")==expected.parts and data.get("joints")==expected.joints and data.get("boat_equipment")==expected.boat_equipment
		if not valid_topology or not data.get("mounts",[]).is_empty() \
			or (not _loadout.is_empty() and (_loadout.get("preparation")!="none" or _loadout.get("usable_index")!=-1)):
			return {}
		data["equipment_managed"] = true
		return data
	if data.get("mounts", []).is_empty() or data.get("parts", []).is_empty():
		return {}
	var mount: Dictionary = data.mounts[0]
	var held: int = int(mount.get("held_part", -1))
	if held < 0:
		if data.parts.size() >= MAX_PARTS:
			return {}
		held = data.parts.size()
		var host: int = int(mount.part)
		var host_part: Dictionary = data.parts[host]
		var half: Vector2 = Vector2(host_part.size) * 0.5
		mount.offset = Vector2(half.x, clampf(Vector2(mount.offset).y, -half.y, half.y))
		var axis: Vector2 = Vector2.RIGHT
		var tool_size: Vector2 = Vector2(5.0, 2.5)
		var host_angle: float = float(host_part.get("angle", 0.0))
		var pivot: Vector2 = Vector2(host_part.offset) + Vector2(mount.offset).rotated(float(host_part.get("angle", 0.0)))
		# The permanent mounting chassis is shared by live loadout changes; a
		# dropped chassis must return before it can be retooled. No spare is made.
		data.parts.append({"id": "equipment", "shape": "rectangle", "offset": pivot + (axis * 2.5).rotated(host_angle),
			"size": tool_size, "mass": 0.12, "angle": host_angle,
			"role": "usable", "color": Color(0.84, 0.66, 0.28), "friction": 0.8, "bounce": 0.02})
		data.joints.append({"id": "equipment_grip", "type": "rotary", "a": host, "b": held,
			"anchor": pivot, "limits": mount.get("limits", Vector2(-2.5, 2.5)),
			"role": "equipment", "aim_axis": axis, "motor_speed": 9.0,
			"max_force": 100.0, "softness": 0.025})
		mount.held_part = held
	# Use the joint which actually owns the held body, including the suspended
	# payload and hammer's distal limb. Its grip is not a fictitious root mount.
	for joint: Dictionary in data.joints:
		if int(joint.b) != held and int(joint.a) != held:
			continue
		var host: int = int(joint.a) if int(joint.b) == held else int(joint.b)
		mount.part = host
		mount.offset = (Vector2(joint.anchor) - Vector2(data.parts[host].offset)).rotated(-float(data.parts[host].get("angle", 0.0)))
		mount["physical_joint_id"] = str(joint.get("id", ""))
		mount["physical_limits"] = joint.get("limits", Vector2(-2.5, 2.5))
		mount["aim_axis"] = joint.get("aim_axis", Vector2.RIGHT)
		# Preserve the payload sling, hammer and blade's authored joint roles;
		# the equipment owner only steers joints that already advertise aim.
		if str(joint.get("role", "")) in ["aim", "tool", "equipment"]:
			joint["equipment_aim"] = true
		break
	mount["equipment_managed"] = true
	data["equipment_managed"] = true
	var bounds := Rect2()
	var first: bool = true
	for part: Dictionary in data.parts:
		var pose := Transform2D(float(part.get("angle", 0.0)), part.offset)
		var half: Vector2 = Vector2(part.size) * 0.5
		for corner: Vector2 in [Vector2(-half.x, -half.y), Vector2(half.x, -half.y),
			Vector2(half.x, half.y), Vector2(-half.x, half.y)]:
			var point: Vector2 = pose * corner
			bounds = Rect2(point, Vector2.ZERO) if first else bounds.expand(point)
			first = false
	data["bounds"] = bounds
	data["body_size"] = bounds.size
	data["spawn_floor_clearance"] = bounds.end.y + 2.0
	data["spawn_radius"] = maxf(bounds.position.length(), bounds.end.length()) + 2.0
	data["part_count"] = data.parts.size()
	return data


static func _integer(value: Variant, minimum: int, maximum: int) -> bool:
	return (value is int or value is float) and is_finite(float(value)) \
		and float(value) == floorf(float(value)) and float(value) >= minimum and float(value) <= maximum


static func normalized_action(value: Variant) -> Dictionary:
	if not value is Dictionary or value.is_empty():
		return {}
	for key: Variant in value:
		if (not key is String and not key is StringName) or str(key) not in ACTION_KEYS:
			return {}
	if not _integer(value.get("usable_index"), -1, Catalog.count() - 1) \
		or not value.get("instance_id") is String or str(value.instance_id).is_empty() \
		or not _integer(value.get("equipment_epoch"), 1, 9007199254740991):
		return {}
	var result: Dictionary = {"usable_index": int(value.usable_index), "instance_id": str(value.instance_id),
		"equipment_epoch": int(value.equipment_epoch), "aim": Vector2.ZERO, "power": 1.0,
		"trigger": false, "alternate": false, "drop": false, "attach": false}
	for button: String in BUTTON_KEYS:
		if value.has(button) and not value[button] is bool:
			return {}
		result[button] = bool(value.get(button, false))
	if value.has("machine_kind"):
		if not value.machine_kind is String or (value.machine_kind != "" and value.machine_kind not in Layout.KINDS): return {}
		result.machine_kind = value.machine_kind
	if value.has("power"):
		if not (value.power is int or value.power is float) or not is_finite(float(value.power)):
			return {}
		result.power = clampf(float(value.power), 0.0, 1.0)
	if value.has("aim"):
		var aim: Variant = value.aim
		if aim is Array and aim.size() == 2:
			if not (aim[0] is int or aim[0] is float) or not (aim[1] is int or aim[1] is float):
				return {}
			aim = Vector2(float(aim[0]), float(aim[1]))
		if not aim is Vector2 or not aim.is_finite():
			return {}
		result.aim = aim.limit_length(1.0)
	return result


func configure(rig, session_run: String, actor_epoch: int, slot: int, first_body: int, initial_usable: int) -> bool:
	var mount: Dictionary = rig.equipment_mount_state()
	_absent = str(rig.capabilities().get("equipment_preparation", "mounted")) == "none"
	if (_absent and (not mount.is_empty() or initial_usable != -1)) \
		or (not _absent and mount.is_empty()) or initial_usable < -1 or initial_usable >= Catalog.count():
		return false
	_rig = rig
	_run_id = session_run
	_epoch = actor_epoch
	actor_id = slot
	body_id = 0 if _absent else first_body + int(mount.held_part) + 1
	instance_id = "%s:%d:%d:equipment" % [session_run, actor_epoch, slot]
	usable_index = initial_usable
	state = "held" if usable_index >= 0 else "none"
	last_result = "equipped" if usable_index >= 0 else "unequipped"
	return true


func matches(action: Dictionary) -> bool:
	if _industry.is_empty():
		if action.get("machine_kind","") != "": return false
		for key: String in INDUSTRY_KEYS:
			if action.get(key,false): return false
	if not _rack_enabled and (action.get("cycle", false) or action.get("interact", false)): return false
	return action.get("instance_id") == instance_id \
		and int(action.get("equipment_epoch", -1)) == equipment_epoch


# Bound once per authored actor session. Re-observing a session must never
# resurrect a dropped body, replenish a head or undo a player's selection.
func install_rack(heads: PackedInt32Array, power: float, industry: Dictionary = {}) -> bool:
	if _absent or salvage != null: return false
	if _rack_enabled: return _heads == heads and is_equal_approx(_power, power) and _industry == industry
	if usable_index != (-1 if heads.is_empty() else heads[0]): return false
	if not industry.is_empty():
		if not Heads.problem(industry.get("tools")).is_empty() or not industry.get("machines") is Dictionary: return false
		_industry = industry.duplicate(true)
		for head: int in heads: _definitions[head] = Heads.entry(industry.tools,head)
		if industry.tools.mode == "finite" and industry.tools.stock.charge: charge = industry.tools.stock.initial
	_heads = heads.duplicate()
	_power = power
	_rack_enabled = true
	return true


func can_select(index: int) -> bool:
	if _absent: return false
	if index == usable_index: return true
	if _rack_enabled and (not _heads.has(index) or not _pending.is_empty()): return false
	return state in ["held", "none"]


func pre_advance(action: Dictionary, fallback_aim: Vector2, allowed: bool) -> void:
	if not allowed or action.is_empty() or not matches(action):
		_rig.set_equipment_aim(Vector2.ZERO, false)
		return
	var aim: Vector2 = action.get("aim", Vector2.ZERO)
	if aim.length_squared() < 0.00001:
		aim = fallback_aim
	if aim.length_squared() > 0.00001:
		_requested_aim = aim.normalized()
	if _industry.is_empty():
		_rig.set_equipment_aim(_requested_aim, state in ["held", "none"], _rack_enabled)
	else:
		_rig.set_equipment_aim(_requested_aim, state in ["held", "none"], true, _head().get("aim_speed",1.0))


func advance(action: Dictionary, delta: float, current_tick: int, generation: int, deadline: int, allowed: bool) -> void:
	if _absent:
		return
	_tick = current_tick
	_generation = generation
	_deadline = deadline
	cooldown = maxf(0.0, cooldown - minf(delta, 1.0 / 30.0))
	_jam = maxf(0.0, _jam - minf(delta,1.0 / 30.0))
	if _industry.is_empty():
		charge = minf(100.0, charge + minf(delta, 1.0 / 30.0) * 6.0)
	if not allowed:
		cancel(generation)
		return
	if not action.is_empty() and matches(action):
		var requested: int = int(action.usable_index)
		var pressed: Dictionary = {}
		for button: String in BUTTON_KEYS:
			pressed[button] = bool(action.get(button, false)) and not bool(_buttons.get(button, false))
			_buttons[button] = bool(action.get(button, false))
		if not _industry.is_empty():
			if _pending.is_empty() and action.get("machine_kind","") != "": _machine_kind = action.machine_kind
			var operation := ""
			for key: String in INDUSTRY_KEYS:
				if not pressed[key]: continue
				if operation != "" or pressed.trigger or pressed.alternate or pressed.cycle or pressed.drop or pressed.attach or pressed.interact:
					_refuse("ambiguous_action")
					return
				operation = key
			if not operation.is_empty():
				if _pending.is_empty(): _request(operation,1.0)
				else: _refuse("pending")
				return
			if _jam > 0 and (action.trigger or action.alternate):
				_refuse("impact_jam")
				return
		if _rack_enabled:
			if not _pending.is_empty() and (pressed.cycle or pressed.drop or pressed.attach or pressed.interact):
				_refuse("pending")
				return
			if pressed.cycle:
				if _heads.size() < 2:
					_refuse("no_other_head")
					return
				requested = _heads[(_heads.find(usable_index) + 1) % _heads.size()]
			if pressed.interact:
				if pressed.cycle or pressed.drop or pressed.attach or pressed.trigger or pressed.alternate:
					_refuse("ambiguous_action")
					return
				_request("interact", 1.0)
				return
		if requested != usable_index:
			if can_select(requested):
				_remember_processor()
				usable_index = requested
				equipment_epoch += 1
				_retire_pending()
				if salvage != null: salvage.cancel()
				_rearm = bool(action.trigger) or bool(action.alternate)
				processor_state = _stowed.get(usable_index,{"state":"inactive"}).duplicate()
				state = "held" if usable_index >= 0 else "none"
				last_result = "equipped_release_to_arm" if _rearm else ("equipped" if usable_index >= 0 else "unequipped")
				return
			_refuse("selection_requires_held_body")
			return
		if bool(pressed.drop) and bool(pressed.attach):
			_refuse("ambiguous_attachment_action")
			return
		if bool(pressed.drop):
			_drop(false)
			return
		if bool(pressed.attach):
			_attach()
			return
		if _rearm:
			if not bool(action.trigger) and not bool(action.alternate):
				_rearm = false
			return
		if salvage != null and salvage.drone and pressed.trigger:
			salvage.bore()
			return
		if _rack_enabled and usable_index < 0 and (pressed.trigger or pressed.alternate):
			_refuse("empty_rack")
			return
		if usable_index >= 0:
			var power := minf(_power, float(action.power))
			var category: StringName = Catalog.category_for(usable_index)
			if category == Catalog.CATEGORY_OBJECT and bool(pressed.trigger):
				if power <= 0.0:
					_refuse("zero_power")
					return
				if _rack_enabled and state == "held":
					if not _processor_available():
						_refuse("exhausted_device")
						return
					if cooldown > 0.0 or charge < float(_head().cost):
						_refuse("cooldown" if cooldown > 0.0 else "resource")
						return
				_deploy_power = power
				if state == "held":
					_drop(true)
				elif state == "released":
					_deploy_intent = true
					_deploy_ticks = 0
					last_result = "settling"
				elif state == "fixed" and _pending.is_empty():
					_request("deploy", power)
				elif state == "deployed":
					_refuse("already_installed")
			elif bool(pressed.alternate):
				if category == Catalog.CATEGORY_OBJECT:
					_refuse("processor_pickup_requires_attach")
				elif state == "held":
					_request("alternate", power)
			elif (bool(action.trigger) if category == Catalog.CATEGORY_TOOL else bool(pressed.trigger)):
				if state == "held":
					_request("use", power)
				else:
					_refuse("equipment_not_held")
	elif action.is_empty():
		_buttons.clear()
	if _deploy_intent and state == "released" and _pending.is_empty():
		_settle_deployment()


# A rapid pickup or cycle can return to a head before the worker publishes
# another row. Preserve only its last confirmed counters. The worker owns
# admission and history, and a copied UI observation cannot refill either.
func _remember_processor() -> void:
	if _industry.is_empty() or not processor_state.has("stock") or Catalog.category_for(usable_index) != Catalog.CATEGORY_OBJECT:
		return
	var progress := {"state":"inactive"}
	for key: String in ["stock","age","cycles","lifetime","cooldown"]:
		if processor_state.has(key): progress[key] = processor_state[key]
	_stowed[usable_index] = progress


func _processor_available() -> bool:
	if processor_state.get("stock",1) <= 0 and Heads.Stock.batch_limited(_stock,_head().id): return false
	return not _stock.get("devices",true) or processor_state.get("age",0.0) < processor_state.get("lifetime",45.0)


func _drop(deploy: bool) -> void:
	if state not in ["held", "none"] or not _rig.release_usable():
		_refuse("release_requires_owned_grip")
		return
	_retire_pending()
	if salvage != null: salvage.cancel()
	equipment_epoch += 1
	state = "released"
	_deploy_intent = deploy
	_deploy_ticks = 0
	_settle_ticks = 0
	last_result = "settling" if deploy else "released"
	_rig.refresh_observation()


func _attach() -> void:
	if state in ["held", "none"]:
		_refuse("already_attached")
		return
	if not _rig.attach_usable():
		_refuse("reattach_requires_proximity_and_clearance")
		return
	_retire_pending()
	equipment_epoch += 1
	state = "held" if usable_index >= 0 else "none"
	_deploy_intent = false
	_rearm = true
	_remember_processor()
	processor_state = _stowed.get(usable_index,{"state":"inactive"}).duplicate()
	last_result = "reattached_release_to_arm"
	_rig.refresh_observation()


func _settle_deployment() -> void:
	_deploy_ticks += 1
	var mount: Dictionary = _rig.equipment_mount_state()
	if mount.is_empty():
		_deploy_intent = false
		_refuse("missing_equipment_body")
		return
	var settled: bool = Vector2(mount.velocity).length() <= SETTLE_SPEED \
		and absf(float(mount.angular_velocity)) <= SETTLE_ANGULAR_SPEED and bool(mount.supported)
	_settle_ticks = _settle_ticks + 1 if settled else 0
	if _settle_ticks >= SETTLE_TICKS:
		if not _rig.fix_usable():
			_deploy_intent = false
			_refuse("cannot_fix_equipment")
			return
		state = "fixed"
		_deploy_intent = false
		equipment_epoch += 1
		_request("deploy", _deploy_power)
	elif _deploy_ticks >= MAX_SETTLE_TICKS:
		_deploy_intent = false
		_refuse("deployment_did_not_settle")


func _request(operation: String, power: float) -> void:
	if not _pending.is_empty():
		return
	var local := operation == "interact" or operation in INDUSTRY_KEYS
	var payload_alternate: bool = operation == "alternate" and Catalog.category_for(usable_index) == Catalog.CATEGORY_PROJECTILE
	if not local and operation != "deploy" and not payload_alternate and cooldown > 0.0:
		_refuse("cooldown")
		return
	if power <= 0.0 and not payload_alternate:
		_refuse("zero_power")
		return
	var definition_value: Dictionary = _head()
	# U01-U32 costs are authored per accepted activation; power controls the
	# effect, not its accounting charge. The worker owns the final decision.
	var required: float = float(definition_value.get("cost", 0.0))
	if charge < required and not payload_alternate and not local:
		_refuse("resource")
		return
	var pose: Dictionary = _rig.equipment_mount_state()
	if pose.is_empty() or (not local and operation != "deploy" and not payload_alternate and not bool(pose.clearance)):
		_refuse("muzzle_blocked")
		return
	_request_sequence += 1
	_pending = {"version": VERSION, "run_id": _run_id, "epoch": _epoch, "actor_id": actor_id,
		"generation": _generation, "equipment_epoch": equipment_epoch, "instance_id": instance_id,
		"usable_index": usable_index, "body_id": body_id, "sequence": _request_sequence,
		"request_id": "%s:%d:%d" % [instance_id, equipment_epoch, _request_sequence],
		"operation": operation, "power": power}
	if salvage != null and operation == "use" and usable_index == Catalog.index_for(&"seed_pod"):
		salvage.consume(self,_pending)
	else:
		_requests.append(_pending.duplicate(true))
	last_result = "awaiting_cellular_admission"


func _refuse(reason: String) -> void:
	last_result = reason
	if salvage != null: salvage.message = reason.replace("_"," ")
	refused_uses += 1


func _retire_pending() -> void:
	_pending.clear()
	_requests.clear()


func cancel(generation: int) -> void:
	if salvage != null: salvage.cancel()
	_generation = generation
	_deadline = -1
	_retire_pending()
	_buttons.clear()
	_rearm = false
	_deploy_intent = false
	_settle_ticks = 0
	_rig.set_equipment_aim(Vector2.ZERO, false)
	# Released/deployed bodies and already committed worker entities persist.
	# A producer cancellation is neither pickup nor a velocity-changing action.
	last_result = "cancelled"


func drain_requests() -> Array:
	var result: Array = _requests.duplicate(true)
	_requests.clear()
	return result


func reject_requests(requests: Array, reason: String) -> void:
	for request: Variant in requests:
		if request is Dictionary and not _pending.is_empty() and request.get("request_id") == _pending.get("request_id"):
			_retire_pending()
			_refuse(reason)


func accept_receipt(receipt: Dictionary, generation: int, current_tick: int, deadline: int) -> bool:
	if _pending.is_empty() or generation != _generation or current_tick >= deadline:
		return false
	for key: String in ["version", "run_id", "epoch", "actor_id", "generation", "equipment_epoch", "instance_id",
		"usable_index", "body_id", "sequence", "request_id", "operation"]:
		if receipt.get(key) != _pending.get(key):
			return false
	if not receipt.get("accepted") is bool or not receipt.get("consumed") is bool:
		return false
	for key: String in ["charge", "cooldown"]:
		var value: Variant = receipt.get(key)
		if not (value is int or value is float) or not is_finite(float(value)):
			return false
	if float(receipt.charge) < 0.0 or float(receipt.charge) > 100.0 or float(receipt.cooldown) < 0.0 or float(receipt.cooldown) > 60.0:
		return false
	var accepted: bool = bool(receipt.accepted) and bool(receipt.consumed)
	var operation: String = str(_pending.operation)
	var power: float = float(_pending.power)
	charge = float(receipt.charge)
	cooldown = float(receipt.cooldown)
	last_receipt = receipt.duplicate(true)
	last_result = str(receipt.get("reason", "accepted" if accepted else "refused"))
	_retire_pending()
	if not accepted:
		refused_uses += 1
		return true
	accepted_uses += 1
	if operation == "deploy":
		if state == "fixed":
			state = "deployed"
			processor_state = {"state": "ready"}
	elif state == "held" and operation in ["use", "alternate"]:
		# Applying at most once is guaranteed by consuming the matching pending
		# token before touching Rapier. No forged receipt supplies an impulse.
		var category: StringName = Catalog.category_for(usable_index)
		var magnitude: float = (8.0 if category == Catalog.CATEGORY_PROJECTILE else 1.1) * power
		if salvage != null and receipt.has("kind"):
			magnitude = 0.0 if receipt.kind in [0,3,4] else 3.0
		elif operation == "alternate" and category == Catalog.CATEGORY_PROJECTILE:
			magnitude = 0.0
		elif operation == "alternate":
			magnitude *= 0.35
		if not _industry.is_empty(): magnitude *= float(_head().get("recoil",1.0))
		last_recoil = _rig.apply_equipment_recoil(magnitude)
	return true


func accept_readback(row: Dictionary, feedback: Dictionary, generation: int) -> bool:
	if row.get("run_id") != _run_id or row.get("epoch") != _epoch \
		or row.get("actor_id") != actor_id or row.get("generation") != generation \
		or row.get("instance_id") != instance_id or row.get("equipment_epoch") != equipment_epoch \
		or row.get("usable_index") != usable_index or row.get("body_id") != body_id \
		or not _integer(feedback.get("tick"), 0, 9007199254740991) \
		or int(feedback.tick) <= _last_readback_tick:
		return false
	for key: String in ["charge", "cooldown"]:
		if not (row.get(key) is int or row.get(key) is float) or not is_finite(float(row[key])):
			return false
	if float(row.charge) < 0.0 or float(row.charge) > 100.0 or float(row.cooldown) < 0.0 or float(row.cooldown) > 60.0:
		return false
	_last_readback_tick = int(feedback.tick)
	charge = float(row.charge)
	cooldown = float(row.cooldown)
	if _rack_enabled:
		_interaction = row.get("interaction", {}).duplicate(true)
		if not _industry.is_empty() and row.has("stock"):
			_configured = true
			_stock = row.stock.duplicate(true)
			_machines = feedback.get("machines",{}).duplicate(true)
			_wet = row.get("wet",false)
		if state == "held" and row.has("storage"):
			processor_state = row.storage.duplicate(true)
	if row.get("cell_patch") is Dictionary:
		_cell_patch = row.cell_patch.duplicate(true)
	_projectiles.clear()
	for projectile: Variant in feedback.get("projectiles", []):
		if _projectiles.size() >= 64:
			break
		if projectile is Dictionary and int(projectile.get("owner", -1)) == actor_id:
			_projectiles.append(projectile.duplicate(true))
	for device: Variant in feedback.get("objects", []):
		if device is Dictionary and device.get("instance_id") == instance_id \
			and device.get("equipment_epoch") == equipment_epoch and device.get("body_id") == body_id:
			processor_state = device.duplicate(true)
			processor_state["state"] = str(device.get("status", "waiting"))
			break
	return true


func observation(include_network := true) -> Dictionary:
	if _absent:
		return {"preparation": "none", "state": "none", "usable_index": -1,
			"body_id": 0, "available": false, "ready": false, "cell_patch": {}}
	var result: Dictionary = _rig.equipment_mount_state().duplicate(true)
	if salvage != null:
		result["salvage"] = salvage.status()
		result["cw_tool"] = salvage.selected
		result["cw_stock"] = salvage.stock.duplicate()
		result["drone"] = salvage.drone
	if _rack_enabled:
		result["rack"] = _heads.duplicate()
		result["power"] = _power
		result["interaction"] = _interaction.duplicate(true)
	var definition_value: Dictionary = _head()
	result.merge({"instance_id": instance_id, "equipment_epoch": equipment_epoch, "body_id": body_id,
		"usable_index": usable_index, "usable_id": str(definition_value.get("id", "")),
		"name": str(definition_value.get("name", "None")), "category": str(definition_value.get("category", "")),
		"state": state, "released": state in ["released", "fixed", "deployed"],
		"requested_aim": _requested_aim, "charge": charge, "cooldown": cooldown,
		"ready": usable_index >= 0 and state == "held" and cooldown <= 0.0 and _pending.is_empty() and not _rearm \
			and charge >= float(definition_value.get("cost", 0.0)),
		"pending": not _pending.is_empty(), "request_id": str(_pending.get("request_id", "")),
		"last_result": last_result, "last_receipt": last_receipt.duplicate(true),
		"accepted_uses": accepted_uses, "refused_uses": refused_uses, "last_recoil": last_recoil,
		"deploy_intent": _deploy_intent, "processor_state": processor_state.duplicate(true),
		"cell_patch": _cell_patch.duplicate(true), "projectiles": _projectiles.duplicate(true)}, true)
	if not _industry.is_empty():
		result["industry"] = definition_value.duplicate(true)
		result["stock"] = _stock.duplicate(true)
		# Copy large installation telemetry once for a full observation.
		# Issuing a keyboard lease only needs the selected head and local control.
		if include_network: result["machines"] = _machines
		result["machine_kind"] = _machine_kind
		result["wet"] = _wet
		result["jam"] = _jam
		if _jam > 0: result.ready = false
		if result.ready and _stock.get("materials",false):
			var needed := Heads.ammo(definition_value)
			if needed > 0 and int(_stock.amounts.get(needed,0)) < (int(_stock.water_unit) if needed == 3 else 1):
				result.ready = false
	if _rack_enabled and result.ready:
		if definition_value.category == Catalog.CATEGORY_OBJECT:
			result.ready = _processor_available()
		else:
			result.ready = bool(result.clearance)
	return result.duplicate(true)


func frame(generation: int, current_tick: int, deadline: int, enabled: bool, parts: Array) -> Dictionary:
	var pose: Dictionary = _rig.equipment_mount_state()
	if pose.is_empty():
		return {}
	var packet := {"actor_id": actor_id, "generation": generation, "equipment_epoch": equipment_epoch,
		"instance_id": instance_id, "usable_index": usable_index, "state": state, "body_id": body_id,
		"position": pose.position, "rotation": pose.rotation, "half_extents": pose.half_extents,
		"muzzle": pose.muzzle, "direction": pose.aim_direction, "owner_origin": pose.owner_origin,
		"active": enabled and current_tick < deadline, "lease_deadline": deadline, "parts": parts.duplicate(true)}
	if _rack_enabled: packet["rack"] = true
	if not _industry.is_empty():
		packet["machine_kind"] = _machine_kind
		if not _configured: packet["industry"] = _industry.duplicate(true)
	return packet


func device_frame() -> Dictionary:
	if state not in ["fixed", "deployed"]:
		return {}
	var pose: Dictionary = _rig.equipment_mount_state()
	return {"instance_id": instance_id, "actor_id": actor_id, "equipment_epoch": equipment_epoch,
		"usable_index": usable_index, "body_id": body_id, "position": pose.position,
		"rotation": pose.rotation, "half_extents": pose.half_extents, "state": state}
