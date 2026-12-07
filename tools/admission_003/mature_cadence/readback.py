"""Read bounded Mature diagnostic pose JSONL; never grant application acceptance.

CLI: python readback.py TRACE.jsonl [--output RESULT.json]. Exit 1 means incomplete
diagnostic coverage, including malformed/partial traces. Clocks are engine CPU
boundary observations, not additive costs, GPU fences or scanout timestamps.
"""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
from typing import Iterable

SCHEMA = "cybersand-pose-trace-v1"
MAX_ROWS = 100_000
MAX_LINE_BYTES = 2 * 1024 * 1024
MAX_FILE_BYTES = 256 * 1024 * 1024
EXPECTED_CAPS = {"max_frames": 12000, "max_events": 32768, "worker_event_capacity": 16384}
EPOCH_FIELDS = (
    "completion_pause_request", "completion_paint_epoch",
    "completion_authoring_generation", "completion_settings_revision",
)


def integer(value: object, minimum: int = 0) -> bool:
    return type(value) is int and minimum <= value <= 2**63-1


def _identity(row: dict, generation: str = "generation", tick: str = "tick"):
    if integer(row.get(generation), 1) and integer(row.get(tick)):
        return row[generation], row[tick]
    return None


def reduce_rows(rows: list[dict], parse_issues: Iterable[str] = ()) -> dict:
    """Retain partial proof while refusing missing, mismatched or lost coverage.

    Pose serialization groups Main/worker events, so file order is NOT a global
    chronology. Only explicit monotonic clocks and exact value identities join.
    Unknown (-1/null/absent) clocks stay null; bool is never an integer identity.
    """
    issues = list(parse_issues)
    gaps: list[dict] = []
    def issue(message):
        issues.append(message)

    def clock(row, key, context):
        value = row.get(key)
        if value is None or value == -1 and type(value) is int:
            return None
        if not integer(value):
            issue(f"{context}: invalid {key}")
            return None
        return value

    def ordered(values, context):
        known = [v for v in values if v is not None]
        if any(b < a for a, b in zip(known, known[1:])):
            issue(f"{context}: reversed clocks")
            return False
        return True

    if not rows or any(not isinstance(row, dict) for row in rows):
        issue("trace is empty or contains a non-object row")
        rows = [row for row in rows if isinstance(row, dict)]
    headers = [r for r in rows if r.get("type") == "header"]
    footers = [r for r in rows if r.get("type") == "summary"]
    if len(headers) != 1 or not rows or rows[0].get("type") != "header":
        issue("one leading header required")
    if len(footers) != 1 or not rows or rows[-1].get("type") != "summary":
        issue("one terminal summary required; footer loss is incomplete")
    header = headers[0] if len(headers) == 1 else {}
    footer = footers[0] if len(footers) == 1 else {}
    if header.get("schema") != SCHEMA:
        issue("header schema mismatch")
    if not isinstance(header.get("settings"), dict):
        issue("header settings must be an object")
    clock(header, "start_usec", "header")
    if not integer(header.get("start_usec")):
        issue("header start clock missing")
    for index, row in enumerate(rows):
        if row.get("type") not in ("header", "summary", "frame", "event"):
            issue(f"row {index}: unsupported layout type")
    events = [r for r in rows if r.get("type") == "event"]
    frames = [r for r in rows if r.get("type") == "frame"]
    worker_events = [r for r in events if "kind" in r]
    for row in worker_events:
        if row.get("kind") != row.get("event"):
            issue("worker kind/event mismatch")
    for row in events:
        if not isinstance(row.get("event"), str):
            issue("event name missing")
        # K's existing texture_upload is an interval dictionary copied by
        # pose.finish without adding time_usec. Preserve that exact layout;
        # do not manufacture a point timestamp from either boundary.
        if row.get("event") == "texture_upload" and "time_usec" not in row:
            begin = clock(row, "start_usec", "texture_upload")
            end = clock(row, "completed_usec", "texture_upload")
            if begin is None or end is None:
                gaps.append({"kind": "texture_upload", "reason": "upload interval clock unknown"})
            ordered([begin, end], "texture_upload")
            continue
        if clock(row, "time_usec", str(row.get("event"))) is None:
            gaps.append({"kind": row.get("event"), "reason": "event clock unknown"})
    loss = {}
    if footer:
        if footer.get("schema") != SCHEMA or footer.get("status") != "saved":
            issue("summary schema/status mismatch")
        expected = {"frames": len(frames), "events": len(events)-len(worker_events),
                    "worker_events": len(worker_events)}
        for key, count in expected.items():
            if not integer(footer.get(key)) or footer[key] != count:
                issue(f"summary {key} count mismatch")
        for key in ("dropped", "events_dropped", "worker_events_dropped"):
            value = footer.get(key)
            loss[key] = value if integer(value) else None
            if not integer(value) or value:
                issue(f"summary {key} missing/overflow")
        for count, cap in (("frames", "max_frames"), ("events", "max_events"),
                           ("worker_events", "worker_event_capacity")):
            if not integer(footer.get(cap), 1) or footer[cap] != EXPECTED_CAPS[cap] \
                    or expected[count] > footer[cap]:
                issue(f"summary {cap} invalid/capacity exceeded")
        duration = footer.get("elapsed_seconds")
        if type(duration) not in (int, float) or not 0 <= duration < float("inf"):
            issue("summary duration invalid")

    # Worker events carry the true call boundary. Repeated persistent snapshot
    # stamps never create native intervals; only native_tick events do.
    native = {}
    native_intervals = []
    native_duplicates = 0
    for row in events:
        if row.get("event") not in ("native_tick", "native_tick_failed"):
            continue
        ident = _identity(row, "world_generation", "tick_index")
        start = clock(row, "start_usec", "native tick")
        end = clock(row, "completed_usec", "native tick")
        turn = clock(row, "worker_turn_started_usec", "native tick")
        valid = ident is not None and start is not None and end is not None
        valid = ordered([turn, start, end], "native tick") and valid
        if not valid:
            gaps.append({"kind": "native_tick", "reason": "unknown identity/clock"})
            continue
        if row["event"] == "native_tick_failed":
            gaps.append({"kind": "native_tick_failed", "identity": ident})
            continue
        prior = native.get(ident)
        if prior is not None:
            if (prior["start_usec"], prior["completed_usec"]) != (start, end):
                issue("conflicting native events for one generation/tick")
            else:
                native_duplicates += 1
            continue
        entry = {"generation": ident[0], "tick": ident[1], "start_usec": start,
                 "completed_usec": end, "worker_turn_started_usec": turn,
                 "call_wall_usec": end-start}
        native[ident] = entry
        native_intervals.append(entry)
    if not native_intervals:
        gaps.append({"kind": "native_tick", "reason": "no actual successful native boundary observed"})

    def snapshot_value(value, context):
        if not isinstance(value, dict):
            issue(f"{context}: mini snapshot missing")
            return None
        ident = _identity(value)
        if ident is None or not integer(value.get("serial"), 1):
            issue(f"{context}: mini snapshot identity invalid")
            return None
        stamp = {k: clock(value, k, context) for k in (
            "native_started_usec", "native_completed_usec", "published_usec",
            "handoff_usec", "main_received_usec")}
        if not ordered(list(stamp.values()), context):
            return None
        if any(v is None for v in stamp.values()):
            gaps.append({"kind": "mini_snapshot", "reason": "unknown CPU boundary clock"})
        if type(value.get("simulation_failed")) is not bool:
            issue(f"{context}: snapshot failure flag missing/invalid")
        elif value["simulation_failed"]:
            gaps.append({"kind": "mini_snapshot", "reason": "published failure observed"})
        return {"generation": ident[0], "tick": ident[1], "serial": value["serial"],
                "simulation_failed": value.get("simulation_failed"), **stamp}

    # Custom Step records are joined by explicit window/phase/Step serial, not
    # proximity in the file. A repeated stage is ambiguous, never last-wins.
    groups = {}
    snapshots = []
    states = []
    for row in events:
        name = row.get("event")
        if name == "mature_observer_state":
            states.append(row)
            value = row.get("snapshot")
            if value is not None:
                s = snapshot_value(value, "observer state")
                if s is not None: snapshots.append(s)
            continue
        if name not in ("mature_step_before", "mature_step_admitted", "mature_step_acknowledged"):
            continue
        if not isinstance(row.get("window_id"), (str, int)) or type(row.get("window_id")) is bool \
                or not isinstance(row.get("phase"), str) or not integer(row.get("step_serial"), 1):
            issue("Step window/phase/serial invalid")
            continue
        key = (row["window_id"], row["phase"], row["step_serial"])
        group = groups.setdefault(key, {})
        if name in group:
            issue(f"duplicate Step stage: {key}/{name}")
            group["ambiguous"] = True
        else:
            group[name] = row
    # External bounds need explicit counters, even when zero. At least one
    # state is mandatory; a lost state footer cannot be called zero-overhead.
    if not states:
        issue("observer state/counters missing")
    for key in ("states_dropped", "steps_dropped"):
        values = [s.get(key) for s in states if key in s]
        if not values or any(not integer(v) for v in values):
            loss[key] = None
            issue(f"observer {key} missing/invalid")
        else:
            loss[key] = max(values)
            if loss[key]: issue(f"observer {key} overflow")
    physics_events = [r for r in events if r.get("event") == "mature_physics_callback"]
    physics_losses = [s["physics_dropped"] for s in states if "physics_dropped" in s]
    if physics_events or physics_losses:
        if not physics_losses or any(not integer(v) for v in physics_losses):
            loss["physics_dropped"] = None
            issue("observer physics_dropped missing/invalid")
        else:
            loss["physics_dropped"] = max(physics_losses)
            if loss["physics_dropped"]: issue("observer physics_dropped overflow")

    steps = []
    admitted_tokens = {}
    for key, group in groups.items():
        result = {"window_id": key[0], "phase": key[1], "step_serial": key[2],
                  "admission": "unknown", "completion_origin": "unknown",
                  "acknowledgement": "unobserved", "terminal_state": "unknown"}
        steps.append(result)
        before = group.get("mature_step_before")
        admit = group.get("mature_step_admitted")
        ack = group.get("mature_step_acknowledged")
        if before is None or admit is None or group.get("ambiguous"):
            gaps.append({"kind": "step", "key": key, "reason": "missing/ambiguous admission boundary"})
            continue
        ident = _identity(before, "generation", "starting_tick")
        if ident is None or _identity(admit, "generation", "starting_tick") != ident:
            issue(f"Step {key}: generation/starting tick mismatch")
            continue
        result.update(generation=ident[0], starting_tick=ident[1], target_tick=ident[1]+1)
        boundaries = {"before": clock(before, "time_usec", "Step before"),
                      "admitted": clock(admit, "time_usec", "Step admitted"),
                      "acknowledged": clock(ack or {}, "time_usec", "Step acknowledged")}
        result["observer_boundaries_usec"] = boundaries
        if not ordered(list(boundaries.values()), "Step"):
            continue
        fence = admit.get("fence")
        fence = fence if isinstance(fence, dict) else {}
        token = fence.get("token")
        result["offered_completion_publication"] = fence.get("completion_publication")
        result["offered_completion_step_serial"] = fence.get("completion_step_serial")
        fence_matches = (_identity(fence) == ident and fence.get("serial") == key[2]
                         and integer(fence.get("serial"), 1))
        if admit.get("step_requested") is False and admit.get("step_pending") is True \
                and integer(token, 1) and fence_matches:
            result["admission"] = "fast_accepted"
            result["token"] = token
            if token in admitted_tokens and admitted_tokens[token] != key:
                issue("accepted token reused across distinct Step requests")
                result["admission"] = "unknown"
            admitted_tokens[token] = key
            result["completion_origin"] = "offered_only" if (
                integer(fence.get("completion_publication"), 1)
                and integer(fence.get("completion_step_serial"), 1)) else "not_offered"
        elif admit.get("step_requested") is True and admit.get("step_pending") is True:
            result["admission"] = "deferred_at_observation"
        else:
            gaps.append({"kind": "step", "key": key, "reason": "no positive admission proof"})
        if ack is None:
            gaps.append({"kind": "step", "key": key, "reason": "acknowledgement missing"})
            continue
        if _identity(ack, "generation", "starting_tick") != ident \
                or not integer(ack.get("target_tick")) or ack.get("target_tick") != ident[1]+1:
            issue(f"Step {key}: acknowledgement identity mismatch")
            continue
        snap = snapshot_value(ack.get("snapshot"), "Step acknowledgement")
        if snap is not None: snapshots.append(snap)
        result["ack_snapshot_serial"] = snap["serial"] if snap is not None else None
        acknowledged = (ack.get("original_one_tick_ack_observed") is True
                        and ack.get("step_pending") is False
                        and snap is not None and _identity(snap) == (ident[0], ident[1]+1)
                        and snap.get("simulation_failed") is False)
        if acknowledged:
            result["acknowledgement"] = "original_one_tick_observed"
        else:
            gaps.append({"kind": "step", "key": key, "reason": "exact healthy acknowledgement unproven"})
        disposition = ack.get("terminal_disposition")
        disposition = disposition if isinstance(disposition, dict) else {}
        terminal_matches = (result["admission"] == "fast_accepted"
                            and integer(disposition.get("token"), 1) and disposition["token"] == token
                            and _identity(disposition) == ident
                            and integer(disposition.get("serial"), 1) and disposition["serial"] == key[2])
        if terminal_matches:
            result["terminal_state"] = disposition.get("state", "unknown")
            result["terminal_reason"] = disposition.get("reason")
            # Origin is an admission fact even if the reservation is later
            # cancelled; it never implies execution or healthy publication.
            if all(integer(disposition.get(k)) for k in EPOCH_FIELDS):
                result["completion_origin"] = "accepted_completion_proof"
            elif any(k in disposition for k in EPOCH_FIELDS):
                issue(f"Step {key}: partial/invalid completion-origin epochs")
            if disposition.get("state") == "completed" and disposition.get("reason") == "healthy_publication" \
                    and acknowledged:
                result["fast_completed"] = True
            else:
                gaps.append({"kind": "step", "key": key, "reason": "fast reservation not completed healthily"})
        elif result["admission"] == "fast_accepted":
            gaps.append({"kind": "step", "key": key, "reason": "terminal token/generation/tick/serial mismatch"})

    # Build independently identified full-snapshot anchors; repeated identical
    # snapshot stamps are observations of the same snapshot, not new work.
    anchors = {}
    for snap in snapshots:
        key = (*_identity(snap), snap["serial"])
        prior = anchors.get(key)
        if prior is not None and prior != snap:
            issue("conflicting mini snapshot for one identity")
        else:
            anchors[key] = snap
    receipts = [r for r in events if r.get("event") == "main_receipt"]
    publications = [r for r in events if r.get("event") in ("render_publication", "physics_publication")]
    for row in publications:
        context = row["event"]
        ident = _identity(row, "world_generation", "tick_index")
        if ident is None or not integer(row.get("snapshot_serial"), 1):
            issue(f"{context}: publication identity invalid")
        if context == "render_publication" and (
                not integer(row.get("render_serial"), 1) or not integer(row.get("revision"))):
            issue("render_publication: material identity invalid")
        start = clock(row, "start_usec", context)
        end = clock(row, "completed_usec", context)
        handoff = clock(row, "handoff_usec", context) if context == "render_publication" else end
        if start is None or end is None or handoff is None:
            gaps.append({"kind": context, "reason": "publication clock unknown"})
        ordered([start, end, handoff], context)
    joins = []
    joined_native = set()
    for row in receipts:
        if not integer(row.get("snapshot_serial"), 1) or not integer(row.get("native_tick")):
            issue("Main receipt identity invalid")
            continue
        receipt_handoff = clock(row, "worker_handoff_usec", "Main receipt")
        matches = [s for s in anchors.values() if s["serial"] == row.get("snapshot_serial")
                   and s["tick"] == row.get("native_tick") and s["handoff_usec"] is not None
                   and s["handoff_usec"] == receipt_handoff
                   and s["main_received_usec"] is not None and s["main_received_usec"] == row.get("time_usec")]
        if len(matches) != 1:
            gaps.append({"kind": "main_receipt", "snapshot_serial": row.get("snapshot_serial"),
                         "reason": "no unique exact mini-snapshot anchor"})
            continue
        snap = matches[0]
        ident = _identity(snap)
        n = native.get(ident)
        if n is None or snap["native_started_usec"] != n["start_usec"] \
                or snap["native_completed_usec"] != n["completed_usec"]:
            gaps.append({"kind": "main_receipt", "snapshot_serial": snap["serial"],
                         "reason": "native event/stamps unjoined"})
            continue
        if not ordered([n["completed_usec"], snap["published_usec"],
                        snap["handoff_usec"], snap["main_received_usec"]], "native-to-Main join"):
            continue
        joined_native.add(ident)
        joins.append({"generation": ident[0], "tick": ident[1], "snapshot_serial": snap["serial"],
                      "native_completed_usec": n["completed_usec"], "published_usec": snap["published_usec"],
                      "worker_handoff_usec": snap["handoff_usec"], "main_received_usec": snap["main_received_usec"],
                      "snapshot_failed": snap["simulation_failed"]})
    for ident in native:
        if ident not in joined_native:
            gaps.append({"kind": "native_tick", "identity": ident, "reason": "no joined actual Main receipt"})

    uploads = []
    for row in events:
        if row.get("event") != "texture_upload": continue
        ident = _identity(row, "world_generation", "native_tick")
        start = clock(row, "start_usec", "upload")
        end = clock(row, "completed_usec", "upload")
        matches = [p for p in publications if p.get("event") == "render_publication"
                   and _identity(p, "world_generation", "tick_index") == ident
                   and integer(row.get("render_serial"), 1) and p.get("render_serial") == row["render_serial"]
                   and integer(p.get("render_serial"), 1) and integer(p.get("revision"))
                   and integer(row.get("revision")) and p.get("revision") == row["revision"]]
        n = native.get(ident)
        valid = (len(matches) == 1 and n is not None and row.get("native_completed_usec") == n["completed_usec"]
                 and start is not None and end is not None
                 and ordered([n["completed_usec"], clock(row, "generated_usec", "upload"), start, end], "material upload"))
        uploads.append({"generation": ident[0] if ident else None, "tick": ident[1] if ident else None,
                        "render_serial": row.get("render_serial"), "material_identity_joined": valid,
                        "cpu_submission_start_usec": start, "cpu_submission_completed_usec": end,
                        "clock_scope": "Main CPU upload submission, not GPU completion",
                        "step_cost_assigned": False})
        if not valid:
            gaps.append({"kind": "texture_upload", "render_serial": row.get("render_serial"),
                         "reason": "unjoined/earlier material identity or unknown clock"})

    counts = {name: sum(r["admission"] == name for r in steps) for name in
              ("fast_accepted", "deferred_at_observation", "unknown")}
    counts["accepted_completion_proof"] = sum(r["completion_origin"] == "accepted_completion_proof" for r in steps)
    counts["fast_completed"] = sum(r.get("fast_completed", False) for r in steps)
    return {"schema": "cybersand.mature-cadence.readback.v1", "diagnostic_complete": not issues and not gaps,
            "issues": issues, "gaps": gaps, "loss": loss, "steps": steps, "step_counts": counts,
            "native_call_intervals": native_intervals, "duplicate_native_events": native_duplicates,
            "snapshot_observations": len(snapshots), "unique_snapshot_anchors": len(anchors),
            "diagnostic_node_physics_callbacks": len(physics_events),
            "physics_callback_meaning": "Diagnostic Node callback, not Main/Rapier execution",
            "native_to_main_joins": joins, "material_uploads": uploads,
            "cost_attribution_supported": False, "legacy_execution_proven_from_deferred": False,
            "full_regression_qualification": False, "application_admission_credit": False,
            "disposition": "Experimental / Draft / HOLD"}


def read_trace(path: Path | str) -> dict:
    path = Path(path)
    issues = []
    rows = []
    digest = hashlib.sha256()
    total = 0
    try:
        with path.open("rb") as stream:
            number = 0
            while raw := stream.readline(MAX_LINE_BYTES + 1):
                number += 1
                total += len(raw)
                digest.update(raw)
                if number > MAX_ROWS or len(raw) > MAX_LINE_BYTES or total > MAX_FILE_BYTES:
                    issues.append("input bound exceeded; trace incomplete")
                    break
                try:
                    row = json.loads(raw.decode("utf-8"), object_pairs_hook=_unique_object,
                                     parse_constant=lambda v: (_ for _ in ()).throw(ValueError(v)))
                    if not isinstance(row, dict): raise ValueError("row is not an object")
                    rows.append(row)
                except (UnicodeDecodeError, ValueError, RecursionError) as error:
                    issues.append(f"line {number}: {error}")
    except OSError as error:
        issues.append(f"input unavailable: {error}")
    result = reduce_rows(rows, issues)
    result["input"] = {"path": str(path), "bytes_read": total, "sha256_of_bytes_read": digest.hexdigest()}
    return result


def _unique_object(pairs):
    result = {}
    for key, value in pairs:
        if key in result:
            raise ValueError(f"duplicate JSON member {key}")
        result[key] = value
    return result


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("trace", type=Path)
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()
    result = read_trace(args.trace)
    encoded = json.dumps(result, indent=2, allow_nan=False)+"\n"
    if args.output: args.output.write_text(encoded, encoding="utf-8")
    else: print(encoded, end="")
    return 0 if result["diagnostic_complete"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
