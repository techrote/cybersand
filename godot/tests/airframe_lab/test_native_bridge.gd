extends SceneTree
var assertions := 0
var failures: Array[String] = []
var rows: Array = []
const SCENARIOS := ["intact", "puncture", "leading_edge", "trailing_edge", "large_hole", "wingtip", "partial_sever", "spar_failure", "linkage_loss", "control_loss", "wing_root", "tail_loss", "engine_loss", "payload_loss", "catastrophic"]

func _initialize() -> void:
	_run.call_deferred()

func _expect(value: bool, message: String) -> void:
	assertions += 1
	if not value:
		failures.append(message)
		push_error("AIRFRAME_BRIDGE: " + message)

func _run() -> void:
	_expect(ClassDB.class_exists(&"CyberAirframeLab"), "actual isolated native class registered")
	if ClassDB.class_exists(&"CyberAirframeLab"):
		for fixture: int in range(4):
			for scenario: String in SCENARIOS:
				_case(fixture, scenario)
		_reservation()
	print("AIRFRAME_NATIVE_BRIDGE_RESULT=" + JSON.stringify({"passed": failures.is_empty(), "assertions": assertions,
		"failures": failures, "scenarios": rows, "actual_server": PhysicsServer2D.get_class(),
		"scope": "native adapter, exact rectangle coverage, JSON reconstruction and reservation refusal"}))
	quit(0 if failures.is_empty() else 1)

func _case(fixture: int, scenario: String) -> void:
	var owner: RefCounted = ClassDB.instantiate(&"CyberAirframeLab")
	_expect(owner.configure(fixture).accepted, "fixture configures")
	var initial: Dictionary = owner.snapshot()
	var copy: Dictionary = owner.snapshot()
	copy.cells[0].strength = 333
	_expect(owner.snapshot().signature == initial.signature, "snapshot never mutates native authority")
	var damage: Dictionary = owner.damage_scenario(scenario)
	if fixture == 1 and scenario == "engine_loss":
		_expect(not damage.accepted and owner.snapshot().signature == initial.signature, "unpowered glider refuses absent engine")
		return
	_expect(damage.accepted, "scenario accepted: %d / %s" % [fixture, scenario])
	var state: Dictionary = owner.snapshot()
	var aero: Dictionary = owner.aerodynamic_state()
	_expect(state.accepted and aero.accepted, "native derived states exist")
	_expect(int(state.ledger.cell_error) == 0 and absf(float(state.ledger.mass_error)) < 0.000001, "material accounting balances")

	var covered: Dictionary = {}
	for rect: Rect2i in state.rectangles:
		for y: int in range(rect.position.y, rect.end.y):
			for x: int in range(rect.position.x, rect.end.x):
				var index := y * int(state.width) + x
				_expect(not covered.has(index), "colliders never overlap one material cell")
				covered[index] = true
	for cell: Dictionary in state.cells:
		_expect(covered.has(int(cell.index)) == (int(cell.custody) == 1), "exact colliders preserve holes and custody")
	var force: Dictionary = owner.forces(1.0, 0.4)
	_expect(force.accepted and Vector2(force.force).is_finite() and is_finite(float(force.torque)), "finite bounded native force")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(owner.save_state()))
	var restored: RefCounted = ClassDB.instantiate(&"CyberAirframeLab")
	_expect(restored.restore_state(saved).accepted, "JSON reconstruction accepts application values")
	_expect(restored.snapshot().signature == state.signature, "JSON reconstructs exact native material signature")
	var malformed := saved.duplicate(true)
	malformed.cells[0][0] = 0.5
	_expect(not restored.restore_state(malformed).accepted, "fractional native strength refuses before narrowing")
	_expect(restored.snapshot().signature == state.signature, "refused reconstruction is atomic")
	_expect(not owner.forces(-1.0, 0.0).accepted and not owner.forces(NAN, 0.0).accepted, "invalid dynamic pressure refuses")
	rows.append({"fixture": fixture, "scenario": scenario, "cells": state.properties.cells,
		"left_area": aero.left_effective_area, "right_area": aero.right_effective_area,
		"mass": state.properties.mass, "components": state.components.size(), "rectangles": state.rectangles.size()})

func _reservation() -> void:
	var owner: RefCounted = ClassDB.instantiate(&"CyberAirframeLab")
	_expect(owner.configure(0).accepted and owner.damage_scenario("wing_root").accepted, "breakup specimen exists")
	var plan: Dictionary = owner.prepare_breakup(false)
	_expect(plan.accepted and int(plan.required_bodies) > 0, "large coherent detached piece can be promoted")
	var signature: String = owner.snapshot().signature
	var rejected: Dictionary = owner.commit_breakup(plan.generation, plan.required_bodies, plan.required_rectangles, plan.required_debris, false)
	_expect(not rejected.accepted and owner.snapshot().signature == signature, "unready reservation never transfers custody")
	var committed: Dictionary = owner.commit_breakup(plan.generation, plan.required_bodies, plan.required_rectangles, plan.required_debris, true)
	_expect(committed.accepted and committed.created_fragments.size() == plan.required_bodies, "ready reservation transfers exactly admitted bodies")
	for fragment: Dictionary in owner.snapshot().fragments:
		_expect(fragment.coherent and int(fragment.components) == 1, "promoted fragment is one connected piece")
	_expect(owner.repair_fragments().accepted, "coherent fragment integrity pass is idempotent")
	var saved: Dictionary = owner.save_state()
	var restored: RefCounted = ClassDB.instantiate(&"CyberAirframeLab")
	_expect(restored.restore_state(JSON.parse_string(JSON.stringify(saved))).accepted, "detached-section material state reconstructs")
	_expect(restored.snapshot().signature == owner.snapshot().signature, "detached state signature is preserved")
	_expect(not owner.commit_breakup(plan.generation, 8, 128, 4096, true).accepted, "consumed plan cannot be replayed")
