extends "res://scripts/pixeltanks/pixeltanks_runtime.gd"

const LabEquipment = preload("res://scripts/machinery_lab/equipment.gd")
# Match the existing Workbench session counter: a scalar on the main loop
# survives scene replacement without a static variable retaining this script
# and its inherited/preloaded physics resources through engine shutdown.
const GENERATION_META: StringName = &"_cybersand_machinery_world_generation_v1"
var machinery_generation: int = 0

func _allocate_world_generation() -> int:
	# Only reached after the existing main-thread scene admission/restore has
	# succeeded. Keep the original allocation order and introduce no new refusal
	# after transactional adoption: only the lifetime of the scalar owner changes.
	var owner: MainLoop = Engine.get_main_loop()
	var generation: int = int(owner.get_meta(GENERATION_META, 1))
	owner.set_meta(GENERATION_META, generation + 1)
	return generation

func _create_equipment() -> Node2D:
	return LabEquipment.new()

func _create_continuation_candidate() -> Node:
	return get_script().new()

func configure(value: Dictionary) -> bool:
	if not super.configure(value): return false
	machinery_generation = _allocate_world_generation()
	for member: Dictionary in fleet:
		member.equipment.set_world_generation(machinery_generation)
		if member.equipment.bind_terrain(terrain) != OK: return _refuse("Machinery terrain contract refused.")
	return true

func step(input: Dictionary = {}, manual: bool = false) -> Dictionary:
	# Every retained or reconstructed equipment owner has its own World epoch.
	# The inherited transaction remains the only native/physics step owner.
	for member: Dictionary in fleet:
		member.equipment.set_world_generation(machinery_generation)
	return super.step(input, manual)

func _finish_material_receipts() -> bool:
	for member: Dictionary in fleet:
		if not str(member.equipment.fault).is_empty(): return false
		if not member.equipment.finish_material_observation(): return false
	return true

func _advance_equipment(apparatus: Node2D, controls: Dictionary, delta: float) -> void:
	# An earlier member can claim or release a load during this same transaction.
	# Refresh before the next equipment owner can apply a tether impulse.
	_refresh_grapple_targets()
	super._advance_equipment(apparatus, controls, delta)

func _construct_member(definition: Dictionary, position: Vector2, id: int) -> Dictionary:
	var member: Dictionary = super._construct_member(definition, position, id)
	if member.is_empty(): return member
	member.equipment.set_world_generation(machinery_generation)
	if member.equipment.bind_terrain(terrain) != OK:
		member.equipment.free()
		member.vehicle.free()
		return {}
	return member

func _refresh_grapple_targets() -> void:
	super._refresh_grapple_targets()
	var loose: Array[RigidBody2D] = objects.bodies() if is_instance_valid(objects) else []
	for owner: Dictionary in fleet:
		var connected: Array[RigidBody2D] = owner.vehicle.assembly_bodies()
		for body: RigidBody2D in owner.vehicle.bodies():
			if body not in connected: loose.append(body)
	for member: Dictionary in fleet:
		var targets: Array[RigidBody2D] = loose.duplicate()
		for other: Dictionary in fleet:
			if other.id == member.id: continue
			targets.append(other.vehicle.chassis_body())
			for held: RigidBody2D in other.equipment.attached_payload_bodies(): targets.erase(held)
		if not member.equipment.set_winch_targets(targets, machinery_generation):
			# The bounded admission API preserves its prior set on refusal. A host
			# refresh must instead withdraw that authority: ownership may have
			# changed since the previous accepted list (including a held payload).
			member.equipment.detach_tether("target_refresh_refused")
			var withdrawn: Array[RigidBody2D] = []
			member.equipment.set_winch_targets(withdrawn, machinery_generation)

func _cargo_consistent() -> bool:
	if not super._cargo_consistent(): return false
	# Parent restore invokes this while the new owner is still private. Bind
	# observers to the imported native generation before transactional adoption.
	for member: Dictionary in fleet:
		if member.equipment.bind_terrain(terrain) != OK: return false
	return true

func restore_state(state: Dictionary) -> bool:
	if not super.restore_state(state): return false
	machinery_generation = _allocate_world_generation()
	for member: Dictionary in fleet:
		member.equipment.set_world_generation(machinery_generation)
	return true
