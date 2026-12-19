"""PERF-ENGINE-001C scratch diagnostic: worker pacing-wait events in the bounded cadence trace.

Only active while a Workbench pose trace is running (local_trace_generation > 0).
Adds a `pace_wait` worker event per sample-fenced pacing wait: entry/exit time,
deadline, rebased flag, poll count, exit reason, and the sample identities the
predicate saw. Never production source.
"""
from pathlib import Path
import sys

p = Path(sys.argv[1]) / "godot/scripts/simulation_worker.gd"
s = p.read_text(encoding="utf-8")
old = """			while now_usec < next_tick_usec and not _workbench_owner_work_pending(
					local_pause_request, local_settings_revision, local_paint_epoch,
					local_art_epoch, local_pixel_interval_usec, local_render_snapshot_interval_usec,
					rebased_wait):
				OS.delay_usec(WORKBENCH_SAMPLE_POLL_USEC)
				now_usec = Time.get_ticks_usec()
			next_tick_usec = mini(next_tick_usec, now_usec)"""
new = """			var perf_entry_usec: int = now_usec
			var perf_deadline_usec: int = next_tick_usec
			var perf_polls: int = 0
			var perf_pending: bool = false
			while now_usec < next_tick_usec:
				perf_pending = _workbench_owner_work_pending(
					local_pause_request, local_settings_revision, local_paint_epoch,
					local_art_epoch, local_pixel_interval_usec, local_render_snapshot_interval_usec,
					rebased_wait)
				if perf_pending: break
				OS.delay_usec(WORKBENCH_SAMPLE_POLL_USEC)
				perf_polls += 1
				now_usec = Time.get_ticks_usec()
			if local_trace_generation > 0:
				_mutex.lock()
				var perf_states: Variant = _workbench_sample.get("states",null)
				var perf_offered: int = int(perf_states[10]) if perf_states != null and perf_states.size() > 10 else -1
				_append_render_cadence_event_locked({"kind":"pace_wait","start_usec":perf_entry_usec,
					"completed_usec":Time.get_ticks_usec(),"deadline_usec":perf_deadline_usec,
					"rebased":rebased_wait,"polls":perf_polls,
					"exit":"pending" if perf_pending else ("immediate" if perf_polls == 0 else "deadline"),
					"offered_sample":perf_offered,"prepared_sample":_workbench_prepared_sample,
					"completed_sample":_workbench_completed_sample,"turn_serial":workbench_serial,
					"lockstep_ticked":lockstep_ticked,"coupling_only":coupling_only},local_trace_generation)
				_mutex.unlock()
			next_tick_usec = mini(next_tick_usec, now_usec)"""
assert s.count(old) == 1
s = s.replace(old, new)
p.write_bytes(s.encode("utf-8"))
print("pace trace patched")
