class_name CyberPhysicalUsableRuntime
extends RefCounted

# The only owner of physical-equipment cellular effects. No scene node, body RID,
# controller or main-thread callback crosses this copied-value boundary.
const Heads = preload("res://scripts/industry_heads.gd")
const Stock = preload("res://scripts/industry_stock.gd")
const Machines = preload("res://scripts/industry_machines.gd")
const Layout = preload("res://scripts/industry_machine_layout.gd")
const INDUSTRY_KEYS := ["machine_use","machine_place","machine_recover","machine_repair","machine_load","machine_unload","refill","deposit"]
const Catalog = preload("res://scripts/usable_catalog.gd")
const Capacity = preload("res://scripts/workbench_sandbox_capacity.gd")
const CanvasLimits = preload("res://scripts/workbench_canvas_limits.gd")
const MAX_ACTORS: int = Capacity.MAX_ACTORS
const MAX_REQUESTS: int = Capacity.MAX_ACTORS
const MAX_DEVICES: int = Capacity.MAX_ACTORS * 2
const IDENTITY_KEYS: Array[String] = ["run_id", "epoch", "actor_id", "generation",
	"equipment_epoch", "instance_id", "usable_index", "body_id"]
const REQUEST_KEYS: Array[String] = ["version", "run_id", "epoch", "actor_id", "generation",
	"equipment_epoch", "instance_id", "usable_index", "body_id", "sequence", "request_id",
	"operation", "power"]

var _engine := PhysicalEngine.new()


class PhysicalEngine extends "res://scripts/usable_runtime.gd":
	var epoch: int = -1
	var run_id: String = ""
	var frame: Dictionary = {}
	var receipts: Dictionary = {}
	var last_sequences: PackedInt64Array = PackedInt64Array()
	var body_owners: Dictionary = {}
	var _target_generations := {}
	var _pressure := {}
	var device_history: Dictionary = {} # Bounded admitted actors × ten catalogue processors.
	var active_world: Object
	var world_extent := Vector2i(1024,1024)
	var last_error: String = ""
	var source_diagnostic: Dictionary = {}
	var machines
	var stock
	var runner := -1
	var _industry := {}
	var _runner_binding := {}
	var _heads := {}
	var _resources := {}
	var _meter := {}
	var _meter_error := ""
	# The independently paced desktop may publish past a hit between two
	# draws. Keep at most one recent witness per struck target, for four
	# owner turns. The original hits_last counter remains single-turn.
	var _contacts := {}
	var _meter_end := 0
	var _collected := {}
	var _spent := {}

	func _install_industry(next_frame: Dictionary, extent: Vector2i, world: Object) -> String:
		for pose: Dictionary in next_frame.actors:
			if not pose.has("machine_kind"):
				if runner == pose.actor_id: return "industry_missing"
				continue
			if runner >= 0:
				if runner != pose.actor_id or (pose.has("industry") and pose.industry != _industry): return "industry_changed"
				# Suspension may omit actor rows. Retain the last accepted physical
				# identity so a replacement body cannot inherit its store.
				var issue := CyberPhysicalUsableRuntime._runner_error(_runner_binding,pose)
				if not issue.is_empty(): return issue
				_remember_runner(pose)
				continue
			if not pose.has("industry"): return "industry_missing"
			var built = Machines.new()
			var error: String = built.configure(pose.industry.machines,extent)
			if not error.is_empty(): return error
			var bins = Stock.new()
			if not bins.install(pose.actor_id,pose.industry.tools,world): return "industry_stock"
			_industry = pose.industry.duplicate(true)
			runner = pose.actor_id
			_remember_runner(pose)
			machines = built
			stock = bins
			_resources = bins.snapshot(runner)
			_actors[runner].charge = float(_resources.initial) if _resources.charge else MAX_CHARGE
			for i: int in Catalog.count(): _heads[i] = Heads.entry(_industry.tools,i)
		return ""

	func _remember_runner(pose: Dictionary) -> void:
		for key: String in ["generation","equipment_epoch","usable_index","instance_id","body_id"]:
			_runner_binding[key] = pose[key]

	func _definition(owner: int, index: int) -> Dictionary:
		return _heads[index] if owner == runner and _heads.has(index) else Catalog.entry(index)

	func _projectile_definition(projectile: Dictionary) -> Dictionary:
		return _definition(projectile.owner,projectile.usable_index)

	func _machine_pose(pose: Dictionary) -> Dictionary:
		return {"position":pose.owner_origin,"aim":pose.direction,"actor_id":pose.actor_id,
			"machine_kind":pose.machine_kind,"instance_id":pose.instance_id,"generation":pose.generation,
			"usable_index":pose.usable_index,"muzzle":pose.muzzle,"state":pose.state}

	func _wet(origin: Vector2, world) -> bool:
		for dx: int in [-5,-3,0,3,5]:
			for dy: int in [4,7]:
				if _read(Vector2i(origin.floor()) + Vector2i(dx,dy),world) == 3: return true
		return false

	func reset_physical(next_epoch: int = -1, actor_slots: int = Capacity.DEFAULT_ACTORS) -> void:
		configure(actor_slots, Capacity.MAX_ACTORS)
		_reset_budget()
		epoch = next_epoch
		run_id = ""
		frame = {}
		receipts.clear()
		body_owners.clear()
		_target_generations.clear()
		_pressure.clear()
		device_history.clear()
		_contacts.clear()
		machines = null
		stock = null
		runner = -1
		_industry.clear()
		_runner_binding.clear()
		_resources.clear()
		_heads.clear()
		_meter = {}
		last_sequences.resize(actor_slots)
		last_sequences.fill(-1)
		last_error = ""
		source_diagnostic.clear()

	func advance_physical(delta: float, world: Object, next_frame: Dictionary, requests: Array,
			extent: Vector2i = Vector2i(1024,1024), liquid_devices = null, joined: bool = false) -> void:
		# Keep the smaller diagnostic worlds. Longer canvases must satisfy the
		# ordinary Setup contract. Read and write budgets scale only with actors.
		var small := extent.x > 0 and extent.y > 0 and extent.x <= 2048 and extent.y <= 2048
		if not small and not CanvasLimits.valid(extent):
			last_error = "world_extent"
			return
		var error: String = CyberPhysicalUsableRuntime.frame_error(next_frame)
		if not error.is_empty():
			last_error = error
			return
		for point: Vector2i in next_frame.get("probes",[]):
			if point.x>=extent.x or point.y>=extent.y:
				last_error = "probe_extent"
				return
		if joined:
			# The ordinary worker preflights the entire batch at mailbox admission.
			# A joined Structures turn has no such enqueue, so do it here before
			# advancing any charge, fuses, processors or liquid machinery.
			error = CyberPhysicalUsableRuntime.batch_error(requests, next_frame)
			if not error.is_empty():
				last_error = error
				return
		if int(next_frame.epoch) < epoch:
			last_error = "epoch"
			return
		var required_slots := 0
		for row: Dictionary in next_frame.actors:
			required_slots = maxi(required_slots, int(row.actor_id) + 1)
		# An empty worker may already have adopted this epoch before its first
		# copied frame arrives. That first frame establishes its bounded storage;
		# subsequent frames cannot grow the active owner or reset resource state.
		if int(next_frame.epoch) != epoch or (frame.is_empty() and run_id.is_empty()):
			reset_physical(int(next_frame.epoch), required_slots)
		elif required_slots > _actors.size():
			last_error = "actor_capacity_transition"
			return
		if not run_id.is_empty() and str(next_frame.run_id) != run_id:
			last_error = "run_id"
			return
		if not frame.is_empty() and int(next_frame.tick) < int(frame.tick):
			last_error = "frame_tick"
			return
		if not frame.is_empty():
			var transition_error: String = CyberPhysicalUsableRuntime.frame_transition_error(frame, next_frame)
			if not transition_error.is_empty():
				last_error = transition_error
				return
		if not is_finite(delta) or delta <= 0.0 or requests.size() > CyberPhysicalUsableRuntime.MAX_REQUESTS:
			last_error = "delta_or_capacity"
			return
		if world == null or not world.has_method(&"material_at") \
			or not world.has_method(&"rigid_body_id_at") or not world.has_method(&"emit_disc") \
			or (world.has_method(&"has_failed") and bool(world.has_failed())):
			last_error = "world_unavailable"
			return
		error = _install_industry(next_frame,extent,world)
		if not error.is_empty():
			last_error = error
			return
		if joined and not next_frame.suspended and liquid_devices != null and liquid_devices.configured:
			liquid_devices.before_tick(world)
			if world.has_failed():
				last_error = "liquid_equipment_world"
				return
		run_id = str(next_frame.run_id)
		frame = next_frame.duplicate(true)
		last_error = ""
		_reset_budget()
		active_world = world
		world_extent = extent
		body_owners.clear()
		_target_generations.clear()
		# Unmounted craft are targets only. They never acquire an equipment
		# owner, a charge balance or permission to send a use request here.
		for target: Dictionary in frame.get("targets",[]):
			_target_generations[target.actor_id] = target.generation
			for proxy: int in range(target.first_proxy,target.first_proxy+target.count):
				body_owners[proxy] = target.actor_id
		_centres.resize(_actors.size())
		for actor: Dictionary in frame.actors:
			var owner: int = int(actor.actor_id)
			_target_generations[owner] = actor.generation
			_centres[owner] = actor.muzzle
			_actors[owner].usable_index = actor.usable_index
			_actors[owner].position = actor.position
			for part: Dictionary in actor.parts:
				body_owners[int(part.body_id)] = owner
			if int(actor.body_id) > 0:
				body_owners[int(actor.body_id)] = owner
		for device: Dictionary in frame.devices:
			body_owners[int(device.body_id)] = int(device.actor_id)
		# An inactive session can publish no actor rows while suspended.
		# Absence in that pause packet is not a physical pickup.
		if runner < 0 or not frame.suspended or not frame.actors.is_empty(): _sync_devices()
		if bool(frame.suspended):
			for request: Variant in requests:
				if request is Dictionary:
					_store_receipt(request, false, false, "suspended", 0)
			active_world = null
			return
		_tick += 1
		if not _contacts.is_empty():
			for target: int in _contacts.keys():
				if _tick-_contacts[target].tick>=4: _contacts.erase(target)
		var dt: float = minf(delta, MAX_DELTA)
		_age_effects(dt)
		# Committed payloads and admitted deployed objects are autonomous owner
		# state. Releasing held input does not silently delete a launched fuse.
		_step_projectiles(dt, world)
		if stock != null: stock.release_missing(_projectiles)
		_step_objects(dt, world)
		if machines != null: machines.advance(dt,world,stock,frame,liquid_devices)
		for index: int in range(_actors.size()):
			if index == runner:
				_actors[index].charge = minf(_resources.capacity,float(_actors[index].charge) + _resources.recharge * dt) if _resources.charge else MAX_CHARGE
			else: _actors[index].charge = minf(MAX_CHARGE, float(_actors[index].charge) + CHARGE_PER_SECOND * dt)
			_actors[index].cooldown = maxf(0.0, float(_actors[index].cooldown) - dt)
		var seen: Dictionary = {}
		for request: Variant in requests:
			if not request is Dictionary:
				last_error = "request_type"
				continue
			var reason: String = CyberPhysicalUsableRuntime.request_error(request, frame)
			var owner: int = int(request.get("actor_id", -1)) if request.get("actor_id") is int else -1
			if reason.is_empty() and seen.has(owner):
				reason = "actor_budget"
			if reason.is_empty() and int(request.sequence) <= last_sequences[owner]:
				reason = "sequence"
			if not reason.is_empty():
				_store_receipt(request, false, false, reason, 0)
				continue
			seen[owner] = true
			last_sequences[owner] = int(request.sequence)
			_execute(request, world, liquid_devices)
		_observe_local(world, liquid_devices)
		if frame.has("targets") and runner>=0:
			_pressure = preload("res://scripts/pressure_probe.gd").sample(world,frame.get("probes",[]),
				_actor_frame(runner).get("owner_origin",Vector2.ZERO),world_extent)
		active_world = null

	func _observe_local(world: Object, liquid_devices) -> void:
		# A small contiguous native patch is sufficient for choosing nearby
		# work. Effect/recipe work has priority over optional observation reads.
		for pose: Dictionary in frame.actors:
			var owner: int = int(pose.actor_id)
			_actors[owner]["cell_patch"] = {}
			if owner == runner:
				_actors[owner]["stock"] = stock.snapshot(owner)
				_actors[owner]["wet"] = _wet(pose.owner_origin,world)
			if pose.get("rack", false):
				_actors[owner]["interaction"] = _nearby(pose, world, liquid_devices)
				_actors[owner]["storage"] = device_history.get(_history_key(pose), {"state":"inactive"}).duplicate()
				_actors[owner]["direction"] = pose.direction
				_actors[owner]["muzzle"] = pose.muzzle
				_actors[owner]["rack"] = true
			if read_count_last + 81 > _read_limit:
				continue
			var center: Vector2 = Vector2(pose.muzzle) + Vector2(pose.direction).normalized() * 6.0
			var origin := Vector2i(center.floor()) - Vector2i(4, 4)
			var materials := PackedInt32Array()
			materials.resize(81)
			for index: int in range(81):
				var point := origin + Vector2i(index % 9, int(index / 9))
				materials[index] = maxi(0, _read(point, world))
			_actors[owner]["cell_patch"] = {"origin": origin, "size": Vector2i(9, 9),
				"materials": materials, "tick": _tick, "frame_tick": int(frame.tick)}

	func _actor_frame(owner: int) -> Dictionary:
		return CyberPhysicalUsableRuntime.actor_row(frame, owner)

	# Use actor-relative distance for hand controls even with a detached tool.
	# A dry circuit instead needs an attached, unobstructed physical muzzle.
	func _nearby(pose: Dictionary, world: Object, liquid_devices, nozzle_only: bool = false) -> Dictionary:
		if pose.actor_id == runner and not nozzle_only:
			var machine: Dictionary = machines.nearby(_machine_pose(pose),world)
			if not machine.is_empty():
				machine["machine"] = true
				if not machine.has("label"): machine["label"] = "Use machine"
				return machine
		if liquid_devices != null:
			var device: Dictionary = liquid_devices.nearby_device(pose.owner_origin,nozzle_only)
			if not device.is_empty():
				var end := Vector2(device.cell) + Vector2(0.5, 0.5)
				var owner: int = pose.actor_id
				for point: Vector2i in _line_points(pose.owner_origin, end, MAX_TRACE_STEPS):
					if point == device.cell and not nozzle_only: break
					var body := _body_at(point)
					if body > 0 and body_owners.get(body, -1) == owner: continue
					var material := _read(point, world)
					if body != 0 or (material != EMPTY and material not in LIQUIDS):
						return {"kind":"blocked_nozzle"} if nozzle_only else {}
				return device
		if nozzle_only: return {}
		if pose.state not in ["none", "held"] or not _source_clear(pose, world): return {}
		var hit := _trace_contact(pose.muzzle, pose.muzzle + pose.direction * 14.0, world)
		# Spark 34 couples to Metal 28 in the native signal kernel. Never
		# overwrite a terminal, an intervening obstruction or a rigid mask.
		if hit.get("material") == 28 and hit.get("body_id") == 0 and _body_at(hit.previous) == 0:
			return {"kind":"metal", "index":0, "cell":hit.point, "outlet":hit.previous, "label":"Pulse Metal"}
		return {}


	func _interact(request: Dictionary, pose: Dictionary, world: Object, liquid_devices) -> void:
		var target := _nearby(pose, world, liquid_devices)
		var actor: Dictionary = _actors[pose.actor_id]
		var reason := "no_device_in_reach"
		var written := 0
		if target.get("machine",false):
			_industry_action("machine_use",request,pose,world,liquid_devices)
			return
		if target.get("kind") == "metal":
			if actor.cooldown > 0.00001: reason = "cooldown"
			elif actor.charge < 3.0: reason = "resource"
			elif not _write_if_empty(target.outlet, 34, world): reason = "blocked_terminal"
			else:
				if pose.actor_id != runner or _resources.charge: actor.charge -= 3.0
				actor.cooldown = 0.25
				reason = "pulsed"
				written = 1
		elif not target.is_empty():
			liquid_devices.command(world, {"command":target.kind, "serial":target.serial,
				"index":target.index, "open":not target.active, "on":not target.active}, world_extent)
			reason = "operated"
		actor.last_result = reason
		_store_receipt(request, reason in ["operated", "pulsed"], true, reason, written)
		receipts[pose.actor_id]["target"] = target


	func _industry_action(action: String, request: Dictionary, pose: Dictionary, world: Object, liquid_devices) -> void:
		var result := {"accepted":false,"reason":"no_device_in_reach"}
		var actor: Dictionary = _actors[runner]
		if action.begins_with("machine_"):
			result = machines.operate(action,_machine_pose(pose),world,stock)
		else:
			var nearby := _nearby(pose,world,liquid_devices,true)
			if nearby.get("kind") == "blocked_nozzle":
				result.reason = "blocked_nozzle"
			elif nearby.get("kind") == "nozzle":
				result = liquid_devices.transfer_water(stock,runner,action == "deposit")
			elif action == "refill":
				if not _resources.charge or actor.charge + 0.0001 >= _resources.capacity:
					result.reason = "battery_full"
				elif not stock.withdraw(runner,Stock.COAL,1):
					result.reason = "need_coal"
				else:
					actor.charge = minf(_resources.capacity,float(actor.charge) + 25.0)
					result = {"accepted":true,"reason":"recharged","material":Stock.COAL,"amount":1}
		actor.last_result = str(result.reason)
		_store_receipt(request,result.accepted,true,result.reason,result.get("changed_cells",0))
		receipts[runner]["target"] = result.duplicate(true)


	func _execute(request: Dictionary, world: Object, liquid_devices) -> void:
		var owner: int = int(request.actor_id)
		var actor: Dictionary = _actors[owner]
		var pose: Dictionary = _actor_frame(owner)
		var operation: String = str(request.operation)
		if operation == "interact":
			_interact(request, pose, world, liquid_devices)
			return
		if operation in INDUSTRY_KEYS:
			_industry_action(operation,request,pose,world,liquid_devices)
			return
		var definition: Dictionary = _definition(owner,int(request.usable_index))
		_collected = {}
		_spent = {}
		var category: StringName = StringName(str(definition.category))
		var writes_before: int = write_count_last
		source_diagnostic.clear()
		var beam := {}
		var reason: String = ""
		if operation == "alternate" and category == Catalog.CATEGORY_PROJECTILE:
			# A command to an already committed owned payload has no barrel
			# emission, launch charge or launch cooldown. Preserve U16/U17/U19's
			# original early-activation semantics, including a blocked muzzle.
			reason = _alternate(owner, definition, world) if str(pose.state) == "held" else "not_held"
		elif float(request.power) <= 0.0:
			reason = "zero_power"
		elif float(actor.cooldown) > 0.00001:
			reason = "cooldown"
		elif operation == "deploy":
			if category != Catalog.CATEGORY_OBJECT:
				reason = "not_processor"
			elif str(pose.state) not in ["fixed", "settled"]:
				reason = "not_settled"
			elif float(actor.charge) + 0.0001 < float(definition.cost):
				reason = "no-charge"
			else:
				reason = _accept_deployment(request, pose, definition, world)
		elif category == Catalog.CATEGORY_OBJECT:
			# Pickup/reattach belongs to the physical owner and must be nearby.
			# Never route the sampled runtime's distant logical retrieval here.
			reason = "physical_deploy_required"
		elif str(pose.state) != "held":
			reason = "not_held"
		elif not _source_clear(pose, world):
			reason = "source_blocked"
		elif float(actor.charge) + 0.0001 < float(definition.cost):
			reason = "no-charge"
		elif category == Catalog.CATEGORY_TOOL:
			if owner == runner: _begin_meter(definition)
			var power := float(request.power) * (0.35 if operation == "alternate" else 1.0)
			if owner == runner and frame.has("targets") and definition.operation in [&"line_cut",&"glass_cut"]:
				beam = _laser(pose,definition,power,world)
				reason = "applied" if write_count_last > writes_before else "blocked"
			else:
				reason = _apply_tool(owner, definition, Vector2(pose.direction).normalized(), power, world)
			if owner == runner:
				_meter = {}
				if reason == "blocked" and not _meter_error.is_empty(): reason = _meter_error
		else:
			var cargo: bool = definition.operation in [&"material_payload",&"staged_igniter"]
			var ammo := Heads.ammo(definition)
			var finite: bool = owner == runner and _resources.materials
			if finite and stock.get_amount(owner,ammo) < stock.units(ammo): reason = "empty_ammo"
			else:
				reason = _launch(owner, definition, Vector2(pose.direction).normalized(), float(request.power), world)
				if finite and reason == "launched":
					if cargo:
						stock.pack(owner,ammo,_projectiles[-1].entity_id,definition.radius)
					else:
						stock.withdraw(owner,ammo,1)
						_spent[ammo] = 1
		var accepted: bool = reason in ["applied", "launched", "deployed", "activated"]
		if reason in ["applied", "launched", "deployed"]:
			if owner != runner or _resources.charge:
				actor.charge = maxf(0.0, float(actor.charge) - float(definition.cost))
			actor.cooldown = float(definition.cooldown)
		actor.last_result = reason
		_actors[owner] = actor
		_store_receipt(request, accepted, true, reason, write_count_last - writes_before)
		if owner == runner:
			receipts[owner]["collected"] = _collected.duplicate()
			receipts[owner]["spent"] = _spent.duplicate()
			if not beam.is_empty(): receipts[owner]["beam"] = beam

	# Pressure cutters use first-solid contact along the native, corner-aware
	# trace. Advance only through cells the metered tool actually removed.
	# No actor hit is generated. The end point is for a short readback cue.
	func _laser(pose: Dictionary, definition: Dictionary, power: float, world: Object) -> Dictionary:
		var start: Vector2 = pose.muzzle
		var reach := float(definition.range) * lerpf(0.35,1.0,power)
		var end := start + Vector2(pose.direction).normalized() * reach
		var beam := {"start":start,"end":start,"material":0}
		var cursor := start
		for pulse: int in mini(definition.limit,ceili(reach*2.0)):
			var contact := _trace_contact(cursor,end,world)
			if not contact.get("hit",false):
				if contact.get("budget_refused",false) or contact.get("out_of_bounds",false):
					beam.end = Vector2(contact.get("previous",Vector2i(cursor.floor())))+Vector2(0.5,0.5)
				else: beam.end = end
				break
			var cell: Vector2i = contact.point
			beam.end = Vector2(cell)+Vector2(0.5,0.5)
			beam.material = contact.material
			if contact.body_id!=0 or contact.material==WALL: break
			if definition.operation==&"glass_cut" and contact.material not in GLASSES: break
			if not _write(cell,definition.replacement,world) or definition.replacement!=EMPTY: break
			cursor = cursor.lerp(end,contact.t)
		return beam

	func _store_receipt(request: Dictionary, accepted: bool, consumed: bool, reason: String, changed: int) -> void:
		var receipt: Dictionary = CyberPhysicalUsableRuntime.receipt(request, accepted, consumed, reason)
		var owner: int = int(receipt.actor_id)
		receipt.changed_cells = changed
		receipt["tick"] = _tick
		if reason == "source_blocked":
			receipt["source_diagnostic"] = source_diagnostic.duplicate(true)
		if owner >= 0 and owner < _actors.size():
			receipt.charge = float(_actors[owner].charge)
			receipt.cooldown = float(_actors[owner].cooldown)
			receipts[owner] = receipt
		else:
			last_error = reason

	func _accept_deployment(request: Dictionary, pose: Dictionary, definition: Dictionary, world: Object) -> String:
		var owner: int = int(request.actor_id)
		if _objects.size() >= _object_limit or _owned_object_count(owner) >= MAX_OBJECTS_PER_ACTOR:
			return "capacity"
		var key: String = _device_key(pose)
		for object: Dictionary in _objects:
			if str(object.physical_key) == key:
				return "already_deployed"
		var history: Dictionary = device_history.get(_history_key(pose), {})
		if not history.is_empty():
			if int(pose.equipment_epoch) <= int(history.equipment_epoch):
				return "retired_device"
			if (owner != runner or _resources.devices) and float(history.age) >= float(history.lifetime):
				return "exhausted_device"
			if (owner != runner or Stock.batch_limited(_resources,definition.id)) and int(history.stock) <= 0:
				return "exhausted_device"
		var published: Dictionary = {}
		for device: Dictionary in frame.devices:
			if _device_key(device) == key and int(device.body_id) == int(pose.body_id):
				published = device
				break
		if published.is_empty() or str(published.state) not in ["fixed", "settled", "deployed"]:
			return "device_missing"
		if _body_at(Vector2i(Vector2(pose.position).floor())) != int(pose.body_id):
			return "source_identity"
		var obj: Dictionary = {
			"entity_id": _allocate_id(), "owner": owner, "actor_id": owner,
			"usable_index": int(request.usable_index), "instance_id": str(request.instance_id),
			"equipment_epoch": int(request.equipment_epoch), "physical_key": key,
			"body_id": int(pose.body_id), "position": pose.position, "rotation": pose.rotation,
			"half_extents": pose.half_extents, "age": 0.0,
			"lifetime": float(definition.get("lifetime", 45.0)), "cooldown": 0.0,
			"stock": int(definition.get("stock", 16)), "cycles": 0,
			"status": "waiting", "color": definition.color,
		}
		for field: String in ["age", "stock", "cycles", "cooldown"]:
			if history.has(field):
				obj[field] = history[field]
		var seen_ports: Dictionary = {}
		for output: bool in [false, true]:
			for port: Vector2i in _object_ports(obj, output):
				if seen_ports.has(port) or not _inside_world(port) or _body_at(port) != 0:
					return "blocked_port"
				seen_ports[port] = true
		_objects.append(obj)
		_remember_device(obj)
		_add_effect(pose.position, definition.color, 3.0, "deploy")
		return "deployed"

	func _sync_devices() -> void:
		for index: int in range(_objects.size() - 1, -1, -1):
			var obj: Dictionary = _objects[index]
			var pose: Dictionary = {}
			for device: Dictionary in frame.devices:
				if _device_key(device) == str(obj.physical_key) and int(device.body_id) == int(obj.body_id) \
					and int(device.usable_index) == int(obj.usable_index):
					pose = device
					break
			if pose.is_empty() or str(pose.state) not in ["settled", "fixed", "deployed"]:
				_remember_device(obj)
				_objects.remove_at(index)
				continue
			obj.position = pose.position
			obj.rotation = pose.rotation
			obj.half_extents = pose.half_extents
			_objects[index] = obj

	# Finite recipe inputs represent a whole material slot. Reject partial
	# or overfilled Water before consuming *any* ingredient of the batch.
	func _input_problem(owner: int, point: Vector2i, material: int, world) -> String:
		if owner != runner or not _resources.materials or material != Stock.WATER: return ""
		if read_count_last >= _read_limit: return "capacity"
		read_count_last += 1
		var raw: Dictionary = world.inspect_pressure_cell(point)
		if raw.get("material",-1) != material or int(raw.get("state_a",0)) + int(raw.get("overfill",0)) != stock.water_unit:
			return "partial_water"
		return ""

	func _step_objects(dt: float, world) -> void:
		# Keep exhausted physical objects visible and inert until the body owner
		# picks up or retires them. This also forbids an old frame refilling stock.
		for index: int in range(_objects.size()):
			var obj: Dictionary = _objects[index]
			obj.age = float(obj.age) + dt
			obj.cooldown = maxf(0.0, float(obj.cooldown) - dt)
			var limited: bool = obj.owner != runner or Stock.batch_limited(_resources,Catalog.USABLE_IDS[obj.usable_index])
			if (obj.owner != runner or _resources.devices) and float(obj.age) >= float(obj.lifetime):
				obj.status = "expired"
			elif limited and int(obj.stock) <= 0:
				obj.status = "exhausted"
			elif _body_at(Vector2i(Vector2(obj.position).floor())) != int(obj.body_id):
				obj.status = "body_missing"
			elif float(obj.cooldown) <= 0.0:
				var definition: Dictionary = _definition(obj.owner,obj.usable_index)
				obj.status = _object_cycle(obj, definition, world)
				if str(obj.status) == "processed":
					if limited: obj.stock = int(obj.stock) - 1
					obj.cycles = int(obj.cycles) + 1
					obj.cooldown = float(definition.get("period",definition.cooldown))
			_objects[index] = obj
			_remember_device(obj)

	func _device_key(value: Dictionary) -> String:
		return "%d:%s:%d" % [int(value.actor_id), str(value.instance_id), int(value.equipment_epoch)]

	func _history_key(value: Dictionary) -> String:
		return "%d:%d" % [int(value.actor_id), int(value.usable_index)]

	func _remember_device(obj: Dictionary) -> void:
		var saved: Dictionary = {}
		for field: String in ["equipment_epoch", "stock", "age", "lifetime", "cycles", "cooldown"]:
			saved[field] = obj[field]
		device_history[_history_key(obj)] = saved

	func _projectile_muzzle(owner: int, _aim: Vector2) -> Vector2:
		return _centres[owner]

	func _object_ports(obj: Dictionary, output: bool) -> Array[Vector2i]:
		var center: Vector2 = obj.position
		var offset: float = ceilf(Vector2(obj.half_extents).x + 2.0) * (1.0 if output else -1.0)
		var angle: float = float(obj.rotation)
		return [Vector2i((center + Vector2(offset, -1).rotated(angle)).round()),
			Vector2i((center + Vector2(offset, 1).rotated(angle)).round())]

	func _body_at(point: Vector2i) -> int:
		if read_count_last >= _read_limit or active_world == null:
			refused_reads_last += 1
			return -1
		if not _inside_world(point):
			return -1
		read_count_last += 1
		return int(active_world.rigid_body_id_at(point.x, point.y))

	func _inside_world(point: Vector2i) -> bool:
		# The existing exclusive World owner supplies its accepted canvas bounds;
		# the sampled UsableRuntime keeps its separate 1024-square contract.
		return point.x >= 0 and point.y >= 0 and point.x < world_extent.x and point.y < world_extent.y

	func _source_clear(pose: Dictionary, world: Object) -> bool:
		var source: Vector2 = pose.position
		var target: Vector2 = pose.muzzle
		var source_id: int = int(pose.body_id)
		var owner: int = int(pose.actor_id)
		if source.distance_squared_to(target) > 64.0 * 64.0:
			return false
		var cell := Vector2i(source.floor())
		var finish := Vector2i(target.floor())
		var source_mask: int = _body_at(cell)
		source_diagnostic = {"source_cell": cell, "muzzle_cell": finish,
			"expected_body_id": source_id, "source_mask": source_mask}
		# Jointed parts can overlap at native cell resolution. Another own part's
		# mask is an allowed alias only inside the held source's exact oriented
		# footprint. This cannot exempt a separately occluding own limb.
		if source_mask != source_id and (int(body_owners.get(source_mask, -1)) != owner \
			or not _inside_source_footprint(cell, pose)):
			source_diagnostic["reason"] = "source_identity"
			return false
		var own_prefix: bool = true
		var ray: Vector2 = target - source
		var direction := Vector2i(signi(finish.x - cell.x), signi(finish.y - cell.y))
		var dx: float = 1.0 / absf(ray.x) if direction.x != 0 else INF
		var dy: float = 1.0 / absf(ray.y) if direction.y != 0 else INF
		var nx: float = (float(cell.x + 1) - source.x if direction.x > 0 else source.x - float(cell.x)) * dx if direction.x != 0 else INF
		var ny: float = (float(cell.y + 1) - source.y if direction.y > 0 else source.y - float(cell.y)) * dy if direction.y != 0 else INF
		for _sample: int in range(128):
			if cell == finish:
				var free: bool = _body_at(cell) == 0 and _read(cell, world) == EMPTY
				if not free:
					source_diagnostic["reason"] = "muzzle_occupied"
				return free
			if absf(nx - ny) < 0.000001:
				for side: Vector2i in [cell + Vector2i(direction.x, 0), cell + Vector2i(0, direction.y)]:
					if not _source_cell_clear(side, pose, own_prefix, world):
						return false
				cell += direction
				nx += dx
				ny += dy
			elif nx < ny:
				cell.x += direction.x
				nx += dx
			else:
				cell.y += direction.y
				ny += dy
			if not _source_cell_clear(cell, pose, own_prefix, world):
				return false
			if _body_at(cell) == 0:
				own_prefix = false
		return false

	func _inside_source_footprint(point: Vector2i, pose: Dictionary) -> bool:
		var local: Vector2 = (Vector2(point) + Vector2(0.5, 0.5) - Vector2(pose.position)).rotated(-float(pose.rotation))
		var half: Vector2 = pose.half_extents
		return absf(local.x) <= half.x and absf(local.y) <= half.y

	func _source_cell_clear(point: Vector2i, pose: Dictionary, own_prefix: bool, world: Object) -> bool:
		var body: int = _body_at(point)
		if body != 0:
			var own: bool = own_prefix and (body == int(pose.body_id) \
				or (int(body_owners.get(body, -1)) == int(pose.actor_id) and _inside_source_footprint(point, pose)))
			if not own:
				source_diagnostic.merge({"reason": "body_occlusion", "blocked_cell": point, "blocked_body_id": body}, true)
			return own
		var material: int = _read(point, world)
		if material != EMPTY:
			source_diagnostic.merge({"reason": "material_occlusion", "blocked_cell": point, "blocked_material": material}, true)
		return material == EMPTY

	func _inside_any_actor(point: Vector2) -> bool:
		return _body_at(Vector2i(point.floor())) != 0

	func _inside_foreign_actor(point: Vector2, owner: int) -> int:
		var body: int = _body_at(Vector2i(point.floor()))
		var target: int = int(body_owners.get(body, -1))
		return target if target != owner else -1

	func _first_actor_segment_hit(_start: Vector2, _finish: Vector2, _owner: int) -> int:
		# Native composed collision determines the first contact, including walls
		# in front of actors and empty space between articulated parts.
		return -1

	func _trace_contact(start: Vector2, finish: Vector2, world) -> Dictionary:
		var result: Dictionary = super._trace_contact(start, finish, world)
		if bool(result.get("hit", false)):
			result["body_id"] = _body_at(result.point)
		return result

	func _impact_projectile(index: int, projectile: Dictionary, definition: Dictionary, contact: Dictionary, world) -> bool:
		var body: int = int(contact.get("body_id", 0))
		var target: int = int(body_owners.get(body, -1))
		if body > 0 and target >= 0 and target != int(projectile.owner):
			var count := _hits_last.size()
			_record_hit(projectile, target)
			if _hits_last.size() > count:
				_hits_last[-1]["target_body_id"] = body
				if projectile.owner == runner: _hits_last[-1]["damage"] = definition.get("damage",0)
				if runner>=0 and (projectile.owner==runner or target==runner or frame.has("targets")):
					_hits_last[-1]["direction"] = Vector2(projectile.velocity).normalized()
					_hits_last[-1]["target_generation"] = _target_generations.get(target,-1)
					if _contacts.has(target) or _contacts.size()<MAX_HITS: _contacts[target] = _hits_last[-1]
			if not frame.has("targets") or definition.operation not in [&"material_payload",&"staged_igniter"]:
				_projectiles.remove_at(index)
				return false
			# Emit on the incident face as well as recording the physical hit.
			# The same cargo reservation, empty-cell check and stock meter as
			# a terrain impact apply. Never overwrite a body to make room.
			contact.point = contact.previous
		if projectile.owner == runner:
			_begin_meter(definition)
			if _resources.materials and definition.operation in [&"material_payload",&"staged_igniter"]:
				_meter_end = write_count_last + stock.unpack(projectile.entity_id)
		var retained := super._impact_projectile(index, projectile, definition, contact, world)
		_meter = {}
		return retained

	func _begin_meter(definition: Dictionary) -> void:
		_meter = definition
		_meter_error = ""
		_meter_end = write_count_last + int(definition.get("limit",128))

	func _write_read_cost() -> int:
		return 3

	func _write(point: Vector2i, material: int, world) -> bool:
		if write_count_last >= _write_limit or read_count_last + _write_read_cost() > _read_limit \
			or not _inside_world(point):
			refused_writes_last += 1
			return false
		if _body_at(point) != 0:
			return false
		var before: int = _read(point, world)
		if before == -2 or before == material or before == WALL:
			return false
		var collect := 0
		var spend := 0
		if not _meter.is_empty():
			if write_count_last >= _meter_end: return false
			if _meter.get("filter",0) > 0 and before != _meter.filter: return false
			if material == EMPTY and _meter.get("collect",0) == 1:
				collect = 1
				if before == Stock.WATER or Stock.FRESH_A.has(before) or before in Stock.ABSORBENT:
					if read_count_last + 2 > _read_limit: return false
					read_count_last += 1
					var native: Dictionary = world.inspect_pressure_cell(point)
					if native.get("material",-1) != before: return false
					if before == Stock.WATER:
						collect = int(native.get("state_a",0)) + int(native.get("overfill",0))
					elif before in Stock.ABSORBENT:
						if (int(native.get("state_a",0)) & 255) != 0:
							_meter_error = "damp_powder"
							return false
					elif native.get("state_a",-1) != Stock.FRESH_A[before]:
						_meter_error = "used_living_cell"
						return false
				if collect <= 0 or stock.room(runner,before) < collect:
					_meter_error = "bin_full" if Stock.MATERIALS.has(before) else "unsupported_material"
					return false
			elif material != EMPTY and _resources.materials:
				spend = stock.units(material)
				if stock.get_amount(runner,material) < spend:
					_meter_error = "empty_bin"
					return false
		world.emit_disc(point.x, point.y, 0, material)
		if _read(point, world) != material:
			return false
		if collect > 0:
			stock.deposit(runner,before,collect)
			_collected[before] = int(_collected.get(before,0)) + collect
		if spend > 0:
			stock.withdraw(runner,material,spend)
			_spent[material] = int(_spent.get(material,0)) + spend
		write_count_last += 1
		if before != EMPTY:
			sink_slots_last += 1
		if material != EMPTY:
			source_slots_last += 1
		return true

	func physical_snapshot() -> Dictionary:
		var actors: Array = []
		for pose: Dictionary in frame.get("actors", []):
			var actor: Dictionary = _actors[int(pose.actor_id)].duplicate(true)
			for key: String in CyberPhysicalUsableRuntime.IDENTITY_KEYS:
				actor[key] = frame.get(key) if key in ["run_id", "epoch"] else pose.get(key)
			actor["state"] = pose.state
			var definition := _definition(pose.actor_id,int(pose.usable_index))
			actor["ready"] = not bool(frame.get("suspended", true)) and bool(pose.active) \
				and str(pose.state) == "held" and int(pose.usable_index) >= 0 and float(actor.cooldown) <= 0.00001 \
				and float(actor.charge) >= float(definition.get("cost", 0.0))
			if actor.ready and pose.actor_id == runner and _resources.materials:
				var ammo := Heads.ammo(definition)
				if ammo > 0: actor.ready = stock.get_amount(runner,ammo) >= stock.units(ammo)
			actors.append(actor)
		var result: Dictionary = super._snapshot_with_actors(actors)
		result.actors = actors
		result.actor_count = actors.size()
		result["epoch"] = epoch
		result["run_id"] = run_id
		result["frame_tick"] = int(frame.get("tick", -1))
		result["suspended"] = bool(frame.get("suspended", true))
		result["receipts"] = receipts.values().duplicate(true)
		result["last_error"] = last_error
		result["physical"] = true
		if machines != null:
			result["machines"] = machines.snapshot()
			if frame.has("targets") and runner>=0: result["pressure"] = _pressure.duplicate(true)
			if not _contacts.is_empty(): result["contacts"] = _contacts.values().duplicate(true)
		return result


func _init() -> void:
	reset()


func reset(epoch: int = -1) -> void:
	_engine.reset_physical(epoch)


func step(delta: float, world: Object, frame: Dictionary, requests: Array = [],
		extent: Vector2i = Vector2i(1024,1024)) -> Dictionary:
	_engine.advance_physical(delta, world, frame, requests, extent)
	return snapshot()


func advance(delta: float, world: Object, frame: Dictionary, requests: Array = [],
		extent: Vector2i = Vector2i(1024,1024), liquid_devices = null, joined: bool = false) -> String:
	# The worker publishes its detached snapshot at the completed-image boundary.
	# Advancing there must not construct a second snapshot whose return is unused.
	_engine.advance_physical(delta, world, frame, requests, extent, liquid_devices, joined)
	return _engine.last_error


func snapshot() -> Dictionary:
	return _engine.physical_snapshot()


static func actor_row(frame: Dictionary, actor_id: int) -> Dictionary:
	for row: Variant in frame.get("actors", []):
		if row is Dictionary and row.get("actor_id") is int and int(row.actor_id) == actor_id:
			return row
	return {}


static func frame_error(frame: Dictionary) -> String:
	if not _allowed_keys(frame, ["version","run_id","epoch","tick","suspended","actors","devices","targets","probes"]):
		return "frame_fields"
	if frame.get("version") != 1 or not frame.get("epoch") is int or int(frame.epoch) <= 0 \
		or not frame.get("tick") is int or int(frame.tick) < 0:
		return "frame_identity"
	if not frame.get("run_id") is String or str(frame.run_id).is_empty() or str(frame.run_id).length() > 128:
		return "run_id"
	if not frame.get("suspended") is bool or not frame.get("actors") is Array \
		or frame.actors.size() > MAX_ACTORS or not frame.get("devices") is Array \
		or frame.devices.size() > MAX_DEVICES:
		return "frame_capacity"
	if frame.has("probes"):
		if not frame.has("targets") or not frame.probes is Array or frame.probes.size()>32:
			return "probe_capacity"
		for point: Variant in frame.probes:
			if not point is Vector2i or point.x<0 or point.y<0 or point.x>=8192 or point.y>=8192:
				return "probe_extent"
	var seen_actors: Dictionary = {}
	var has_industry := false
	var seen_bodies: Dictionary = {}
	for row: Variant in frame.actors:
		if not row is Dictionary:
			return "actor_type"
		if not _allowed_keys(row, ["actor_id", "generation", "equipment_epoch", "instance_id", "usable_index",
			"state", "body_id", "position", "rotation", "half_extents", "muzzle", "direction", "owner_origin",
			"active", "lease_deadline", "parts", "rack", "industry", "machine_kind"]) or not row.get("rack", false) is bool:
			return "actor_fields"
		if row.has("machine_kind") and (not row.get("rack",false) or not row.machine_kind is String or row.machine_kind not in Layout.KINDS):
			return "machine_kind"
		if row.has("machine_kind"):
			if has_industry: return "industry_owner"
			has_industry = true
		if row.has("industry"):
			var start: Variant = row.industry
			if not row.has("machine_kind") or not start is Dictionary or start.size()!=2 \
					or not Heads.problem(start.get("tools")).is_empty() \
					or not Layout.problem(start.get("machines"),Vector2i(8192,8192)).is_empty():
				return "industry"
		for key: String in ["actor_id", "generation", "equipment_epoch", "usable_index", "body_id", "lease_deadline"]:
			if not row.get(key) is int:
				return "actor_identity"
		if row.actor_id < 0 or row.actor_id >= MAX_ACTORS or seen_actors.has(row.actor_id) \
			or row.usable_index < -1 or row.usable_index >= Catalog.count() \
			or row.body_id < 0 or row.body_id > CyberRigidBodyCoupling.MAX_BODIES or row.generation < 0 \
			or row.equipment_epoch < 0 or not row.get("instance_id") is String or str(row.instance_id).is_empty():
			return "actor_identity"
		seen_actors[row.actor_id] = true
		if not row.get("active") is bool or not row.get("state") is String:
			return "actor_state"
		for key: String in ["position", "muzzle", "direction", "owner_origin", "half_extents"]:
			if not row.get(key) is Vector2 or not Vector2(row[key]).is_finite():
				return "actor_pose"
		if not _finite_number(row.get("rotation")) or not row.get("parts") is Array or row.parts.size() > 8:
			return "actor_parts"
		var owned_parts: Dictionary = {}
		for part: Variant in row.parts:
			if not part is Dictionary or not part.get("body_id") is int or part.body_id < 1 or part.body_id > CyberRigidBodyCoupling.MAX_BODIES \
				or not part.get("position") is Vector2 or not Vector2(part.position).is_finite() \
				or not part.get("half_extents") is Vector2 or not Vector2(part.half_extents).is_finite() \
				or not _finite_number(part.get("rotation")):
				return "part_identity"
			if not _allowed_keys(part, ["body_id", "position", "rotation", "half_extents"]):
				return "part_fields"
			if owned_parts.has(part.body_id) or Vector2(part.half_extents).x <= 0.0 or Vector2(part.half_extents).y <= 0.0:
				return "part_identity"
			owned_parts[part.body_id] = part
			if seen_bodies.has(part.body_id) and int(seen_bodies[part.body_id]) != int(row.actor_id):
				return "duplicate_body_owner"
			seen_bodies[part.body_id] = row.actor_id
		if row.has("machine_kind") and row.body_id <= 0: return "industry_mount"
		if row.body_id > 0:
			if not owned_parts.has(row.body_id):
				return "mount_part"
			var mount: Dictionary = owned_parts[row.body_id]
			if not Vector2(row.position).is_equal_approx(mount.position) \
				or not Vector2(row.half_extents).is_equal_approx(mount.half_extents) \
				or not is_equal_approx(float(row.rotation), float(mount.rotation)):
				return "mount_pose"
			if seen_bodies.has(row.body_id) and int(seen_bodies[row.body_id]) != int(row.actor_id):
				return "duplicate_body_owner"
			seen_bodies[row.body_id] = row.actor_id
	if frame.has("targets"):
		if not frame.targets is Array or frame.targets.size()+seen_actors.size()>MAX_ACTORS: return "target_capacity"
		for row: Variant in frame.targets:
			if not row is Dictionary or row.size()!=4 or not row.has_all(["actor_id","generation","first_proxy","count"]):
				return "target_fields"
			for key: String in ["actor_id","generation","first_proxy","count"]:
				if not row[key] is int: return "target_identity"
			if row.actor_id<0 or row.actor_id>=MAX_ACTORS or seen_actors.has(row.actor_id) or row.generation<0 \
					or row.first_proxy<1 or row.count<1 or row.first_proxy>CyberRigidBodyCoupling.MAX_BODIES \
					or row.count>CyberRigidBodyCoupling.MAX_BODIES-row.first_proxy+1:
				return "target_identity"
			seen_actors[row.actor_id] = true
			for proxy: int in range(row.first_proxy,row.first_proxy+row.count):
				if seen_bodies.has(proxy): return "duplicate_body_owner"
				seen_bodies[proxy] = row.actor_id
	var seen_devices: Dictionary = {}
	for device: Variant in frame.devices:
		if not device is Dictionary:
			return "device_type"
		if not _allowed_keys(device, ["instance_id", "actor_id", "equipment_epoch", "usable_index", "body_id",
			"position", "rotation", "half_extents", "state"]):
			return "device_fields"
		for key: String in ["actor_id", "equipment_epoch", "usable_index", "body_id"]:
			if not device.get(key) is int:
				return "device_identity"
		if device.actor_id < 0 or device.actor_id >= MAX_ACTORS or device.body_id < 1 or device.body_id > CyberRigidBodyCoupling.MAX_BODIES \
			or device.usable_index < 22 or device.usable_index >= Catalog.count() \
			or not device.get("instance_id") is String or str(device.instance_id).is_empty() \
			or device.equipment_epoch < 0 or seen_devices.has(device.body_id):
			return "device_identity"
		if seen_bodies.has(device.body_id) and int(seen_bodies[device.body_id]) != int(device.actor_id):
			return "duplicate_body_owner"
		seen_devices[device.body_id] = true
		if not device.get("position") is Vector2 or not Vector2(device.position).is_finite() \
			or not device.get("half_extents") is Vector2 or not Vector2(device.half_extents).is_finite() \
			or not _finite_number(device.get("rotation")) or not device.get("state") is String:
			return "device_pose"
		var owner: Dictionary = actor_row(frame, int(device.actor_id))
		if owner.is_empty():
			return "device_owner"
		for key: String in ["instance_id", "equipment_epoch", "usable_index", "body_id", "state"]:
			if device.get(key) != owner.get(key):
				return "device_owner"
		if not Vector2(device.position).is_equal_approx(owner.position) \
			or not Vector2(device.half_extents).is_equal_approx(owner.half_extents) \
			or not is_equal_approx(float(device.rotation), float(owner.rotation)) \
			or Vector2(device.half_extents).x <= 0.0 or Vector2(device.half_extents).y <= 0.0:
			return "device_pose"
	return ""


# The frame has already passed frame_error. No request may displace an
# outstanding use, even when it has been extracted from the worker mailbox.
static func batch_error(requests: Array, frame: Dictionary, inflight: Dictionary = {}) -> String:
	if requests.size() > MAX_REQUESTS: return "batch_capacity"
	var owners := {}
	for request: Variant in requests:
		if not request is Dictionary: return "request_type"
		var reason := request_error(request, frame)
		if not reason.is_empty(): return reason
		if owners.has(request.actor_id) or inflight.has(request.actor_id): return "actor_inflight"
		owners[request.actor_id] = true
	return ""


static func request_error(request: Dictionary, frame: Dictionary) -> String:
	if request.size() != REQUEST_KEYS.size():
		return "request_fields"
	for key: Variant in request:
		if str(key) not in REQUEST_KEYS:
			return "request_fields"
	for key: String in ["version", "epoch", "actor_id", "generation", "equipment_epoch", "usable_index", "body_id", "sequence"]:
		if not request.get(key) is int:
			return "request_integer"
	if request.version != 1 or request.epoch != frame.get("epoch") or request.run_id != frame.get("run_id"):
		return "epoch"
	var row: Dictionary = actor_row(frame, int(request.actor_id))
	if row.is_empty():
		return "actor_id"
	for key: String in IDENTITY_KEYS:
		if key not in ["run_id", "epoch"] and request.get(key) != row.get(key):
			return key
	if int(request.sequence) < 0 or not request.get("request_id") is String or str(request.request_id).is_empty():
		return "sequence"
	var interaction: bool = (request.operation == "interact" and row.get("rack", false)) \
		or (request.operation in INDUSTRY_KEYS and row.has("machine_kind"))
	if (int(request.usable_index) < 0 and not interaction) or int(request.body_id) < 1 or not request.get("instance_id") is String or str(request.instance_id).is_empty():
		return "not_equipped"
	if not _finite_number(request.get("power")) or float(request.power) < 0.0 or float(request.power) > 1.0:
		return "power"
	if not request.get("operation") is String or (str(request.operation) not in ["use", "alternate", "deploy"] and not interaction):
		return "operation"
	if bool(frame.get("suspended", true)) or not bool(row.active) or int(frame.tick) >= int(row.lease_deadline):
		return "lease_or_cancel"
	if Vector2(row.direction).length_squared() < 0.000001 \
		or Vector2(row.half_extents).x <= 0.0 or Vector2(row.half_extents).y <= 0.0:
		return "mount_pose"
	return ""


static func _runner_error(old: Dictionary, row: Dictionary) -> String:
	if not row.has("machine_kind"): return "industry_missing"
	if row.instance_id != old.instance_id: return "instance_id"
	if row.body_id != old.body_id: return "industry_mount"
	if row.generation < old.generation or row.equipment_epoch < old.equipment_epoch: return "stale_generation"
	if row.equipment_epoch == old.equipment_epoch and row.usable_index != old.usable_index: return "stale_selection"
	return ""


static func frame_transition_error(previous: Dictionary, current: Dictionary) -> String:
	if previous.get("epoch") != current.get("epoch") or previous.get("run_id") != current.get("run_id"):
		return "epoch"
	if int(current.get("tick", -1)) < int(previous.get("tick", -1)):
		return "frame_tick"
	for row: Dictionary in current.get("actors", []):
		var old: Dictionary = actor_row(previous, int(row.actor_id))
		if old.is_empty():
			continue
		if old.has("machine_kind"):
			var issue := _runner_error(old,row)
			if not issue.is_empty(): return issue
		if int(row.generation) < int(old.generation) or int(row.equipment_epoch) < int(old.equipment_epoch):
			return "stale_generation"
		if row.instance_id != old.instance_id:
			return "instance_id"
	return ""


static func _finite_number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))


static func _allowed_keys(value: Dictionary, keys: Array[String]) -> bool:
	if value.size() > keys.size():
		return false
	for key: Variant in value:
		if not (key is String or key is StringName) or str(key) not in keys:
			return false
	return true


static func receipt(request: Dictionary, accepted: bool, consumed: bool, reason: String) -> Dictionary:
	var result: Dictionary = {}
	for key: String in REQUEST_KEYS:
		var value: Variant = request.get(key)
		# Invalid diagnostic packets must not leak a caller-owned object through
		# a refusal snapshot. All valid request fields are scalar values.
		result[key] = value if value is String or value is int or value is bool \
			or (value is float and is_finite(float(value))) else null
	result["actor_id"] = int(request.actor_id) if request.get("actor_id") is int else -1
	result["accepted"] = accepted
	result["consumed"] = consumed
	result["reason"] = reason
	result["changed_cells"] = 0
	result["charge"] = 0.0
	result["cooldown"] = 0.0
	return result
