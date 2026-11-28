"""Independent receipt admission for the current ordinary Workshop actor route."""
from __future__ import annotations

import hashlib


def validate(receipt, *, source, engine, platform, project):
    def require(predicate, detail):
        if not predicate:
            raise ValueError("Workshop visibility: " + detail)

    require(receipt.get("schema") == "pubpres-workshop-physical-visibility-v1"
            and receipt.get("passed") is True and receipt.get("failures") == []
            and receipt.get("source_revision") == source and receipt.get("engine_sha256") == engine
            and receipt.get("display") == platform and receipt.get("observation") == "frame_post_draw",
            "graphical process/source/engine identity")
    require(receipt.get("selected_owner_readback") == {"flight_pacing": True, "coupling_clock": True, "empty_effects": True},
            "selected owner")
    inputs = receipt["input_hashes"]
    require(set(inputs) == {"res://scripts/main.gd","res://tests/test_workbench_running_workshop.gd"}
            and all(hashlib.sha256((project / key.removeprefix("res://")).read_bytes()).hexdigest() == value for key,value in inputs.items()),
            "staged input hashes")
    phases = receipt["phases"]
    require(set(phases) == {"paused", "running", "repaused", "restored"}, "complete phases")
    for name, phase in phases.items():
        require(phase["observations"] >= 2 and phase["invalid_frames"] == phase["invalid_parts"] == phase["wrong_authority"] == phase["draw_gaps"] == 0,
                name + " frame and owner identity")
        if name == "running":
            require(phase["final_step"] > phase["first_step"] and phase["completed_draws"] > 0
                    and phase["observations"] == phase["complete_frames"] and not phase["missing_reasons"]
                    and phase["actor_disappearances"] == phase["member_omissions"] == 0,
                    "complete real physical cast on every running draw")
        else:
            require(phase["first_step"] == phase["final_step"] and phase["first_complete_usec"] >= 0
                    and phase["last_complete_usec"] - phase["first_complete_usec"] >= 500000 and phase["incomplete_after_first_complete"] == 0,
                    name + " stable paused cast")
    controls = {"pick_exact_accepted_member", "foreign_physical_owner_refused", "absent_material_mask_preserves_completed_cast_and_pick",
                "foreign_world_rejects_pick", "manual_step_admitted",
                "manual_single_completed_step", "manual_step_owner_acknowledged", "fresh_world_requested", "staging_rejects_interaction",
                "fresh_world_adopted", "fresh_world_has_distinct_owner", "retired_frame_rejects_pick",
                "capacity_control_has_healthy_owner", "capacity_control_starts_visible", "capacity_control_play_admitted",
                "real_native_capacity_failure", "failed_owner_rejects_previous_frame_and_pick", "failed_owner_refuses_submission"}
    executed = receipt.get("controls", {})
    require(type(receipt.get("checks")) is int and receipt["checks"] == len(controls)
            and isinstance(executed, dict) and set(executed) == controls
            and all(value is True for value in executed.values()),
            "complete named negative and lifecycle controls")
