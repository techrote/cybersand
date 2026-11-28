"""Fail-closed adapter for physical-step, native-tick, material and input evidence.

This is deliberately separate from the frozen PUBPRES reducers. It does not
create completion credits or repair a legacy receipt. The modern P/C packet
needs explicit ``measurement_material`` evidence from a copied snapshot, and
every physical completion needs explicit execution timing/provenance. Receipts
from the current observer that lack those fields are refused until its
measurement-only GDScript tap supplies them.
"""
from __future__ import annotations

import math
import struct
from bisect import bisect_left, bisect_right
from collections import defaultdict
from typing import Any, Mapping, Sequence


SCHEMA = "pubpres-measurement-observer-v2"
CAPABILITIES = (
    "physics_world_generation",
    "last_native_tick_completed_usec",
    "physics_handoff_usec",
    "last_native_tick_world_generation",
    "last_native_tick_body_sample",
)
_MATERIAL_KEYS = {
    "publication_present",
    "render_world_generation",
    "render_snapshot_serial",
    "render_payload_bytes",
    "render_patch_count",
    "render_channels",
    "render_full_refresh",
}
_EXECUTION_KEYS = {
    "kind",
    "execution_id",
    "start_usec",
    "completed_usec",
    "completed_clock",
    "end_usec",
    "process_frame",
    "physics_frame",
}


class EvidenceError(ValueError):
    """Raised when the trace cannot prove a registered observation."""


def _need(condition: bool, message: str) -> None:
    if not condition:
        raise EvidenceError(message)


def _int(value: Any, minimum: int | None = None) -> bool:
    return type(value) is int and (minimum is None or value >= minimum)


def _number(value: Any) -> bool:
    return type(value) in (int, float) and math.isfinite(float(value))


def _vector(value: Any) -> bool:
    return (isinstance(value, list) and len(value) == 2
            and all(_number(part) for part in value))


def _same_float32(left: Sequence[float], right: Sequence[float]) -> bool:
    return (len(left) == len(right) == 2
            and all(struct.pack("!f", float(a)) == struct.pack("!f", float(b))
                    for a, b in zip(left, right)))


def _event_map(events: Sequence[Mapping[str, Any]], kind: str, key: str) -> dict[int, Mapping[str, Any]]:
    rows = [row for row in events if row.get("event") == kind]
    result: dict[int, Mapping[str, Any]] = {}
    for row in rows:
        identity = row.get(key)
        _need(_int(identity, 1), f"{kind} has no valid {key}")
        _need(identity not in result, f"duplicate {kind} identity")
        result[identity] = row
    return result


def _validate_material(row: Mapping[str, Any], source_role: str,
                       capabilities: Mapping[str, bool], world: int) -> str:
    owner_field = "physics_world_generation" if capabilities["physics_world_generation"] else "render_world_generation"
    _need(row.get("world_generation_field") == owner_field,
          "physical owner-generation source differs from registered source capability")
    _need(_int(row.get("world_generation"), 1), "physical owner generation is missing")
    if owner_field == "render_world_generation":
        # Accepted main uses the legacy render-generation owner contract.
        # Its render identity cannot be absent without invalidating ownership.
        render_world = row.get("render_world_generation")
        _need(_int(render_world, 1) and render_world == world,
              "legacy render-generation owner is absent or foreign")
        _need(source_role == "M", "modern source lacks physical-generation capability")
        return "legacy-render-owner"

    _need(source_role in ("P", "C"), "modern physical-generation capability used by an unregistered role")
    evidence = row.get("measurement_material")
    _need(isinstance(evidence, dict) and set(evidence) == _MATERIAL_KEYS,
          "explicit material-publication evidence missing or malformed")
    _need(type(evidence["publication_present"]) is bool
          and _int(evidence["render_snapshot_serial"], 0)
          and _int(evidence["render_payload_bytes"], 0)
          and _int(evidence["render_patch_count"], 0)
          and _int(evidence["render_channels"], 0)
          and type(evidence["render_full_refresh"]) is bool,
          "material-publication evidence has invalid types")
    render_world = evidence["render_world_generation"]
    _need(render_world == row.get("render_world_generation"),
          "material evidence disagrees with copied packet generation")
    # The original P packet is a new snapshot with the class default zero.
    # C explicitly writes -1. Both retain the default channel count of one.
    absent_world = 0 if source_role == "P" else -1
    _need(_int(render_world) and (render_world == absent_world or render_world >= 1), "invalid render-world generation")

    if evidence["publication_present"]:
        _need(_int(render_world, 1) and render_world == world,
              "published material belongs to another or absent World")
        _need(evidence["render_snapshot_serial"] > 0 and evidence["render_channels"] > 0,
              "published material lacks a real retained render identity")
        return "present"

    # -1 alone is not proof of absence. Require a mutually consistent empty
    # render identity and zero payload metadata copied from the same snapshot.
    _need(render_world == absent_world and evidence["render_snapshot_serial"] == 0
          and evidence["render_payload_bytes"] == 0 and evidence["render_patch_count"] == 0
          and evidence["render_channels"] == 1 and evidence["render_full_refresh"] is False,
          "material absence lacks a complete empty-publication witness")
    return "absent"


def _callback_identity(row: Mapping[str, Any]) -> tuple[int, int, int, int]:
    return (int(row["callback_id"]), int(row["start_usec"]),
            int(row["process_frame"]), int(row["physics_frame"]))


def _validate_ticket_bindings(service, callbacks, held_services, commands):
    origin, executed = service.get("origin_ticket_identity"), service.get("executed_ticket_identity")
    bindings = service.get("ticket_bindings")
    if bindings is None:
        _need(isinstance(origin, dict) and origin and origin == executed,
              "held-service ticket identity was refreshed, reused or not retained")
        return executed
    _need(isinstance(bindings, list) and 1 <= len(bindings) <= 32,
          "held ticket binding history missing or exceeds capacity")
    original_commands = service.get("origin_ticket_commands")
    _need(isinstance(original_commands,list) and original_commands
          and original_commands == service.get("executed_ticket_commands"),
          "held ticket changed actual commands")
    previous = None
    previous_time = service["origin_held_usec"]
    stable = ("owner","bridge","worker","epoch","session","generations","installed_revision")
    for index,binding in enumerate(bindings):
        ticket = binding.get("ticket", {})
        identity = ticket.get("identity", {})
        stamp = binding.get("time_usec")
        _need(isinstance(identity,dict) and identity and ticket.get("commands") == original_commands
              and ticket.get("world_generation") == service.get("world_generation")
              and ticket.get("required_revision") == service.get("required_revision")
              and _int(stamp,previous_time) and stamp <= service["start_usec"],
              "held ticket binding changed commands, World, terrain or chronology")
        _need(all(identity.get(key)==origin.get(key) for key in stable),
              "held ticket binding changed physical owner or control generation")
        kind = binding.get("kind")
        if kind == "callback_hold":
            callback = callbacks.get(binding.get("origin",{}).get("callback_id"))
            _need(callback is not None and binding["origin"] == {key:callback[key] for key in
                  ("callback_id","start_usec","process_frame","physics_frame")}
                  and callback["start_usec"] <= stamp <= callback["time_usec"]
                  and identity.get("tick") == callback["after_step"],
                  "held renewal lacks its actual scheduled callback")
            if index == 0:
                _need(identity == origin and callback["callback_id"] == service["origin_callback_id"],
                      "held binding history omitted original enqueue identity")
            else:
                unchanged = set(origin)-{"accepted_commands","sequences","deadlines"}
                _need(all(identity.get(key)==previous.get(key) for key in unchanged)
                      and _int(identity.get("accepted_commands"),previous["accepted_commands"]+1)
                      and len(identity.get("sequences",[]))==len(previous["sequences"])
                      and all(b>=a for a,b in zip(previous["sequences"],identity["sequences"])),
                      "held callback renewal changed more than command admission identity")
            admitted = [command for command in commands if command.get("sequence_after") in identity.get("sequences",[])
                        and command.get("accepted_after")==identity.get("accepted_commands")
                        and command.get("absolute_tick")==identity.get("tick")
                        and command.get("deadline_tick") in identity.get("deadlines",[])
                        and command.get("time_usec",stamp+1)<=stamp]
            _need(len(admitted)==1 and admitted[0].get("accepted") is True,
                  "held callback renewal lacks exact ordinary command admission")
        elif kind == "service_successor":
            prior_service = held_services.get(binding.get("execution_id"))
            _need(index>0 and prior_service is not None and prior_service["execution_id"]<service["execution_id"]
                  and prior_service.get("end_usec")==stamp
                  and prior_service.get("executed_ticket_identity")==previous,
                  "held successor lacks preceding genuine service completion")
            unchanged = set(origin)-{"tick","manual_steps","sample","bridge_sample"}
            _need(all(identity.get(key)==previous.get(key) for key in unchanged)
                  and identity.get("tick")==previous["tick"]+1==prior_service.get("after_step")
                  and identity.get("manual_steps")==previous["manual_steps"]+1
                  and _int(identity.get("sample"),previous["sample"]+1)
                  and identity.get("sample")==identity.get("bridge_sample"),
                  "held successor changed more than one genuine physical step")
        else:
            raise EvidenceError("unknown held ticket binding kind")
        previous, previous_time = identity, stamp
    _need(previous == executed, "held binding history does not end at exact executed ticket")
    return executed


def _validate_execution(row: Mapping[str, Any], callbacks: Mapping[int, Mapping[str, Any]],
                        continuations: Sequence[Mapping[str, Any]],
                        held_services: Mapping[int, Mapping[str, Any]], step: int, commands=()) -> str:
    origin_id = row.get("origin_callback_id")
    _need(_int(origin_id, 1) and origin_id in callbacks,
          "physical completion has no retained real origin callback")
    origin = callbacks[origin_id]
    _need((row.get("origin_callback_start_usec"), row.get("origin_process_frame"),
           row.get("origin_physics_frame")) == _callback_identity(origin)[1:],
          "physical completion origin callback identity differs")

    evidence = row.get("measurement_execution")
    _need(isinstance(evidence, dict) and set(evidence) == _EXECUTION_KEYS,
          "actual execution callback/time evidence missing")
    kind = evidence["kind"]
    _need(row.get("execution_kind") == kind,
          "physical completion execution-kind label differs from its measured execution event")
    execution_id = evidence["execution_id"]
    start, completed, end = (evidence["start_usec"], evidence["completed_usec"], evidence["end_usec"])
    _need(kind in ("physics_callback", "physics_continuation", "held_service")
          and _int(execution_id, 1) and _int(start, 1) and _int(completed, 1)
          and _int(end, 1) and _int(evidence["process_frame"])
          and _int(evidence["physics_frame"]), "invalid actual execution evidence")
    _need(start <= completed <= end and completed <= row.get("time_usec", -1),
          "completion time lies outside actual execution or follows its observation")
    if kind in ("physics_continuation", "held_service"):
        _need(start >= origin["time_usec"],
              "deferred execution began before its retained origin callback ended")

    if kind == "physics_callback":
        _need(execution_id == origin_id, "ordinary completion changed callback identity")
        _need((start, end, evidence["process_frame"], evidence["physics_frame"])
              == (origin["start_usec"], origin["time_usec"], origin["process_frame"], origin["physics_frame"]),
              "ordinary execution interval is not its real physics callback")
        _need(origin["before_step"] < step <= origin["after_step"],
              "ordinary callback did not contain this physical completion")
        return "physics_callback"

    if kind == "physics_continuation":
        matches = [attempt for attempt in continuations
                   if attempt.get("origin_callback_id") == origin_id
                   and attempt.get("after_step") == step
                   and attempt.get("before_step") == step - 1
                   and attempt.get("advanced") is True
                   and attempt.get("status") == "ready"]
        _need(len(matches) == 1, "continuation completion lacks one actual advancing attempt")
        attempt = matches[0]
        _need(execution_id == origin_id and start == attempt.get("start_usec")
              and end == attempt.get("time_usec")
              and evidence["process_frame"] == attempt.get("process_frame")
              and evidence["physics_frame"] == origin["physics_frame"]
              and start <= completed <= end,
              "continuation execution interval differs from its real attempt")
        _need(attempt.get("origin_callback_start_usec") == origin["start_usec"]
              and attempt.get("origin_process_frame") == origin["process_frame"]
              and attempt.get("origin_physics_frame") == origin["physics_frame"],
              "continuation origin identity is stale or foreign")
        return "physics_continuation"

    _need(execution_id in held_services, "held completion lacks its separate service-execution event")
    service = held_services[execution_id]
    _need(service.get("origin_callback_id") == origin_id
          and service.get("origin_callback_start_usec") == origin["start_usec"]
          and service.get("origin_process_frame") == origin["process_frame"]
          and service.get("origin_physics_frame") == origin["physics_frame"],
          "held-service origin is stale or foreign")
    # A scheduled callback services older tickets before it can hold its own
    # credit. Its exit and actual enqueue clock identify this held step.
    _need(origin["after_step"] <= step - 1 and origin["before_step"] <= origin["after_step"]
          and _int(service.get("origin_held_usec"), origin["start_usec"])
          and service["origin_held_usec"] <= origin["time_usec"]
          and service.get("before_step") == step - 1 and service.get("after_step") == step,
          "held-service event does not join the held origin to this one step")
    _need((start, completed, end, evidence["process_frame"], evidence["physics_frame"])
          == (service.get("start_usec"), service.get("step_completed_usec"), service.get("end_usec"),
              service.get("process_frame"), service.get("physics_frame")),
          "held-service execution clock differs from its actual service event")
    origin_ticket = service.get("origin_ticket_identity")
    executed_ticket = service.get("executed_ticket_identity")
    _need(isinstance(origin_ticket,dict) and origin_ticket and origin_ticket.get("tick")==origin["after_step"],
          "held original ticket does not identify enqueue callback physical tick")
    _need(start-service["origin_held_usec"] <= 100000, "held callback credit expired before actual service")
    _validate_ticket_bindings(service, callbacks, held_services, commands)
    _need(all(executed_ticket.get(key) == expected for key, expected in {
              "session":row["session"], "epoch":row["epoch"], "tick":step - 1,
              "manual_steps":row["manual_steps"] - 1, "sample":row["completed_body_sample"],
              "bridge_sample":row["completed_body_sample"], "installed_revision":row["installed_hard_revision"],
              "generations":row.get("control_generations"), "accepted_commands":row.get("accepted_command_count"),
              "sequences":[row["command_sequence"]], "deadlines":[row["command_deadline_tick"]]}.items())
          and service.get("required_revision") == row["required_hard_revision"],
          "held ticket differs from the actual physical sample, terrain or consumed input")
    _need(service.get("world_generation") == row.get("world_generation")
          and service.get("session") == row.get("session")
          and service.get("epoch") == row.get("epoch")
          and service.get("body_sample") == row.get("completed_body_sample")
          and service.get("command_sequence") == row.get("command_sequence")
          and service.get("command_deadline_tick") == row.get("command_deadline_tick"),
          "held service used a foreign owner, body sample or command lease")
    return "held_service"


def _validate_inputs(receipt: Mapping[str, Any], steps: Sequence[Mapping[str, Any]],
                     completion_times: Mapping[int, int], commands: Sequence[Mapping[str, Any]],
                     owner_epoch: int) -> int:
    tape = receipt.get("input_tape")
    transitions = receipt.get("input_events")
    capture_tick = receipt.get("capture_physical_tick_start")
    _need(isinstance(tape, list) and tape and isinstance(transitions, list)
          and _int(capture_tick, 0), "registered input-tape admission evidence missing")
    capture_start, capture_end = receipt.get("capture_start_usec"), receipt.get("capture_end_usec")
    _need(_int(capture_start, 1) and _int(capture_end, capture_start + 1),
          "input capture interval is missing or invalid")
    _need(len(transitions) == len(tape), "one or more registered input transitions were missed")
    prior_tape_tick = -1
    for item in tape:
        _need(isinstance(item, dict) and _int(item.get("tick"), 0)
              and item["tick"] > prior_tape_tick and _vector(item.get("move")),
              "registered input tape is malformed or unordered")
        prior_tape_tick = item["tick"]
    for index, (actual, expected) in enumerate(zip(transitions, tape)):
        _need(isinstance(actual, dict) and actual.get("input_index") == index
              and actual.get("requested_physical_tick") == expected.get("tick")
              and actual.get("accepted_physical_tick") == expected.get("tick")
              and actual.get("move") == expected.get("move")
              and _int(actual.get("time_usec"), capture_start)
              and actual["time_usec"] <= capture_end,
              "input transition was missing, late, duplicated or changed")

    ordered_commands = sorted(commands, key=lambda item: (item.get("time_usec", -1), item.get("sequence_after", -1)))
    prior_after = prior_sequence = prior_slot = prior_producer = None
    for command in ordered_commands:
        _need(_int(command.get("physical_tick"), 0) and _int(command.get("absolute_tick"), 0)
              and command["absolute_tick"] == capture_tick + command["physical_tick"],
              "input command physical-tick identity differs")
        _need(_int(command.get("input_index"), 0) and command["input_index"] < len(tape),
              "input command references an unknown tape segment")
        expected = max((i for i, item in enumerate(tape) if item.get("tick", -1) <= command["physical_tick"]), default=-1)
        _need(expected >= 0 and command["input_index"] == expected
              and command.get("move") == tape[expected].get("move"),
              "input command skipped or used the wrong step-addressed segment")
        _need(command.get("accepted") is True and _int(command.get("sequence_before"), -1)
              and command.get("sequence_after") == command["sequence_before"] + 1
              and command.get("deadline_tick") == command["absolute_tick"] + 6
              and _int(command.get("time_usec"), capture_start)
              and command["time_usec"] <= capture_end
              and command.get("instance_id") == 1
              and command.get("actor_slot") == 0
              and command.get("epoch") == owner_epoch
              and command.get("ports") == {"q": False, "e": False, "s": False, "boost": False}
              and command.get("fire") is False
              and command.get("producer") == "human",
              "ordinary input admission or lease is invalid")
        _need(_int(command.get("accepted_before"), 0)
              and command.get("accepted_after") == command["accepted_before"] + 1
              and _int(command.get("rejected_before"), 0)
              and command.get("rejected_after") == command["rejected_before"],
              "input admission counters show a refusal or unobserved command")
        _need(_vector(command.get("accepted_move"))
              and _same_float32(command["accepted_move"], tape[command["input_index"]]["move"]),
              "accepted command differs from the registered tape value")
        if prior_after is not None:
            _need(command.get("accepted_before") == prior_after
                  and command.get("sequence_before") == prior_sequence
                  and command.get("actor_slot") == prior_slot
                  and command.get("producer") == prior_producer,
                  "unrecorded, duplicated or reordered command admission")
        prior_after = command.get("accepted_after")
        prior_sequence = command.get("sequence_after")
        prior_slot = command.get("actor_slot")
        prior_producer = command.get("producer")

    for index, expected in enumerate(tape):
        boundary_attempts = [command for command in ordered_commands
                             if command["physical_tick"] == expected["tick"]
                             and command["input_index"] == index]
        _need(boundary_attempts, "registered input segment has no attempt at its exact physical boundary")
        _need(min(row["time_usec"] for row in boundary_attempts)
              <= transitions[index]["time_usec"],
              "input transition timestamp precedes its actual command admission")

    command_times = [command["time_usec"] for command in ordered_commands]
    matched = 0
    for step in steps:
        relative_before_step = step["step"] - capture_tick - 1
        absolute_before_step = step["step"] - 1
        expected_index = max((i for i, item in enumerate(tape) if item["tick"] <= relative_before_step), default=-1)
        _need(expected_index >= 0, "physical completion precedes the registered tape")
        before = step.get("measurement_input")
        _need(isinstance(before, dict) and before.get("before_step") == absolute_before_step
              and before.get("session") == step["session"] and before.get("epoch") == owner_epoch
              and _int(before.get("preparation_usec"), capture_start)
              and step["measurement_execution"]["start_usec"] <= before["preparation_usec"] <= completion_times[step["step"]],
              "missing or foreign input identity before real physical execution")
        command_end = bisect_right(command_times, before["preparation_usec"])
        command = next((ordered_commands[index] for index in range(command_end-1,-1,-1)
                        if ordered_commands[index]["absolute_tick"] <= absolute_before_step
                        and ordered_commands[index]["deadline_tick"] > absolute_before_step), None)
        _need(command is not None, "physical completion has no live admitted command lease")
        _need(command.get("input_index") == expected_index,
              "physical completion consumed a prior or future input segment")
        _need(all(before.get(key) == command.get(command_key) for key, command_key in
                  (("instance_id", "instance_id"), ("actor_slot", "actor_slot"), ("producer", "producer"),
                   ("sequence", "sequence_after"), ("deadline_tick", "deadline_tick"),
                   ("accepted_commands", "accepted_after"), ("input_index", "input_index")))
              and _vector(before.get("accepted_move"))
              and _same_float32(before["accepted_move"], command["accepted_move"]),
              "pre-step physical input differs from the actual admitted actor command")
        _need(step.get("command_sequence") == command["sequence_after"]
              and step.get("command_deadline_tick") == command["deadline_tick"]
              and _vector(step.get("admitted_move")) and _vector(command.get("accepted_move"))
              and _same_float32(step["admitted_move"], command["accepted_move"])
              and _same_float32(step["admitted_move"], tape[expected_index]["move"]),
              "physical completion consumed another command, segment or lease")
        _need(command["time_usec"] <= completion_times[step["step"]],
              "command was admitted after the physical completion executed")
        matched += 1
    return matched


def _validate_callback_population(callbacks, steps, held_services, continuations, owner):
    execution_clocks = [step["measurement_execution"]["completed_usec"] for step in steps]
    origins = [step["origin_callback_id"] for step in steps]
    _need(len(origins) == len(set(origins)), "one scheduled callback spent its physical credit twice")
    ordered = sorted(callbacks.values(), key=lambda row: row["callback_id"])
    for prior, nxt in zip(ordered, ordered[1:]):
        _need(nxt["callback_id"] == prior["callback_id"] + 1 and nxt["physics_frame"] == prior["physics_frame"] + 1
              and nxt["process_frame"] >= prior["process_frame"] and nxt["start_usec"] >= prior["time_usec"],
              "scheduled callback population is missing, duplicated or reordered")
    for callback in ordered:
        first = bisect_left(execution_clocks, callback["start_usec"])
        end = bisect_right(execution_clocks, callback["time_usec"])
        _need(end - first == callback["after_step"] - callback["before_step"] and
              (end == first or (steps[first]["step"] == callback["before_step"] + 1 and steps[end-1]["step"] == callback["after_step"])),
              "scheduled callback counter change differs from completions inside its actual interval")
    held = [s["measurement_execution"]["execution_id"] for s in steps if s["execution_kind"] == "held_service"]
    _need(len(held) == len(set(held)) and set(held) == set(held_services), "missing or orphaned held-service execution")
    for service in held_services.values():
        ticket = service["executed_ticket_identity"]
        _need(all(ticket.get(key) == owner.get(key) for key in ("owner", "bridge", "worker", "session", "epoch")),
              "held ticket belongs to another physical owner")
    _need(sum(e.get("advanced") is True for e in continuations) == sum(step["execution_kind"] == "physics_continuation" for step in steps),
          "missing or orphaned advancing continuation")


def adapt_trace(receipt: Mapping[str, Any], events: Sequence[Mapping[str, Any]], *,
                source_role: str) -> dict[str, Any]:
    """Validate existing trace plus explicit supplemental observation fields.

    ``events`` are the trace records after the leading identity row. The
    function never mutates the receipt/events and raises :class:`EvidenceError`
    on any missing, foreign, stale or ambiguous evidence. It is not yet wired
    into ``run_performance.py``; the original reader remains authoritative.
    """
    _need(source_role in ("M", "P", "C"), "unknown registered source role")
    _need(receipt.get("complete") is True and receipt.get("failures") == [],
          "incomplete or failed source receipt")
    capabilities = receipt.get("snapshot_capabilities")
    _need(isinstance(capabilities, dict) and set(capabilities) == set(CAPABILITIES)
          and all(type(value) is bool for value in capabilities.values()),
          "source snapshot capabilities missing or invalid")
    modern = source_role in ("P", "C")
    _need(capabilities["physics_world_generation"] is modern,
          "source role and physical-owner capability differ")
    if modern:
        _need(capabilities["last_native_tick_completed_usec"]
              and capabilities["physics_handoff_usec"]
              and capabilities["last_native_tick_world_generation"]
              and capabilities["last_native_tick_body_sample"],
              "modern source lacks native completion ownership or readiness clocks")
    else:
        _need(not any(capabilities.values()), "legacy source acquired unavailable packet capabilities")
    _need(_int(receipt.get("capture_physical_tick_start"), 0)
          and _int(receipt.get("capture_native_tick_start"), 0),
          "capture physical/native starting identity missing")
    capture_start, capture_end = receipt.get("capture_start_usec"), receipt.get("capture_end_usec")
    _need(_int(capture_start, 1) and _int(capture_end, capture_start + 1),
          "capture time interval missing or invalid")

    callbacks = _event_map(events, "physics_callback", "callback_id")
    for callback in callbacks.values():
        _need(_int(callback.get("start_usec"), 1)
              and _int(callback.get("time_usec"), callback["start_usec"])
              and _int(callback.get("process_frame"), 0)
              and _int(callback.get("physics_frame"), 0)
              and _int(callback.get("before_step"), 0)
              and _int(callback.get("after_step"), callback["before_step"]),
              "physics callback identity or interval is invalid")
    continuations = [event for event in events if event.get("event") == "physics_continuation"]
    held_services = _event_map(events, "held_service_execution", "execution_id")
    steps = [event for event in events if event.get("event") == "rapier_step"]
    _need(steps, "no genuine Rapier completion rows")
    owner = receipt.get("physical_owner_before")
    _need(isinstance(owner, dict) and owner == receipt.get("physical_owner_after") and
          all(isinstance(owner.get(key), str) and owner[key].lstrip("-").isdigit() and int(owner[key]) != 0
              for key in ("owner", "bridge", "worker")) and _int(owner.get("session"), 1) and _int(owner.get("epoch"), 1),
          "source physical owner or bridge changed during capture")
    completions: dict[tuple[int, int], Mapping[str, Any]] = {}
    for event in events:
        if event.get("event") != "native_completion_observed":
            continue
        key = (event.get("world_generation"), event.get("tick_index"))
        _need(_int(key[0], 1) and _int(key[1], 0) and key not in completions
              and _int(event.get("body_sample"), 1) and _int(event.get("time_usec"), 1),
              "native completion observation has invalid or duplicate identity")
        _need(event["time_usec"] <= receipt.get("capture_end_usec", -1),
              "native completion observation lies after the registered capture")
        completions[key] = event

    command_events = [event for event in events if event.get("event") == "command_attempt"]
    previous: Mapping[str, Any] | None = None
    completion_times: dict[int, int] = {}
    material_counts = {"present": 0, "absent": 0, "legacy-render-owner": 0}
    execution_counts: dict[str, int] = defaultdict(int)
    semantic_ticks: list[int] = []
    for row in steps:
        step = row.get("step")
        _need(_int(step, 1) and _int(row.get("time_usec"), 1)
              and _int(row.get("manual_steps"), 0)
              and _number(row.get("fixed_delta"))
              and abs(float(row["fixed_delta"]) - 1 / 60) <= 1e-12,
              "physical completion row or fixed delta is invalid")
        _need(row["time_usec"] <= capture_end,
              "physical completion observation lies after the registered capture")
        _need(_int(row.get("world_generation"), 1) and _int(row.get("session"), 1)
              and _int(row.get("epoch"), 1) and row.get("packet_failed") is False
              and (row["session"],row["epoch"]) == (owner["session"],owner["epoch"]) and row.get("response_refusal") == "",
              "physical completion has failed or foreign owner state")
        if previous is not None:
            _need(step == previous["step"] + 1,
                  "missing, duplicated or reordered genuine physical completion")
            _need(row["manual_steps"] == previous["manual_steps"] + 1,
                  "physical completion did not advance its independent Rapier counter")
            _need(row["time_usec"] >= previous["time_usec"],
                  "physical completion observation time regressed")
            _need(row["world_generation"] == previous["world_generation"]
                  and row["session"] == previous["session"] and row["epoch"] == previous["epoch"],
                  "physical owner/session/epoch changed within capture")
        native_tick = row.get("native_tick_used")
        sample = row.get("completed_body_sample")
        _need(_int(native_tick, 0) and _int(sample, -1),
              "native semantic tick or physical body sample identity missing")
        _need(native_tick >= receipt["capture_native_tick_start"],
              "native semantic tick regressed behind capture start")
        if previous is None:
            _need(step == receipt["capture_physical_tick_start"] + 1,
                  "capture omitted its first genuine physical completion")
        if previous is not None:
            _need(native_tick >= previous["native_tick_used"],
                  "native semantic tick regressed")
            _need(sample > previous["completed_body_sample"],
                  "physical body sample was reused or regressed")
            if native_tick == previous["native_tick_used"]:
                _need(row.get("native_completion_world_generation")
                      == previous.get("native_completion_world_generation")
                      and row.get("native_completion_body_sample")
                      == previous.get("native_completion_body_sample"),
                      "unchanged semantic tick changed its completion identity")
        if row.get("response_accepted") is True:
            _need(_int(sample, 1) and row.get("accepted_samples") == [sample],
                  "accepted native response does not identify the physical sample used")
            if modern:
                _need(row.get("native_completion_world_generation") == row["world_generation"]
                      and _int(row.get("native_completion_body_sample"), 1)
                      and row["native_completion_body_sample"] <= sample,
                      "accepted physical response has a missing or foreign native completion owner")
        else:
            bootstrap = (previous is None and native_tick == receipt["capture_native_tick_start"]
                         and sample == -1 and row.get("accepted_samples") == [-1])
            _need(bootstrap, "physical completion lacks an accepted sample or valid capture bootstrap")
        prior_native_tick = (previous["native_tick_used"] if previous is not None
                             else receipt["capture_native_tick_start"])
        semantic_advanced = native_tick > prior_native_tick
        completion: Mapping[str, Any] | None = None
        if not modern:
            _need(all(field in row and row[field] is None for field in
                      ("native_completion_world_generation", "native_completion_body_sample",
                       "native_completed_usec", "physics_handoff_usec")),
                  "legacy physical packet acquired unavailable native completion fields")
        if semantic_advanced:
            # Legacy combined publication binds its observed worker tick to the
            # consumed sample. Modern packets carry a separate semantic sample.
            completion_sample = row["native_completion_body_sample"] if modern else sample
            _need((not modern or row["native_completion_world_generation"] == row["world_generation"])
                  and _int(completion_sample, 1) and completion_sample <= sample,
                  "advanced semantic tick lacks matching current World/body-completion identity")
            completion = completions.get((row["world_generation"], native_tick))
            _need(completion is not None and completion.get("body_sample") == completion_sample,
                  "advanced semantic tick lacks its matching native completion observation")
            if modern:
                _need(_int(row.get("native_completed_usec"), 1)
                      and row["native_completed_usec"] <= completion.get("time_usec", -1),
                      "native completion observation precedes actual native completion")

        material_state = _validate_material(row, source_role, capabilities, row["world_generation"])
        material_counts[material_state] += 1
        if (not _int(row.get("required_hard_revision"), 0)
                or row["required_hard_revision"] != row.get("packet_hard_revision")
                or row["required_hard_revision"] != row.get("installed_hard_revision")):
            raise EvidenceError("physical completion consumed an incomplete hard-surface revision")
        if row.get("pending_hard_chunks") != 0:
            raise EvidenceError("physical completion ran with pending hard-surface chunks")

        execution_kind = _validate_execution(row, callbacks, continuations, held_services, step, command_events)
        execution_counts[execution_kind] += 1
        execution = row["measurement_execution"]
        clock = "source_completed_step_usec" if modern else "post_complete_hook_entry_upper_bound"
        _need(execution["completed_clock"] == clock, "physical completion clock differs from source capability")
        _need(capture_start <= execution["completed_usec"] <= capture_end
              and (previous is None or execution["completed_usec"] > completion_times[previous["step"]]),
              "actual physical completion clock outside capture or did not advance")
        if semantic_advanced and modern:
            native_completed = row.get("native_completed_usec")
            handoff = row.get("physics_handoff_usec")
            _need(_int(native_completed, 1) and _int(handoff, native_completed)
                  and native_completed <= handoff <= row.get("measurement_input",{}).get("preparation_usec",-1),
                  "native completion/handoff timestamps do not prove readiness before physical pre-step transaction")
        elif semantic_advanced:
            _need(completion is not None and completion.get("time_usec", 2**63) <= execution["start_usec"],
                  "legacy native completion was not observed before physical execution")
        completion_times[step] = execution["completed_usec"]
        semantic_ticks.append(native_tick)
        previous = row

    terminal = receipt.get("measurement_terminal", {})
    _need(isinstance(terminal, dict) and all(terminal.get(key) == value for key, value in
          {"step":steps[-1]["step"], "manual_steps":steps[-1]["manual_steps"]}.items()),
          "retained physical completions differ from terminal owner counters")
    _validate_callback_population(callbacks, steps, held_services, continuations, owner)
    command_events = [event for event in events if event.get("event") == "command_attempt"]
    matched_commands = _validate_inputs(receipt, steps, completion_times, command_events,
                                        steps[0]["epoch"])
    return {
        "schema": SCHEMA,
        "source_role": source_role,
        "genuine_physical_steps": len(steps),
        "physical_step_start": steps[0]["step"],
        "physical_step_end": steps[-1]["step"],
        "semantic_native_tick_start": semantic_ticks[0],
        "semantic_native_tick_end": semantic_ticks[-1],
        "same_semantic_tick_physical_advances": sum(a == b for a, b in zip(semantic_ticks, semantic_ticks[1:])),
        "material_publication_rows": material_counts,
        "execution_provenance_rows": dict(execution_counts),
        "input_segments": len(receipt["input_tape"]),
        "steps_with_exact_consumed_command": matched_commands,
        "qualification": "observer evidence admitted only; not a matched performance cohort or physical acceptance",
    }
