#!/usr/bin/env python3
"""Generate the J2 shared stock/joint probe chain (test-only GDScript). Read-only.

usage: make_shared_probe.py JOINT_TESTS_DIR OUT_DIR

Input: the four probe files of the joint source bb2a6cd684 (godot/tests). Output:
the same four files, patched so that

  * every P1-only session or native call is feature-detected (has_method / "in"),
    so the stock chips build (615f01d872), which lacks them, runs the same probe;
  * with config "shared_probe": true, NO P1 diagnostic is installed or set on
    either build (no step observer, no motion trace, no supported-rest or
    support-reaction setter). Both builds then run at their own defaults, and the
    probe is read-only apart from the scenario's own commands;
  * each post interval row also records the third body (chip source remainder)
    and the M5 moving grain cells (position, serial, velocity), so rows can be
    compared field by field.

Every replacement must match exactly once; otherwise this script fails.
"""
import hashlib, sys
from pathlib import Path

FILES = ["probe_object_shard_p1_rubble.gd", "probe_object_shard_p1_receiver.gd",
         "probe_object_shard_clear_gap.gd", "test_owner_playthrough_m5.gd"]

EDITS = {
"probe_object_shard_clear_gap.gd": [
("""		if workshop._owner != null:
			evidence["motion_trace"] = workshop._owner.motion_trace()""",
"""		if workshop._owner != null and workshop._owner.has_method("motion_trace"):
			evidence["motion_trace"] = workshop._owner.motion_trace()"""),
("""func _sample() -> Dictionary:
	var status: Dictionary = workshop._owner.supported_rest_status(true)""",
"""func _sample() -> Dictionary:
	var status: Dictionary = workshop._owner.supported_rest_status(true) if workshop._owner.has_method("supported_rest_status") else {"unavailable":true}"""),
],
"probe_object_shard_p1_receiver.gd": [
("""	var rest: Dictionary = workshop._owner.supported_rest_status(true)
	var certs: Array = []""",
"""	var rest: Dictionary = workshop._owner.supported_rest_status(true) if workshop._owner.has_method("supported_rest_status") else {"unavailable":true}
	var certs: Array = []"""),
("""	var reaction: Dictionary = w.object_shard_support_reaction_status(true)
	return {""",
"""	var reaction: Dictionary = w.object_shard_support_reaction_status(true) if w.has_method("object_shard_support_reaction_status") else {"unavailable":true}
	return {"""),
],
"probe_object_shard_p1_rubble.gd": [
("""	if workshop._stopped or not workshop._owner.has_method("set_supported_rest") \\
			or not w.has_method("object_shard_set_support_reaction") or not ("diagnostic_step_observer" in workshop._owner):
		_finish("RUNTIME_OR_SCENE_REFUSED")
		return
	evidence["set_rest"] = workshop._owner.set_supported_rest(int(config.get("rest",0)))
	evidence["set_mode_initial"] = w.object_shard_set_support_reaction(int(config.get("mode_initial",0)))""",
"""	var shared: bool = bool(config.get("shared_probe",false))
	evidence["shared_probe"] = shared
	evidence["p1_session_api"] = workshop._owner.has_method("set_supported_rest") and ("diagnostic_step_observer" in workshop._owner)
	evidence["p1_native_api"] = w.has_method("object_shard_set_support_reaction")
	if workshop._stopped or (not shared and (not evidence.p1_session_api or not evidence.p1_native_api)):
		_finish("RUNTIME_OR_SCENE_REFUSED")
		return
	if not shared:
		evidence["set_rest"] = workshop._owner.set_supported_rest(int(config.get("rest",0)))
		evidence["set_mode_initial"] = w.object_shard_set_support_reaction(int(config.get("mode_initial",0)))
	elif config.has("coupling") or config.has("coupling_at_fork") or config.has("mode") or config.has("rest"):
		_finish("SHARED_PROBE_REFUSES_P1_OPTIONS")
		return"""),
("""	workshop._owner.set_motion_trace(trace)
	workshop._owner.diagnostic_step_observer = _observe
	var rows: Array = []""",
"""	if not shared:
		workshop._owner.set_motion_trace(trace)
		workshop._owner.diagnostic_step_observer = _observe
	var rows: Array = []"""),
("""	var mode: int = int(config.get("mode",0))
	evidence["mode_set"] = w.object_shard_set_support_reaction(mode)
	evidence["mode_readback"] = int(w.object_shard_support_reaction_status(false).get("mode",-1))""",
"""	var mode: int = int(config.get("mode",0))
	if not shared:
		evidence["mode_set"] = w.object_shard_set_support_reaction(mode)
		evidence["mode_readback"] = int(w.object_shard_support_reaction_status(false).get("mode",-1))
	else:
		evidence["mode_set"] = {"accepted":true,"skipped":"shared_probe"}"""),
("""	witness_on = true
	_observe("fork")""",
"""	witness_on = true
	if not shared:
		_observe("fork")"""),
("""		var ok: bool = workshop._step(commands)
		post.append(_row(0))
		post[-1]["commands"] = commands.duplicate(true)""",
"""		var ok: bool = workshop._step(commands)
		post.append(_row(0))
		post[-1]["commands"] = commands.duplicate(true)
		if shared:
			post[-1]["third"] = _body(chip_source_id) if chip_source_id >= 0 and workshop._owner._material_bodies.has(chip_source_id) else {}
			var grains: Array = []
			for mc: Dictionary in workshop._owner.m5_status().get("motion",[]):
				grains.append([int(mc.position[0]),int(mc.position[1]),str(mc.get("serial","")),mc.get("velocity_q",[])])
			grains.sort()
			post[-1]["m5_motion"] = grains"""),
],
"test_owner_playthrough_m5.gd": [],
}


def main(src, out):
    src, out = Path(src), Path(out)
    out.mkdir(parents=True, exist_ok=True)
    manifest = []
    for name in FILES:
        text = (src / name).read_text(encoding="utf-8")
        manifest.append(f"in  {hashlib.sha256(text.encode()).hexdigest()}  {name}")
        for old, new in EDITS[name]:
            n = text.count(old)
            if n != 1:
                sys.exit(f"{name}: expected one match, found {n}:\n{old[:120]}")
            text = text.replace(old, new)
        (out / name).write_text(text, encoding="utf-8", newline="\n")
        manifest.append(f"out {hashlib.sha256(text.encode()).hexdigest()}  {name}")
    (out / "MANIFEST.txt").write_text("\n".join(manifest) + "\n", encoding="utf-8")
    print("\n".join(manifest))


if __name__ == "__main__":
    main(*sys.argv[1:3])
